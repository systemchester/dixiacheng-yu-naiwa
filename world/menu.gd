extends Control

const FONT = preload("res://arena/ui_font.tres")
const GOLD := Color("#edc685")
const PAPER := Color("#fff2d9")
const PALE := Color("#cac5b7")
const WINDOW = preload("res://art/ui/iron/window.tres")
const RAIL = preload("res://art/ui/iron/rail.tres")
const BUTTON = preload("res://art/ui/enter_normal.png")
const HOT_BUTTON = preload("res://art/ui/enter_hover.png")
const REGION := preload("res://art/journey/selection/region.webp")
const ENTRANCES := preload("res://art/journey/selection/entrances.webp")
const WHALE_CHART := preload("res://art/journey/whale/route_chart.webp")
var result_art: Texture2D
const CARDS := [Rect2(254,104,132,93), Rect2(564,120,132,93), Rect2(234,304,132,93), Rect2(624,291,132,93)]
const TIDE_CARDS := [Rect2(153,235,182,101),Rect2(409,188,182,101),Rect2(665,141,182,101)]
const BACK_ID := 10
const PRACTICE_ID := 11
const ENTER_ID := 12
const TOWER_ID := 14
const TOWER_GATE := Rect2(408,216,144,90)
const TOWER_HALL := preload("res://art/tower/spiral_hall.webp")
const TIER_ID := 20
const BACK := Rect2(88,421,174,48)
const PRACTICE := Rect2(573,474,140,44)
const ENTER := Rect2(648,421,224,48)
const MAP_BACK := Rect2(431,474,140,44)
const MAP_ENTER := Rect2(728,471,207,50)
@export var result := false
@export var tide_route := false
@export var dusk_route := false
var regional_route: bool:
	get: return tide_route or dusk_route
var cards := CARDS
var dungeon_ids := [0,1,2,3]
var covers: Dictionary[int,Texture2D] = {}
var selected := 0
var selected_tier := 0
var hover := -1

func _ready() -> void:
	selected = Journey.dungeon
	selected_tier = Journey.difficulty
	if tide_route:
		cards = TIDE_CARDS
		dungeon_ids = [4,5,6]
	elif dusk_route:
		cards = [Rect2(195,147,190,107),Rect2(618,134,190,107)]
		dungeon_ids = [7,8]
	if not result:
		for index in dungeon_ids:
			if index >= 4: covers[index] = load(Journey.DUNGEONS[index].art)
	if not result and selected not in dungeon_ids:
		selected = dungeon_ids[0]
		selected_tier = 0
	if result:
		result_art = load(Journey.DUNGEONS[selected].art)

func _text(at: Vector2, value: String, size_px: int, tint: Color = PAPER) -> void:
	draw_string(FONT,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,tint)

func _button(rect: Rect2, title: String, primary: bool, hot: bool) -> void:
	draw_texture_rect(HOT_BUTTON if hot or primary else BUTTON,rect,false)
	draw_string(FONT,rect.position+Vector2(0,30),title,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,17,PAPER if hot else GOLD)

func _draw() -> void:
	var data: Dictionary = Journey.DUNGEONS[selected]
	if not result:
		_draw_map(data)
		return
	draw_texture_rect(result_art,Rect2(0,0,960,540),false)
	draw_rect(Rect2(0,0,960,540),Color("#111621d9"))
	draw_style_box(WINDOW,Rect2(62,44,836,452))
	_text(Vector2(90,104), "远征结算",19,GOLD)
	_text(Vector2(86,193), "副本通关" if Journey.won else "挑战失败",52)
	_text(Vector2(90,247), "%s · %s   ·   %s" % [data.title,Journey.TIERS[selected_tier].name,data.rooms[Journey.room]],23)
	_text(Vector2(90,307), "击败怪物   %d      ·      剩余生命   %d / %d" % [Journey.kills,Journey.hp,Journey.MAX_HP],18,PALE)
	_text(Vector2(90,345), "地面拾取  %d 金币     ·     持有金币  %d" % [Journey.picked_gold,Journey.gold],16,GOLD)
	_button(BACK,_return_label(),false,hover == BACK_ID)
	_button(ENTER,"再次挑战  J",true,hover == ENTER_ID)

func _draw_map(data: Dictionary) -> void:
	var chart := preload("res://art/journey/dusk/chart.webp") if dusk_route else (WHALE_CHART if tide_route else REGION)
	draw_texture_rect(chart,Rect2(0,-26,960,540),false)
	draw_rect(Rect2(0,0,960,451),Color("#20170b1a"))
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(314,0),Vector2(272,81),Vector2(0,81)]),
		PackedColorArray([Color("#17131bec"),Color.TRANSPARENT,Color.TRANSPARENT,Color("#17131bb5")]))
	draw_string_outline(FONT,Vector2(27,38),"选择地下城",HORIZONTAL_ALIGNMENT_LEFT,-1,29,4,Color("#24190f"))
	_text(Vector2(27,38),"选择地下城",29,PAPER)
	var origin := "潮汐码头  ·  云鲸航线" if tide_route else "%s  ·  远征之门" % Journey.TOWNS[Journey.expedition_origin].title
	if dusk_route: origin = "黑石营地  ·  王陵外围"
	draw_string_outline(FONT,Vector2(29,62),origin,HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color("#24190f"))
	_text(Vector2(29,62),origin,14,GOLD)
	var bounty: Dictionary = Journey.BOUNTIES[selected]
	draw_style_box(RAIL,Rect2(591,13,351,60))
	_text(Vector2(609,38),"%s · %s" % [data.rooms[bounty.room],bounty.title],17,GOLD)
	_text(Vector2(609,60),"%s　+%d 金币" % [bounty.task,Journey.bounty_value(selected_tier)],14,PAPER)
	for slot in cards.size():
		_draw_entrance(dungeon_ids[slot])
	if not regional_route:
		draw_style_box(RAIL,TOWER_GATE)
		var picture := Rect2(TOWER_GATE.position+Vector2(5,5),Vector2(134,55))
		draw_texture_rect_region(TOWER_HALL,picture,Rect2(192,0,896,368))
		draw_rect(TOWER_GATE,PAPER if hover == TOWER_ID else GOLD,false,2)
		draw_string(FONT,TOWER_GATE.position+Vector2(0,80),"无尽之塔  G",HORIZONTAL_ALIGNMENT_CENTER,TOWER_GATE.size.x,17,GOLD)
	var unlocked := Journey.unlocked_difficulty(selected)
	draw_style_box(RAIL,Rect2(102,405,756,45))
	_text(Vector2(128,433),"难度  Q / E",15,GOLD)
	for tier in range(Journey.TIERS.size()):
		var tab := _tier_rect(tier)
		var ink := GOLD if tier <= unlocked else Color("#aaa29b")
		if tier == selected_tier:
			draw_rect(tab,Color("#503b2a"))
			draw_rect(tab,Color("#efc485"),false,2)
		elif hover == TIER_ID+tier:
			draw_rect(tab,Color("#826f5c"),false,1)
		var title: String = Journey.TIERS[tier].name
		if tier > unlocked: title += " · 锁"
		draw_string(FONT,tab.position+Vector2(0,21),title,HORIZONTAL_ALIGNMENT_CENTER,tab.size.x,15,ink)
	draw_style_box(RAIL,Rect2(-5,450,970,95))
	draw_line(Vector2(0,452),Vector2(960,452),Color("#cdad71"),2)
	_text(Vector2(29,486),data.title,24,PAPER)
	var best := Journey.best_clear_time(selected,selected_tier)
	var best_score := Journey.best_clear_score(selected,selected_tier)
	var record := "最快  " + Journey.format_time(best) if best > 0 else ""
	if best_score >= 0:
		record += "    最高  %s · %d 分" % [Journey.rank_for_score(best_score),best_score]
	_text(Vector2(183,484),"WASD / 方向键选图" if record.is_empty() else record.strip_edges(),13,PALE)
	if selected_tier > unlocked:
		_text(Vector2(30,515),"解锁条件：%s难度通关，评级达到 %s" % [Journey.TIERS[selected_tier-1].name,Journey.TIERS[selected_tier].rank],15,GOLD)
	else:
		var details_y := 507 if selected_tier > 0 else 515
		_text(Vector2(30,details_y),"首领 %s  ·  %d 间 / %s  ·  %s" % [data.boss,data.rooms.size(),"五骑守关" if data.has("trial_knights") else "1 补给",Journey.Weapons.ITEMS[Journey.reward_item(selected)].name],14,GOLD)
		if selected_tier > 0:
			var tier: Dictionary = Journey.TIERS[selected_tier]
			_text(Vector2(30,527),"怪物生命 %d%%    攻击 %d%%    翻牌金币 %d%%" % [roundi(tier.hp*100),roundi(tier.damage*100),roundi(tier.gold*100)],13,PALE)
	_button(MAP_BACK,"返回  Esc",false,hover == BACK_ID)
	_button(PRACTICE,"修炼场  P",false,hover == PRACTICE_ID)
	if selected_tier <= unlocked:
		_button(MAP_ENTER,"进入地下城  J",true,hover == ENTER_ID)
	else:
		draw_texture_rect(BUTTON,MAP_ENTER,false,Color("#797878"))
		draw_string(FONT,MAP_ENTER.position+Vector2(0,30),"难度未解锁",HORIZONTAL_ALIGNMENT_CENTER,MAP_ENTER.size.x,17,PALE)

func _tier_rect(tier: int) -> Rect2:
	return Rect2(241+tier*117,412,110,29)

func _return_label() -> String:
	if Journey.expedition_origin == Journey.WAYSTATION: return "返回驿镇  Esc"
	return "返回码头  Esc" if Journey.expedition_origin == Journey.PORT else "返回街区  Esc"

func _select_dungeon(index: int) -> void:
	if selected != index:
		selected = index
		selected_tier = mini(selected_tier,Journey.unlocked_difficulty(index))

func _draw_entrance(index: int) -> void:
	var slot := dungeon_ids.find(index)
	var r: Rect2 = cards[slot]
	var active := selected == index
	var ink := Color("#ffdf83") if active else (PAPER if hover == index else Color("#ad956f"))
	draw_rect(Rect2(r.position+Vector2(3,4),r.size),Color("#1c110dd0"))
	draw_style_box(RAIL,r)
	var picture := Rect2(r.position+Vector2(5,5),Vector2(r.size.x-10,r.size.y-33))
	var atlas: Texture2D = covers.get(index,ENTRANCES)
	var tile := atlas.get_size() if covers.has(index) else atlas.get_size()/2
	var crop_height := tile.x * picture.size.y / picture.size.x
	var tile_origin := Vector2.ZERO if covers.has(index) else Vector2(index % 2, floori(index / 2.0)) * tile
	draw_texture_rect_region(atlas,picture,Rect2(tile_origin+Vector2(0,(tile.y-crop_height)*0.5),Vector2(tile.x,crop_height)))
	draw_rect(picture,ink,false,1)
	if Journey.forge_quest == Journey.ForgeQuest.ACTIVE and Journey.DUNGEONS[index].scene == Journey.FORGE_SCENE:
		draw_rect(Rect2(picture.position+Vector2(2,2),Vector2(39,18)),Color("#302217ed"))
		_text(picture.position+Vector2(6,16),"委托",13,GOLD)
	draw_rect(r,ink,false,2 if active else 1)
	draw_string(FONT,r.position+Vector2(0,r.size.y-8),Journey.DUNGEONS[index].title,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,16,PAPER if active else GOLD)
	if active:
		var tip := r.position+Vector2(r.size.x*0.5,1)
		var arrow := PackedVector2Array([tip,tip+Vector2(-8,-11),tip+Vector2(8,-11)])
		draw_colored_polygon(arrow,Color("#ffda62"))
		draw_polyline(PackedVector2Array([arrow[0],arrow[1],arrow[2],arrow[0]]),Color("#65401e"),2,true)

func _input(event: InputEvent) -> void:
	if Journey.changing:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var point: Vector2 = make_input_local(event).position
		hover = -1
		if not result:
			for i in cards.size():
				if cards[i].has_point(point):
					hover = dungeon_ids[i]
			for tier in range(Journey.TIERS.size()):
				if _tier_rect(tier).has_point(point): hover = TIER_ID+tier
		var back_rect := BACK if result else MAP_BACK
		var enter_rect := ENTER if result else MAP_ENTER
		if back_rect.has_point(point): hover = BACK_ID
		if not result and PRACTICE.has_point(point): hover = PRACTICE_ID
		if not result and not regional_route and TOWER_GATE.has_point(point): hover = TOWER_ID
		if enter_rect.has_point(point): hover = ENTER_ID
		queue_redraw()
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if hover == BACK_ID: Journey.return_from_expedition()
			elif hover == PRACTICE_ID: Journey.go(Journey.TRAINING)
			elif hover == TOWER_ID: Journey.start_tower()
			elif hover == ENTER_ID: Journey.start(selected,selected_tier)
			elif hover >= TIER_ID: selected_tier = hover-TIER_ID
			elif hover in dungeon_ids:
				_select_dungeon(hover)
				if event.double_click:
					Journey.start(selected,selected_tier)
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		Journey.return_from_expedition()
	elif not result and not regional_route and event.physical_keycode == KEY_G:
		Journey.start_tower()
	elif event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
		Journey.start(selected,selected_tier)
	elif not result and event.physical_keycode in [KEY_Q,KEY_E]:
		selected_tier = clampi(selected_tier + (1 if event.physical_keycode == KEY_E else -1),0,Journey.TIERS.size()-1)
	elif not result and event.is_action_pressed("counter"):
		Journey.go(Journey.TRAINING)
	elif not result and (event.is_action_pressed("move_left") or event.is_action_pressed("ui_left")):
		_select_dungeon(dungeon_ids[maxi(0,dungeon_ids.find(selected)-1)])
	elif not result and (event.is_action_pressed("move_right") or event.is_action_pressed("ui_right")):
		_select_dungeon(dungeon_ids[mini(cards.size()-1,dungeon_ids.find(selected)+1)])
	elif not result and (event.is_action_pressed("move_up") or event.is_action_pressed("ui_up")):
		if regional_route: _select_dungeon(dungeon_ids[mini(cards.size()-1,dungeon_ids.find(selected)+1)])
		elif selected >= 2: _select_dungeon(selected-2)
	elif not result and (event.is_action_pressed("move_down") or event.is_action_pressed("ui_down")):
		if regional_route: _select_dungeon(dungeon_ids[maxi(0,dungeon_ids.find(selected)-1)])
		elif selected < 2: _select_dungeon(selected+2)
	else:
		return
	queue_redraw()
	get_viewport().set_input_as_handled()
