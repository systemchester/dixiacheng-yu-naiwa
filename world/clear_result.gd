extends "res://world/menu.gd"

enum Phase { DEAL, CHOOSE, FLIP, REVEALED }
const DEAL_TIME := 0.52
const FLIP_TIME := 0.68
const SIZE := Vector2(133,176)
const RING = preload("res://art/ui/card_seal.png")
const BRONZE := Color("#9f7345")
const BAG_BUTTON := Rect2(365,421,230,48)
const BAG_ID := 13
const Bag := preload("res://world/weapon_bag.gd")
const PAPER_FLIP := preload("res://art/sfx/card_turn.wav")
const GOLD_REVEAL := preload("res://art/sfx/gold_pickup.wav")
const WEAPON_REVEAL := preload("res://art/sfx/weapon_reveal.wav")

var phase := Phase.DEAL
var elapsed := 0.0
var focus_card := 0
var claim_failed := false
var rank_font := SystemFont.new()
var bag: Bag
var reward_audio: AudioStreamPlayer

func _ready() -> void:
	super._ready()
	rank_font.font_names = PackedStringArray(["Georgia","Times New Roman","serif"])
	rank_font.font_weight = 800
	rank_font.font_italic = true
	if Journey.won:
		bag = Bag.new()
		bag.shortcut_opens = false
		add_child(bag)
		bag.visibility_changed.connect(queue_redraw)
		reward_audio = AudioStreamPlayer.new()
		add_child(reward_audio)
	if Journey.claimed_card >= 0:
		focus_card = Journey.claimed_card
		phase = Phase.REVEALED
	set_process(Journey.won and phase != Phase.REVEALED)

func _process(delta: float) -> void:
	var before := elapsed
	elapsed += delta
	if phase == Phase.FLIP and before < FLIP_TIME*0.5 and elapsed >= FLIP_TIME*0.5:
		_play_cue(WEAPON_REVEAL if Journey.weapon_reward_rank > 0 else GOLD_REVEAL)
	if phase == Phase.DEAL and elapsed >= DEAL_TIME:
		phase = Phase.CHOOSE
		set_process(false)
	elif phase == Phase.FLIP and elapsed >= FLIP_TIME:
		phase = Phase.REVEALED
		set_process(false)
	queue_redraw()

func _card_rect(index: int) -> Rect2:
	return Rect2(Vector2(154+index*173,169),SIZE)

func _choose(index: int) -> void:
	if phase != Phase.CHOOSE: return
	if not Journey.claim_card(index):
		claim_failed = true
		queue_redraw()
		return
	claim_failed = false
	focus_card = index
	phase = Phase.FLIP
	elapsed = 0
	_play_cue(PAPER_FLIP)
	set_process(true)
	queue_redraw()

func _play_cue(clip: AudioStream) -> void:
	if not Journey.voice_enabled: return
	reward_audio.stream = clip
	reward_audio.volume_db = -8
	reward_audio.play()

func _input(event: InputEvent) -> void:
	if not Journey.won:
		super._input(event)
		return
	if Journey.changing or (event is InputEventKey and event.echo): return
	if phase == Phase.REVEALED:
		var point := Vector2.INF
		if event is InputEventMouse: point = make_input_local(event).position
		var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
		if (click and ENTER.has_point(point)) or event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
			Journey.go(Journey.expedition_select_scene())
		elif event.is_action_pressed("ui_cancel") or (click and BACK.has_point(point)):
			Journey.return_from_expedition()
		elif event.is_action_pressed("weapon_bag") or (click and BAG_BUTTON.has_point(point)):
			bag.open_at(Journey.reward_item(selected) if Journey.weapon_reward_rank > 0 else Journey.equipped_weapon)
		elif event is InputEventMouse:
			hover = -1
			if BACK.has_point(point): hover = BACK_ID
			if BAG_BUTTON.has_point(point): hover = BAG_ID
			if ENTER.has_point(point): hover = ENTER_ID
		else:
			return
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and phase != Phase.FLIP:
		if Journey.claim_card(focus_card):
			Journey.return_from_expedition()
		else:
			claim_failed = true
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		if phase == Phase.CHOOSE:
			var at: Vector2 = make_input_local(event).position
			for i in range(Journey.clear_cards.size()):
				if _card_rect(i).grow(3).has_point(at):
					focus_card = i
					if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
						_choose(i)
					break
	elif phase == Phase.CHOOSE:
		if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
			focus_card = wrapi(focus_card-1,0,Journey.clear_cards.size())
		elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
			focus_card = wrapi(focus_card+1,0,Journey.clear_cards.size())
		elif event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
			_choose(focus_card)
	queue_redraw()
	get_viewport().set_input_as_handled()

func _center(y: float, value: String, px: int, ink: Color) -> void:
	draw_string(FONT,Vector2(-SIZE.x/2,y),value,HORIZONTAL_ALIGNMENT_CENTER,SIZE.x,px,ink)

func _coin(at: Vector2, radius: float) -> void:
	draw_circle(at+Vector2(0,3),radius,Color("#71431b"),true,-1,true)
	draw_circle(at,radius,Color("#e5ae4d"),true,-1,true)
	draw_arc(at,radius-3,0,TAU,40,Color("#fff0a6"),2,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-radius*.6),at+Vector2(radius*.4,0),at+Vector2(0,radius*.6),at+Vector2(-radius*.4,0)]),Color("#aa672e"))

func _draw_card(index: int) -> void:
	var rect := _card_rect(index)
	var chosen := index == focus_card
	var center := rect.get_center()
	var scale_x := 1.0
	var front := phase == Phase.REVEALED and chosen
	if phase == Phase.DEAL:
		var t := clampf((elapsed-index*.07)/.31,0,1)
		if t <= 0: return
		center += Vector2(-40,51)*pow(1.0-t,3)
		scale_x = lerpf(.74,1,t)
	elif chosen:
		center.y -= 6
		if phase == Phase.FLIP:
			var t := clampf(elapsed/FLIP_TIME,0,1)
			scale_x = maxf(.018,absf(cos(PI*smoothstep(0,1,t))))
			center.y -= sin(t*PI)*13
			front = t >= .5
	draw_set_transform(center,0,Vector2(scale_x,1))
	var card := Rect2(-SIZE/2,SIZE)
	var edge := GOLD if chosen and phase != Phase.DEAL else BRONZE
	draw_rect(Rect2(card.position+Vector2(3,5),card.size),Color("#00000085"))
	draw_style_box(WINDOW,card)
	draw_rect(card.grow(-4),edge,false,2)
	draw_rect(card.grow(-9),Color(edge,.53),false,1)
	if front:
		if Journey.weapon_reward_rank > 0:
			var item := Journey.reward_item(selected)
			Journey.Weapons.draw_icon(self,Rect2(-29,-63,58,58),item)
			_center(21,Journey.Weapons.ITEMS[item].name,18,Journey.Weapons.ITEMS[item].tint)
			_center(44,"%d 阶" % Journey.weapon_reward_rank,15,PAPER)
			_center(68,"金币 +%d" % Journey.clear_cards[index],15,GOLD)
		else:
			_coin(Vector2(-9,-15),21)
			_coin(Vector2(10,-9),20)
			_center(36,"金币",15,GOLD)
			_center(64,"+%d" % Journey.clear_cards[index],24,PAPER)
	else:
		for side in [-1,1]:
			draw_line(Vector2(-36,side*48),Vector2(36,side*48),BRONZE,1)
		draw_texture_rect(RING,Rect2(-48,-46,96,92),false,Color("#d7be91"))
		var blade := PackedVector2Array([Vector2(0,-33),Vector2(6,-15),Vector2(2,14),Vector2(-2,14),Vector2(-6,-15)])
		draw_colored_polygon(blade,Color("#eddbb0"))
		draw_line(Vector2(-12,15),Vector2(12,15),GOLD,3)
		draw_line(Vector2(0,16),Vector2(0,26),BRONZE,4)
		if phase in [Phase.FLIP,Phase.REVEALED] and not chosen:
			draw_rect(card.grow(-3),Color("#10151b88"))
	draw_set_transform(Vector2.ZERO)
	if front and phase == Phase.FLIP:
		var burst := clampf((elapsed / FLIP_TIME - .54) / .46,0,1)
		for i in range(10):
			var ray := Vector2.from_angle(TAU*i/10)
			var tip := center + ray * Vector2(77,99) * lerpf(.72,1.15,burst)
			draw_line(tip-ray*5,tip+ray*3,Color(GOLD,sin(PI*burst)),2,true)

func _draw_clear_summary() -> void:
	_text(Vector2(91,107),"副本通关",32,PAPER)
	_text(Vector2(92,132),"%s · %s" % [Journey.DUNGEONS[selected].title,Journey.TIERS[selected_tier].name],15,GOLD)
	_text(Vector2(92,152),"击败 %d  ·  生命 %d / %d" % [Journey.kills,Journey.hp,Journey.MAX_HP],13,PALE)
	draw_line(Vector2(281,82),Vector2(281,151),Color("#786348"),1)
	_text(Vector2(301,99),"通关时间",14,PALE)
	_text(Vector2(300,126),Journey.format_time(roundi(Journey.run_seconds*100)),24,PAPER)
	var best := Journey.best_clear_time(selected,selected_tier)
	if best > 0:
		_text(Vector2(301,150),"个人新纪录" if Journey.new_time_record else "最佳  " + Journey.format_time(best),13,GOLD)
	_text(Vector2(442,99),"最高连击  %d" % Journey.best_combo,15,PAPER)
	_text(Vector2(442,124),"受击次数  %d" % Journey.hits_taken,15,PAPER)
	var counts := [Journey.counter_hits,Journey.back_hits,Journey.aerial_hits,Journey.perfect_guards]
	var labels := ["破招","背击","浮空","招架"]
	for i in counts.size():
		var at := Vector2(547+84*floori(i/2.0),99+25*(i%2))
		_text(at,"%s  %d" % [labels[i],counts[i]],15,GOLD if counts[i]>0 else PALE)
	var gold_shown := Journey.gold - Journey.clear_cards[focus_card] if phase == Phase.FLIP else Journey.gold
	_text(Vector2(442,149),"持有金币  %d" % gold_shown,13,GOLD)
	_text(Vector2(564,149),"技巧加分  +%d / 12" % Journey.technique_points(),13,GOLD)
	var stamp := 1.0
	if phase == Phase.DEAL:
		stamp += 0.60 * (1.0 - smoothstep(0,0.3,elapsed))
	draw_set_transform(Vector2(787,117),0,Vector2.ONE*stamp)
	var rank := Journey.clear_rank()
	var ink := Color("#ffd97a") if rank.begins_with("S") else Color("#eee0c5")
	draw_string_outline(rank_font,Vector2(-77,8),rank,HORIZONTAL_ALIGNMENT_CENTER,154,46,5,Color("#51331e"))
	draw_string(rank_font,Vector2(-77,8),rank,HORIZONTAL_ALIGNMENT_CENTER,154,46,ink)
	draw_set_transform(Vector2.ZERO)
	draw_string(FONT,Vector2(714,149),"通关评分  %d / 100" % Journey.clear_score(),HORIZONTAL_ALIGNMENT_CENTER,146,14,GOLD)

func _draw() -> void:
	if not Journey.won:
		super._draw()
		return
	draw_texture_rect(result_art,Rect2(0,0,960,540),false)
	draw_rect(Rect2(0,0,960,540),Color("#0d1420bc"))
	draw_style_box(WINDOW,Rect2(62,44,836,452))
	_draw_clear_summary()
	for i in range(Journey.clear_cards.size()): _draw_card(i)
	if Journey.bounty_met:
		var receipt := "%s　·　每张牌含悬赏 %d 金币" % [Journey.BOUNTIES[selected].title,Journey.bounty_value(selected_tier)]
		draw_string(FONT,Vector2(90,365),receipt,HORIZONTAL_ALIGNMENT_CENTER,780,15,GOLD)
	if Journey.unlocked_this_run >= 0:
		draw_string(FONT,Vector2(90,412),"已解锁%s难度" % Journey.TIERS[Journey.unlocked_this_run].name,HORIZONTAL_ALIGNMENT_CENTER,780,15,GOLD)
	if phase == Phase.REVEALED:
		var summary := "地面拾取 %d   ·   翻牌 %d 金币   ·   复活币 +1" % [Journey.picked_gold,Journey.clear_cards[focus_card]]
		if Journey.weapon_reward_rank > 0:
			var item: Dictionary = Journey.Weapons.ITEMS[Journey.reward_item(selected)]
			summary += "     ·     %s伤害 +%d%%" % [item.moves,Journey.Weapons.bonus(Journey.weapon_reward_rank)]
		draw_string(FONT,Vector2(90,389),summary,HORIZONTAL_ALIGNMENT_CENTER,780,20,GOLD)
		_button(BACK,_return_label(),false,hover == BACK_ID)
		_button(BAG_BUTTON,"查看掉落武器  B" if Journey.weapon_reward_rank > 0 else "武器背包  B",false,hover == BAG_ID)
		_button(ENTER,"回到副本选择  J",true,hover == ENTER_ID)
	elif phase == Phase.FLIP:
		draw_string(FONT,Vector2(90,389),"揭晓奖励",HORIZONTAL_ALIGNMENT_CENTER,780,21,GOLD)
	else:
		draw_string(FONT,Vector2(90,389),"存档失败，请重新领取" if claim_failed else "选择一张奖励牌，领取金币和 1 枚复活币",HORIZONTAL_ALIGNMENT_CENTER,780,21,GOLD)
		draw_string(FONT,Vector2(90,441),"A / D 选牌    J / 回车翻牌    ·    或直接点击卡牌",HORIZONTAL_ALIGNMENT_CENTER,780,16,PAPER)
		draw_string(FONT,Vector2(90,467),"Esc 领取当前牌并回城",HORIZONTAL_ALIGNMENT_CENTER,780,13,PALE)
