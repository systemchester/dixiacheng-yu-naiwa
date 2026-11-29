extends Control

const FONT = preload("res://arena/ui_font.tres")
const Combat := preload("res://actors/combat.gd")
const TECHNIQUE_DURATION := 0.85
const WINDOW = preload("res://art/ui/iron/window.tres")
const RAIL = preload("res://art/ui/iron/rail.tres")
const RED_ORB = preload("res://art/ui/iron/life.png")
const EMPTY_RED = preload("res://art/ui/iron/life_empty.png")
const BLUE_ORB = preload("res://art/ui/iron/chain.png")
const EMPTY_BLUE = preload("res://art/ui/iron/chain_empty.png")
const PORTRAIT = preload("res://art/portrait.png")
# DNF 伤害数字贴图（第三套 combo_big_dungeon 提取）：
# orange=橙红（经典伤害色，帧 22-31），cyan=青蓝（技巧判定，帧 0-9）。
const DNF_DIGIT_HEIGHT := 27
const DNF_DIGITS := {
	"orange": [
		preload("res://art/ui/dnf_digits/orange_0.png"), preload("res://art/ui/dnf_digits/orange_1.png"),
		preload("res://art/ui/dnf_digits/orange_2.png"), preload("res://art/ui/dnf_digits/orange_3.png"),
		preload("res://art/ui/dnf_digits/orange_4.png"), preload("res://art/ui/dnf_digits/orange_5.png"),
		preload("res://art/ui/dnf_digits/orange_6.png"), preload("res://art/ui/dnf_digits/orange_7.png"),
		preload("res://art/ui/dnf_digits/orange_8.png"), preload("res://art/ui/dnf_digits/orange_9.png"),
	],
	"cyan": [
		preload("res://art/ui/dnf_digits/cyan_0.png"), preload("res://art/ui/dnf_digits/cyan_1.png"),
		preload("res://art/ui/dnf_digits/cyan_2.png"), preload("res://art/ui/dnf_digits/cyan_3.png"),
		preload("res://art/ui/dnf_digits/cyan_4.png"), preload("res://art/ui/dnf_digits/cyan_5.png"),
		preload("res://art/ui/dnf_digits/cyan_6.png"), preload("res://art/ui/dnf_digits/cyan_7.png"),
		preload("res://art/ui/dnf_digits/cyan_8.png"), preload("res://art/ui/dnf_digits/cyan_9.png"),
	],
}
const ICONS = preload("res://art/ui/skill_icons.png")
const SKILL_FLASH = preload("res://art/ui/skill_flash.png")
const ICON_CELL := 32
const WEAPON_ICONS := preload("res://art/ui/weapon_skill_icons.png")
const INK := Color("#1c202c")
const BORDER := Color("#746252")
const GOLD := Color("#efbd7d")
const TEXT := Color("#f2e9dc")
const MUTED := Color("#c2b8ad")
const COMBO_WINDOW := 3.0
const NAMES := {
	&"reverse_cut":"逆转反击",
	&"moon_slash":"月光斩", &"full_moon":"满月斩",
	&"draw_slash":"拔刀斩",
	&"ghost_flash":"鬼影闪",
	&"earth_wave":"地裂波动剑",
	&"idle":"待机", &"walk":"步行", &"run":"移动", &"jump":"跳跃", &"dodge":"后跳闪避", &"backstep_cut":"后跳斩", &"air_cut":"空中斩", &"air_return":"空中追斩", &"silver_fall":"银光落刃",
	&"cut_1":"一段斩", &"cut_2":"二段斩", &"cut_3":"三段斩", &"cut_4":"终结斩",
	&"quick_pair":"疾跑二连斩", &"dual":"双刀四连", &"rise":"上挑", &"charge":"破军肩撞", &"charge_rise":"破军升龙击", &"charge_finish":"破军下劈", &"ghost_slash":"鬼斩",
	&"thrust":"招架反刺", &"dash_thrust":"连突刺", &"overhead":"下斩", &"scoop":"捞斩", &"wave_grab":"裂波斩", &"triple_cut":"三段斩", &"guard":"格挡",
	&"crouch":"下蹲", &"pickup":"拾取武器", &"focus":"血之狂暴", &"throw":"投掷", &"hurt":"受击", &"down":"倒地", &"defeat":"阵亡", &"rebound":"受身蹲伏",
	&"frenzy":"暴走", &"eruption":"怒气爆发", &"cross":"十字斩", &"slam":"崩山击",
	&"soul_hand":"噬魂之手", &"soul_grasp":"噬魂封魔斩", &"earth_crush":"崩山裂地斩",
	&"awaken":"挂刀", &"awaken_slash":"拔刀砸地", &"awaken2":"二次觉醒", &"blood_sword":"血剑", &"slash_1":"一段斩", &"slash_2":"二段斩", &"slash_3":"三段斩",
	&"dual_1":"双刀一段", &"dual_2":"双刀二段", &"dual_3":"双刀三段", &"dual_4":"双刀四段",
	&"dual_short":"双刀二连",
}
const SLOTS := [
	["J","普攻三段",&"attack"], ["Z","上挑",&"rise"], ["Q","血之狂暴",&"focus"],
	["Y","暴走",&"frenzy"], ["U","怒气爆发",&"eruption"], ["L","十字斩",&"cross"],
	["I","崩山击",&"slam"], ["R","崩山裂地",&"earth_crush"], ["F","噬魂之手",&"soul_hand"],
	["E","噬魂封魔斩",&"soul_grasp"], ["T","觉醒",&"awaken"], ["H","格挡",&"block"],
	["1","下斩",&"overhead"], ["2","捞斩",&"scoop"], ["4","鬼斩",&"ghost_slash"],
	["5","地裂波动剑",&"earth_wave"], ["6","月光斩",&"moon_slash"], ["7","拔刀斩",&"draw_slash"],
]
const COMMAND_ROWS := [
	[&"wave_grab","裂波斩","H + Z","S → D → Z","起手点 A/D 选抛向，抓稳后仍可改向。"],
	[&"triple_cut","三段斩","疾跑 + 1","W → D → Z","方向 + 续招键换线。末刀挑空接 空格、F 或 H+Z。"],
	[&"soul_hand","噬魂之手","F","D → S → D → Z","抓稳时无敌，可汲血。抛出后按 K 后跳。"],
	[&"ghost_slash","鬼斩","4","W → W → Z","按住蓄力，可转身。满蓄松键可破盾挑空。"],
	[&"charge","破军升龙击","疾跑 + 2","D → D → Z","重剑升龙命中按 J 下劈，挑空可接 C。"],
	[&"earth_wave","地裂波动剑","5","S → S → Z","向当前朝向推出地波，可击退同线敌人。"],
	[&"moon_slash","月光斩","6","S → W → Z","再点 6 可转身挑空，近身接 H+Z 或 F。"],
	[&"draw_slash","拔刀斩","7","W → A → D → Z","环斩命中，近身接 Z 上挑或 F 抓取。"],
]
const COMMAND_LIST := Rect2(251,163,458,312)
const COMMAND_ROW_HEIGHT := 39
const HELP := [
	["WASD", "横向与纵深移动"], ["双击 A/D 或 Shift + 移动", "疾跑按 J 二连斩，再点 J 追加连突刺"],
	["J 普攻 / 逆转反击", "A/D + J 转向接刀，背后受击点 J 回斩"], ["Q 血之狂暴", "J变双刀四段逐段循环；再按取消"],
	["Y 暴走", "20s；狂暴时双刀只两段循环，单刀加速"], ["U 怒气爆发", "普攻命中接 U，末段挑空可接 空格 追斩或 F 抓取"],
	["L 十字斩 / I 崩山击", "L 命中接 F 抓取，再点 L 发血十字；长按 I 跃远"], ["F 抓投 / E 聚敌 / R 裂地", "K 迎着首领重击闪开，见到「闪过重击」按 F 反抓"],
	["Z 上挑 / 空中 下+普攻 落刃", "T 觉醒挂刀，再按 T 拔刀"], ["1 下斩 / 2 捞斩 / 4 鬼斩", "疾跑点 1 三段斩，点 4 鬼影闪；站定按住 4 蓄鬼斩"],
	["K 或 ↓+C 后跳 / 空格 跳跃 / V 受身", "空中连按普攻续斩；下+普攻 银光落刃，落地震波挑空接 F"], ["H 格挡 / 招架后 H+J 反刺", "普攻命中按 H 收刀；迎面精准格挡可弹回飞弹和投石"],
	["疾跑 + 2  破军升龙击", "跑攻命中也可接 2；挑空后按 空格 追击"],
	["P（修炼场）", "P 反击；F6 下一招，Shift+F6 上一招；F7 霸体"],
	["按住 H 点 Z", "裂波斩可接上挑，抓稳后点 A/D 选抛投方向"],
	["C 搓招", "上上+C 翔跃20s(跳x2)；下右+C 血狂；上+C 暴走（0.5s内完成）"],
	["F5", "切换角色语音与战斗命中音效"],
	["F2", "切换dnf键位 ↔ 站长键位（方向键移动 / Z上挑 X普攻 空格跳跃）"],
]

@onready var player = $"../../Actors/Player"
var in_training := true
var stage_name := "灰烬修炼场"
var objective := ""
var exit_hint := ""
var hp_value := -1
var potion_cooldown := 0.0
var map_place := ""
var map_open := false
var visited_rooms: Array[int] = []
var minimap := preload("res://world/minimap.gd").new()
var awaken_cutin := preload("res://effects/awaken_cutin.gd").new()
var cleared_rooms: Array[int] = []
var combo := 0
var damage_total := 0
var combo_time := 0.0
var technique_flags := 0
var technique_time := 0.0
var technique_frame := -1
var help_open := false
var commands_open := false
var command_save_failed := false
var popups: Array[Dictionary] = []
var hovered_slot := -1
var boss_name := ""
var boss_actor: Node2D
var boss_portrait: Texture2D
var boss_max_hp := 0
var boss_hp := 0
var boss_trail := 0.0
var boss_trail_delay := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(awaken_cutin)
	player.action_changed.connect(awaken_cutin.on_action_changed)
	add_child(minimap)

func _input(event: InputEvent) -> void:
	if Journey.changing or (event is InputEventKey and event.echo):
		return
	if not map_place.is_empty() and not help_open:
		if event.is_action_pressed("world_map") or (map_open and event.is_action_pressed("ui_cancel")):
			map_open = not map_open
			get_tree().paused = map_open
			queue_redraw()
			get_viewport().set_input_as_handled()
			minimap.queue_redraw()
			return
	if help_open and hp_value >= 0 and event is InputEventKey and event.pressed and event.physical_keycode == KEY_BACKSPACE:
		get_tree().paused = false
		help_open = false
		get_viewport().set_input_as_handled()
		Journey.return_from_expedition()
		return
	if help_open and event is InputEventKey and event.pressed and event.physical_keycode == KEY_TAB:
		commands_open = not commands_open
		command_save_failed = false
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if help_open and commands_open:
		var row := -1
		if event is InputEventKey and event.pressed:
			row = event.physical_keycode-KEY_1
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var point: Vector2 = make_input_local(event).position
			if COMMAND_LIST.has_point(point):
				row = floori((point.y-COMMAND_LIST.position.y)/COMMAND_ROW_HEIGHT)
		if row>=0 and row<COMMAND_ROWS.size():
			command_save_failed = Journey.toggle_command_lock(COMMAND_ROWS[row][0]) != OK
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
	if event.is_action_pressed("help") or (help_open and event.is_action_pressed("ui_cancel")):
		map_open = false
		help_open = not help_open
		commands_open = false
		minimap.queue_redraw()
		get_tree().paused = help_open
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	if help_open or map_open:
		return
	if event is InputEventMouseMotion:
		hovered_slot = -1
		var point: Vector2 = make_input_local(event).position
		for i in range(SLOTS.size()):
			if _slot_rect(i).has_point(point):
				hovered_slot = i
				break

func show_number(where: Vector2, value: String, color: Color = GOLD, font_size := 21) -> void:
	_place_number(where,value,color,font_size,false)

func show_world_number(at: Vector2, value: String, color: Color = GOLD, font_size := 21) -> void:
	_place_number(_world_to_hud()*at,value,color,font_size,true)

# DNF 贴图数字（world 坐标）：value 必须是纯数字串；suffix 为跟在数字后的文字（如技巧词）。
func show_world_digits(at: Vector2, value: String, kind := "orange", suffix := "", suffix_color := GOLD, label_text := "") -> void:
	var textures: Array[Texture2D] = []
	var width := 0.0
	var height := float(DNF_DIGIT_HEIGHT)
	for ch in value:
		if ch < "0" or ch > "9":
			return
		var tex: Texture2D = DNF_DIGITS[kind][ch.to_int()]
		textures.append(tex)
		width += tex.get_width()-4.0
		height = maxf(height,float(tex.get_height()))
	if textures.is_empty():
		return
	width += 4.0
	if not suffix.is_empty():
		width += 6.0+FONT.get_string_size(suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
	var display_text := value if label_text.is_empty() else label_text
	_place_number(_world_to_hud()*at,display_text,suffix_color,roundi(height),true,
		{"textures":textures,"suffix":suffix,"width":width,"height":height})

func _world_to_hud() -> Transform2D:
	return get_global_transform_with_canvas().affine_inverse()*get_viewport().get_canvas_transform()

func _popup_position(popup: Dictionary, projection: Transform2D) -> Vector2:
	var baseline: Vector2 = projection*popup.world_p if popup.has("world_p") else popup.p
	return baseline+Vector2.UP*popup.age*55.0

func _place_number(where: Vector2, value: String, color: Color, font_size: int, in_world: bool, digits := {}) -> void:
	var width := 0.0
	var glyph_height := float(font_size)
	if digits.is_empty():
		width = ceilf(FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+5
	else:
		width = digits.width
		glyph_height = digits.height
	var extent := Vector2(width,glyph_height+5)
	var projection := _world_to_hud()
	var occupied: Array[Rect2] = [Rect2(744,6,211,132)]
	if not objective.is_empty(): occupied.append(Rect2(16,12,407,31))
	if boss_max_hp > 0: occupied.append(Rect2(14,47,411,54))
	if technique_time > 0.0 or (combo > 1 and combo_time > 0): occupied.append(Rect2(774,138,180,94))
	for popup in popups:
		occupied.append(Rect2(_popup_position(popup,projection)+Vector2(-2,-popup.font_size),popup.extent))
	var baseline := where
	# Keep offscreen hits in the room so walking into view reveals their actual position.
	if not in_world or (where.x >= 0 and where.x < size.x):
		var placed := false
		for row in [0,-1,1,-2,2,-3,3,-4,4]:
			for side in [0,-1,1]:
				var candidate := where+Vector2(float(side)*(width+4),float(row)*(font_size+6))
				candidate = candidate.clamp(Vector2(4,44),Vector2(maxf(4,size.x-width),size.y-84))
				var rect := Rect2(candidate+Vector2(-2,-font_size),extent)
				if not occupied.any(func(other: Rect2): return rect.intersects(other)):
					baseline = candidate
					placed = true
					break
			if placed: break
	var popup := {"p":baseline,"font_size":font_size,"extent":extent,"text":value,"color":color,"age":0.0}
	if not digits.is_empty():
		popup.digits = digits.textures
		popup.suffix = digits.suffix
	if in_world: popup.world_p = projection.affine_inverse()*baseline
	popups.append(popup)

func show_technique(flags: int) -> void:
	var frame := Engine.get_physics_frames()
	if frame == technique_frame and technique_time > 0.0 and Combat.technique_bonus(flags) < Combat.technique_bonus(technique_flags):
		return
	technique_frame = frame
	technique_flags = flags
	technique_time = TECHNIQUE_DURATION
	queue_redraw()

func _technique_labels(flags: int) -> PackedStringArray:
	var words := PackedStringArray()
	if flags & Combat.Technique.COUNTER: words.append("破招")
	if flags & Combat.Technique.BACK: words.append("背击")
	if flags & Combat.Technique.AERIAL: words.append("浮空")
	return words

func _technique_color(flags: int) -> Color:
	if flags & Combat.Technique.AERIAL: return Color("#b7e6ff")
	if flags & Combat.Technique.COUNTER: return Color("#ffcd72")
	if flags & Combat.Technique.BACK: return Color("#9be4df")
	return GOLD

func _draw_technique() -> void:
	var words := _technique_labels(technique_flags)
	var ink := _technique_color(technique_flags)
	var opacity := minf(1.0,technique_time/0.18)
	ink.a = opacity
	var right := 943.0 + 12.0 * maxf(0.0,1.0-(TECHNIQUE_DURATION-technique_time)/0.09)
	var width := 122.0+48*(words.size()-1)
	var left := right-width
	draw_colored_polygon(PackedVector2Array([Vector2(left+11,142),Vector2(right,142),Vector2(right,169),Vector2(left,169)]),Color(0.085,0.07,0.09,0.85*opacity))
	draw_line(Vector2(left,169),Vector2(right,169),ink,2)
	label(left+13,162," · ".join(words),18,ink)
	label(right-44,161,"+%d%%" % Combat.technique_bonus(technique_flags),14,Color(Color.WHITE,opacity))

func record_hit(damage: int, world_feet: Vector2, flags := 0, height := 133.0) -> void:
	if combo_time <= 0.0:
		combo = 0
		damage_total = 0
	combo += 1
	damage_total += damage
	combo_time = COMBO_WINDOW
	var labels := _technique_labels(flags)
	var words := " · ".join(labels)
	var label_text := str(damage) if labels.is_empty() else "%d %s" % [damage, "·".join(labels)]
	var kind := "cyan" if flags else "orange"
	show_world_digits(world_feet + Vector2(((combo % 3)-1)*16, -height),str(damage),kind,words,_technique_color(flags),label_text)

func show_boss(actor: Node2D, portrait: Texture2D) -> void:
	boss_actor = actor
	boss_name = actor.title
	boss_portrait = portrait
	boss_max_hp = actor.max_hp
	boss_hp = actor.hp
	boss_trail = 1.0
	boss_trail_delay = 0.0
	queue_redraw()

func update_boss_hp(value: int) -> void:
	boss_hp = clampi(value,0,boss_max_hp)
	boss_trail_delay = 0.18
	queue_redraw()

func clear_boss() -> void:
	boss_actor = null
	boss_max_hp = 0
	boss_portrait = null
	queue_redraw()

func _process(delta: float) -> void:
	if not map_place.is_empty():
		minimap.queue_redraw()
	if get_tree().paused:
		return
	if boss_max_hp > 0:
		boss_trail_delay = maxf(0.0,boss_trail_delay-delta)
		if boss_trail_delay == 0.0:
			boss_trail = move_toward(boss_trail,float(boss_hp)/boss_max_hp,delta*1.8)
			if boss_hp == 0 and boss_trail == 0.0:
				clear_boss()
	combo_time = maxf(0.0, combo_time - delta)
	technique_time = maxf(0.0,technique_time-delta)
	for i in range(popups.size()-1, -1, -1):
		popups[i].age += delta
		if popups[i].age > 0.7:
			popups.remove_at(i)
	queue_redraw()

func label(x: float, baseline: float, value: String, size_px: int, tint: Color = TEXT) -> void:
	draw_string(FONT, Vector2(x, baseline), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, tint)

func _slot_rect(i: int) -> Rect2:
	if i < 12:
		return Rect2(333+(i%6)*32,455+floori(i/6.0)*39,31,37)
	var index := i-12
	return Rect2(529+(index%3)*32,455+floori(index/3.0)*39,31,37)

func _slot_skill(base: StringName) -> StringName:
	match base:
		&"ghost_slash":
			if player.action==&"ghost_flash" or player.ghost_flash_input(): return &"ghost_flash"
		&"rise":
			if player.action in [&"jump",&"air_cut",&"air_return",&"silver_fall",&"backstep_cut"]: return &"silver_fall"
			if player.action==&"wave_grab" or Input.is_action_pressed("block"): return &"wave_grab"
		&"overhead":
			if player.action==&"triple_cut" or player.sprinting: return &"triple_cut"
		&"scoop":
			if player.sprinting or player.action in [&"charge",&"charge_rise",&"charge_finish"] or (player.action==&"quick_pair" and player.cut_connected): return &"charge"
	return base

func _slot_icon(index: int, rect: Rect2) -> void:
	var sheet := ICONS if index<12 else WEAPON_ICONS
	var cell := index if index<12 else index-12
	var columns := floori(sheet.get_width()/float(ICON_CELL))
	draw_texture_rect_region(sheet,rect,Rect2((cell%columns)*ICON_CELL,floori(float(cell)/columns)*ICON_CELL,ICON_CELL,ICON_CELL))

func _can_continue(skill: StringName) -> bool:
	if player.action!=skill or player.chain_queued: return false
	return skill==&"moon_slash" or (skill==&"triple_cut" and player.rush_cut_stage<2)

func _slot_description(index: int) -> String:
	var slot: Array = SLOTS[index]
	var skill := _slot_skill(slot[2])
	var name_text: String = slot[1] if skill == slot[2] else NAMES[skill]
	if skill == &"charge": name_text = "破军升龙击"
	var key: String = "H+Z" if skill==&"wave_grab" else Keymap.key_label(skill,slot[0])
	var info := "%s  %s" % [key,name_text]
	if _can_continue(skill): return info+"  再点%s续招" % ("Z" if player.using_command else key)
	if not player.dungeon_cooldowns: return info
	if skill == &"awaken" and player.awaken_ready_left > 0: return info+"  可拔刀"
	var remaining: float = player.cooldown_left(skill)
	if remaining>0: return info+"  剩%d秒" % ceili(remaining)
	if player.SKILL_COOLDOWNS.has(skill): return info+"  冷却%s秒" % str(player.SKILL_COOLDOWNS[skill]).trim_suffix(".0")
	return info

func _orb(rect: Rect2, full: Texture2D, empty: Texture2D, fraction: float) -> void:
	draw_texture_rect(empty,rect,false)
	var level := clampf(fraction,0.0,1.0)
	if level <= 0: return
	var part := Rect2(0,1-level,1,level)
	draw_texture_rect_region(full,Rect2(rect.position+part.position*rect.size,part.size*rect.size),
		Rect2(part.position*full.get_size(),part.size*full.get_size()))

func _caption(rect: Rect2, value: String, font_size: int, tint: Color) -> void:
	var at := rect.position+Vector2(0,rect.size.y)
	draw_string_outline(FONT,at,value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,font_size,4,Color("#0b101a"))
	draw_string(FONT,at,value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,font_size,tint)

func _draw_boss_bar() -> void:
	draw_style_box(RAIL,Rect2(16,46,407,59))
	var portrait := Rect2(23,52,44,45)
	draw_rect(portrait,Color("#301a24"))
	var image_size := boss_portrait.get_size()
	var crop := minf(image_size.x,image_size.y) * 0.72
	draw_texture_rect_region(boss_portrait,portrait,Rect2((image_size.x-crop)/2,0,crop,crop))
	draw_rect(portrait,Color("#b79461"),false,1)
	label(77,71,"BOSS",14,Color("#ffab79"))
	label(128,71,boss_name,17,TEXT)
	if is_instance_valid(boss_actor) and boss_actor.opening_left > 0.0:
		var ink := Color("#ffe299")
		var tell := Rect2(292,53,114,19)
		draw_rect(tell,Color("#56372b"))
		var remaining: float = boss_actor.opening_left / boss_actor.OPENING_DURATION
		draw_rect(Rect2(292,71,114*remaining,2),ink)
		_caption(Rect2(292,51,114,17),"破绽  +%d%%" % boss_actor.OPENING_BONUS,13,ink)
	elif is_instance_valid(boss_actor) and "root_step" in boss_actor and boss_actor.root_step > 0:
		var ink := Color("#f8cd89")
		draw_rect(Rect2(292,53,114,19),Color("#3e3429"))
		_caption(Rect2(292,51,114,17),boss_actor.tell_text(),13,ink)
		for i in 3:
			draw_rect(Rect2(292+i*39,71,36,2),ink if i < boss_actor.root_step else Color("#635546"))
	var bar := Rect2(77,77,329,16)
	var fraction := float(boss_hp)/boss_max_hp
	draw_rect(bar.grow(1),Color("#ae8955"))
	draw_rect(bar,Color("#23151c"))
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*boss_trail,bar.size.y)),Color("#edac62"))
	var fill := Rect2(bar.position,Vector2(bar.size.x*fraction,bar.size.y))
	draw_rect(fill,Color("#ab3042"))
	draw_rect(Rect2(fill.position,Vector2(fill.size.x,4)),Color("#e56a61"))
	for i in range(1,10):
		var x := roundf(bar.position.x+bar.size.x*i/10)
		draw_line(Vector2(x,bar.position.y),Vector2(x,bar.end.y),Color("#3d1c2ebf"))
	_caption(Rect2(bar.position,Vector2(bar.size.x,13)),"%d%%" % ceili(100*fraction),12,TEXT)

func _draw() -> void:
	if not is_instance_valid(player):
		return
	var projection := _world_to_hud()
	for popup in popups:
		var t: float = popup.age
		var pos := _popup_position(popup,projection)
		var color: Color = popup.color
		color.a = minf(1.0, (0.7 - t) * 6.0)
		if popup.has("digits"):
			var x := pos.x
			for tex in popup.digits:
				draw_texture(tex,Vector2(x,pos.y-tex.get_height()),Color(1,1,1,color.a))
				x += tex.get_width()-4.0
			if not popup.suffix.is_empty():
				draw_string_outline(FONT,Vector2(x+5,pos.y),popup.suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,Color(0.14,0.12,0.16,color.a))
				draw_string(FONT,Vector2(x+5,pos.y),popup.suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
		else:
			draw_string_outline(FONT,pos,popup.text,HORIZONTAL_ALIGNMENT_LEFT,-1,popup.font_size,5, Color(0.14,0.12,0.16,color.a))
			draw_string(FONT,pos,popup.text,HORIZONTAL_ALIGNMENT_LEFT,-1,popup.font_size,color)
	if not objective.is_empty():
		draw_style_box(RAIL,Rect2(16,12,407,31))
		draw_string(FONT,Vector2(23,33),Keymap.hint_text(objective),HORIZONTAL_ALIGNMENT_CENTER,393,14,TEXT)
	if boss_max_hp > 0 and not map_open and not help_open:
		_draw_boss_bar()
	if technique_time > 0.0 and not map_open and not help_open:
		_draw_technique()
	if map_place.is_empty():
		draw_style_box(RAIL,Rect2(747,12,196,34))
		_caption(Rect2(747,16,196,19),stage_name,16,GOLD)
	if combo > 1 and combo_time > 0.0 and not map_open:
		var ink := Color("#ffe194")
		_caption(Rect2(776,172,76,34),str(combo),32,ink)
		draw_string_outline(FONT,Vector2(850,201),"连击",HORIZONTAL_ALIGNMENT_LEFT,-1,17,4,INK)
		label(850,201,"连击",17,ink)
		_caption(Rect2(778,207,143,17),"%d 伤害" % damage_total,13,TEXT)
	draw_rect(Rect2(0,448,960,92),Color("#141922"))
	draw_style_box(RAIL,Rect2(0,448,960,92))
	draw_texture_rect(PORTRAIT,Rect2(22,465,45,46),false)
	label(77,482,"奶蛙剑士",18,TEXT)
	var status: String = NAMES.get(player.action,"待机")
	if player.action==&"air_return" and player.downward_return: status = "空中坠斩"
	if player.sprinting: status = "疾跑"
	if player.buff_left > 0: status += " · 血狂"
	if player.frenzy_left > 0: status += " · 暴走"
	label(77,505,status,13,GOLD)
	label(23,526,"双击左右疾跑    空格 跳跃    C 搓招",12,MUTED)
	var hp: int = hp_value if hp_value >= 0 else Journey.MAX_HP
	var life := Rect2(243,444,87,87)
	var chain := Rect2(631,444,87,87)
	_orb(life,RED_ORB,EMPTY_RED,float(hp)/Journey.MAX_HP)
	_orb(chain,BLUE_ORB,EMPTY_BLUE,combo_time/COMBO_WINDOW)
	_caption(Rect2(life.position+Vector2(0,24),Vector2(87,23)),"%d/%d" % [hp,Journey.MAX_HP],15,TEXT)
	_caption(Rect2(chain.position+Vector2(0,24),Vector2(87,23)),str(combo) if combo_time>0 else "0",19,TEXT)
	_caption(Rect2(243,504,87,18),"生命",12,TEXT)
	_caption(Rect2(631,504,87,18),"连击",12,TEXT)
	var detail := hovered_slot
	for i in range(SLOTS.size()):
		var slot: Array = SLOTS[i]
		var input_action := _slot_skill(slot[2])
		var active: bool = player.action == input_action
		if input_action == &"attack":
			active = active or player.action in player.X_CUTS or player.action == &"backstep_cut"
		elif input_action == &"block":
			active = active or player.action == &"guard"
		elif input_action == &"awaken":
			active = active or player.action == &"awaken_slash"
		elif input_action == &"moon_slash":
			active = active or player.action == &"full_moon"
		elif input_action == &"charge":
			active = active or player.action in [&"charge_rise",&"charge_finish"]
		var rect := _slot_rect(i)
		draw_rect(rect,Color("#0b1016"))
		draw_rect(rect,Color("#dcb97b") if active or i == hovered_slot else Color("#675745"),false,1)
		var icon := Rect2(rect.position+Vector2(1,4),Vector2(29,29))
		_slot_icon(i,icon)
		var remaining: float = player.cooldown_left(input_action)
		if active:
			draw_texture_rect(SKILL_FLASH,rect,false)
			if hovered_slot < 0: detail = i
		if _can_continue(input_action):
			_caption(Rect2(rect.position+Vector2(0,18),Vector2(rect.size.x,14)),"续",13,GOLD)
		elif remaining > 0.0:
			var fraction: float = remaining / player.SKILL_COOLDOWNS[input_action]
			var height := rect.size.y * fraction
			draw_rect(Rect2(rect.position+Vector2(1,rect.size.y-height),Vector2(rect.size.x-2,height)),Color("#080c15c9"))
			_caption(Rect2(rect.position+Vector2(0,13),Vector2(rect.size.x,15)),str(ceili(remaining)),15,TEXT)
		elif input_action == &"awaken" and player.awaken_ready_left > 0.0:
			draw_rect(rect,GOLD,false,2)
			_caption(Rect2(rect.position+Vector2(0,19),Vector2(rect.size.x,15)),"拔刀",12,GOLD)
		var key_pos := rect.position+Vector2(3,13)
		var keycap: String = Keymap.key_label(input_action,slot[0])
		draw_string_outline(FONT,key_pos,keycap,HORIZONTAL_ALIGNMENT_LEFT,-1,12,4,INK)
		draw_string(FONT,key_pos,keycap,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
	var info := _slot_description(detail) if detail >= 0 else "指向图标查看技能"
	if detail < 0 and _slot_skill(&"rise")==&"silver_fall": info = "空中 下+普攻 · 银光落刃"
	if player.action == &"down":
		var wait: float = player.cooldown_left(&"rebound")
		info = "倒地按住 V 受身" if wait <= 0 else "受身冷却 %d 秒" % ceili(wait)
	elif player.reverse_window > 0:
		info = "背后受击  ·  J 逆转反击"
	elif player.action == &"reverse_cut" and player.cut_connected:
		info = "逆转命中  ·  J 连斩 / F 抓取"
		if player.cooldown_left(&"wave_grab")<=0: info = "J 连斩 / F 噬魂 / H+Z 裂波斩"
	elif player.action == &"rebound":
		info = "松 V 起身 · W/S 换线"
	elif player.action == &"dodge":
		info = "J 后跳斩 · 出刀结束闪避"
		if player.backstep_counter == player.BackstepCounter.GRAB: info = "落地出手 · A/D 选抓取方向"
		elif player.backstep_counter == player.BackstepCounter.READY and player.cooldown_left(&"soul_hand")<=0: info = "闪过重击 · F 落地反抓"
	elif player.action == &"backstep_cut":
		info = "Z 银光落刃 · 就地反打" if player.can_backstep_dive() else "后跳斩"
	elif player.action == &"air_cut" and player.air_contact and not player.chain_queued:
		info = "A/D + J 定向追斩 · S + J 砸地"
	elif player.landing_grab == player.LandingGrab.DESCENDING:
		info = "急降追抓  ·  松 F 抛投"
	elif player.landing_grab == player.LandingGrab.READY and player.cooldown_left(&"soul_hand") <= 0:
		info = "坠击命中  ·  F 落地追抓"
	elif player.can_chase_wall_throw():
		info = "撞柱反弹 · J 追斩"
		if player.cooldown_left(&"rise") <= 0: info += " / Z 上挑"
	elif player.throw_released and player.cooldown_left(&"dodge") <= 0:
		info = "抛投收招  ·  K 后跳"
	elif player.grip_resisted:
		info = "抓取受阻 · K 后跳" if player.cooldown_left(&"dodge") <= 0 else "抓取受阻"
	elif player.action == &"soul_hand" and is_instance_valid(player.absorb_target):
		var grip_key := "Z" if player.using_command else "F"
		info = "松 %s 抛投" % grip_key
		if player.absorb_target.bleeding_at_grip:
			info = "汲血 %d/%d · 松 %s 喷击" % [player.blood_charges,player.BLOOD_CHARGE_MAX,grip_key]
	elif player.action == &"slam":
		if player.elevation > 0:
			info = "再点 I · 提前落刀"
			if player.chain_queued: info = "提前落刀"
			elif player.action_held_time >= player.LONG_PRESS: info = "远跳 · 再点 I 落刀"
		elif player.air_contact:
			if player.cooldown_left(&"wave_grab") <= 0: info = "挑空 · H+Z 裂波斩"
			elif player.cooldown_left(&"soul_hand") <= 0: info = "挑空 · F 抓取"
	elif player.action == &"cross" and player.last_frame < player.CROSS_FINISH_START:
		info = "末刀将放出血十字" if player.chain_queued else "再点 L · 放出血十字"
		if player.can_cross_grab(): info = "F 汲血抓取 / L 血十字"
	elif player.action == &"scoop" and player.air_contact:
		info = "捞起 · 1 下斩砸地"
		if player.cooldown_left(&"soul_hand") <= 0: info += " / F 抓取"
	elif player.action == &"draw_slash":
		info = "拔刀命中 · Z 上挑 / F 抓取" if player.cut_connected else "拔刀斩"
	elif player.action == &"ghost_flash" and player.cut_connected:
		info = "方向 + F 抓取 / Z 上挑"
	elif player.action == &"ghost_slash":
		if player.ghost_release_at < 0:
			info = "鬼斩蓄满  ·  松键出刀" if player.elapsed >= player.GHOST_FULL else "鬼斩蓄力  %d%%" % int(100*player.elapsed/player.GHOST_FULL)
		elif player.air_contact:
			info = "鬼斩挑空  ·  空格 追击"
	elif player.action == &"moon_slash":
		var key := "Z" if player.using_command else "6"
		info = "已接满月斩" if player.chain_queued else "方向 + %s 追加满月斩" % key
		if player.air_contact and not player.chain_queued and player.cooldown_left(&"soul_hand") <= 0:
			info = "%s 满月斩  /  F 抓浮空" % key
	elif player.action == &"full_moon" and player.air_contact:
		info = "满月挑空  ·  空格 追击"
		if player.cooldown_left(&"wave_grab") <= 0: info = "空格 追击 / H+Z 裂波斩"
		elif player.cooldown_left(&"soul_hand") <= 0: info = "空格 追击 / F 抓取"
	elif player.action == &"slash_3" and player.air_contact:
		info = "三刀挑空  ·  空格 低跳追斩"
	elif player.action == &"silver_fall" and player.air_contact:
		if player.cooldown_left(&"wave_grab") <= 0: info = "震波挑空  ·  H+Z 裂波斩"
		elif player.cooldown_left(&"soul_hand") <= 0: info = "震波挑空  ·  F 抓取"
	elif player.action == &"rise" and player.air_contact:
		info = "上挑命中  ·  空格 追击"
		if player.cooldown_left(&"wave_grab") <= 0: info = "空格 追击 / H+Z 裂波斩"
		elif player.cooldown_left(&"soul_hand") <= 0: info = "空格 空追  /  F 抓浮空"
	elif player.action == &"quick_pair":
		info = "J 连突刺 / 2 破军" if player.cut_connected and player.cooldown_left(&"charge") <= 0 else "再点 J 追加连突刺"
	elif player.action == &"dash_thrust" and player.cut_connected:
		if player.cooldown_left(&"rise") <= 0: info = "突刺命中 · Z 上挑"
		if player.cooldown_left(&"soul_hand") <= 0:
			info = "Z 上挑 / F 近身抓取" if player.cooldown_left(&"rise") <= 0 else "F 近身抓取"
	elif player.action == &"charge":
		info = "肩撞受阻" if player.shoulder_blocked else "破军升龙击"
	elif player.action == &"charge_rise" and player.cut_connected:
		if player.air_contact: info = "破军挑空  ·  空格 追击"
		if player.wields_heavy_sword():
			info = "空格 追击 / J 重剑下劈" if player.air_contact else "J 重剑下劈"
	elif player.sprinting and detail < 0 and exit_hint.is_empty():
		var wait: float = player.cooldown_left(&"charge")
		info = "破军冷却 %d 秒" % ceili(wait) if wait > 0 else "2 破军升龙击"
	elif player.action == &"triple_cut":
		info = "三段斩  %d / 3" % (player.rush_cut_stage+1)
		if player.rush_cut_stage < 2: info += "  ·  Z 续段" if player.using_command else "  ·  1 续段"
		elif player.air_contact:
			info = "挑空 · 空格 追击"
			if player.cooldown_left(&"soul_hand") <= 0: info += " / F 抓投"
			if player.cooldown_left(&"wave_grab") <= 0: info += " / H+Z 裂波"
	elif player.action == &"soul_grasp" and player.soul_grasp_absorb_left > 0:
		info = "聚敌 %d  ·  松 E 斩击" % player.vortex_targets.size()
	elif player.action == &"soul_grasp" and player.cut_connected:
		info = "斩击命中  ·  Z 上挑 / F 抓取"
		if player.cooldown_left(&"wave_grab") <= 0: info = "Z 上挑 / F 抓投 / H+Z 裂波"
	elif player.action == &"wave_grab" and is_instance_valid(player.wave_victim):
		info = "← 向左抛   A/D 改向" if player.wave_throw_side < 0 else "向右抛 →   A/D 改向"
	elif player.can_riposte():
		info = "招架成功  ·  持 H 点 J 反刺"
	elif player.action == &"thrust" and player.cut_connected:
		info = "保持 H 点 Z  ·  裂波斩" if Input.is_action_pressed("block") else "反刺命中  ·  J 连斩 / F 抓取"
	elif player.action == &"guard" and detail < 0:
		var left: float = player.cooldown_left(&"wave_grab")
		info = "裂波斩冷却 %d 秒" % ceili(left) if left > 0 else "格挡中按 Z · 裂波斩"
	elif not exit_hint.is_empty() and detail < 0:
		info = exit_hint
	if hovered_slot >= 0: info = _slot_description(hovered_slot)
	elif detail < 0: info = Keymap.hint_text(info)
	label(735,483,info,17,GOLD)
	var shortcuts := "F1 帮助  M 地图  N 任务  Esc 菜单" if hp_value >= 0 else ("F1 帮助  F6 练招  F7 霸体  P 反击" if in_training else "F1 帮助   M 地图   N 任务")
	label(735,504,shortcuts,13,TEXT)
	var sound_hint := "F5 音效 " + ("开" if player.ha_enabled else "关")
	# F2 键位方案提示：显示当前方案名，切到 DNF 时金色高亮。
	var key_hint := "F2 " + Keymap.hint()
	var key_tint := GOLD if Keymap.is_dnf else MUTED
	if hp_value >= 0:
		var stock := "3  药剂 ×%d" % Journey.potions
		if potion_cooldown > 0.0:
			stock += "（%d秒）" % ceili(potion_cooldown)
		label(735,525,stock,12,GOLD if Journey.potions > 0 else MUTED)
		label(812,525,key_hint,11,key_tint)
		label(878,525,sound_hint,11,MUTED)
	else:
		label(735,525,sound_hint,11,MUTED)
		label(802,525,key_hint,11,key_tint)
		if not in_training: label(878,525,"B 武器背包",12,GOLD)
	if help_open:
		draw_rect(Rect2(0,0,960,540),Color(0.05,0.06,0.09,0.74))
		draw_style_box(WINDOW,Rect2(222,26,516,491))
		label(253,81,"战斗指令" if commands_open else "操作说明",26)
		label(382,79,"Tab 翻页",13,GOLD)
		if hp_value >= 0:
			label(449,78,"Esc 继续    Backspace 撤退回城",14,GOLD)
		else:
			label(545,78,"F1 / Esc  返回游戏",14,GOLD)
		if commands_open:
			label(255,124,"下表以朝右为例。向左出招时互换 A 和 D。",17,TEXT)
			label(255,150,"点一行或按 1–8 切换指令锁，快捷键始终可用。",16,TEXT)
			for i in COMMAND_ROWS.size():
				var row: Array = COMMAND_ROWS[i]
				var y := int(COMMAND_LIST.position.y)+20+i*COMMAND_ROW_HEIGHT
				var locked := Journey.command_locked(row[0])
				draw_line(Vector2(254,y-20),Vector2(707,y-20),Color("#665846"))
				label(255,y,"%d  %s" % [i+1,row[1]],17,GOLD)
				label(275,y+16,"快捷键  "+row[2],13,MUTED)
				label(405,y,Keymap.hint_text(row[3]),16,MUTED if locked else TEXT)
				label(653,y,"已锁定" if locked else "启用",15,GOLD if locked else MUTED)
				label(405,y+16,Keymap.hint_text(row[4]),14,TEXT)
			var footer := "设置保存失败，请重试。" if command_save_failed else "指令与快捷键共用冷却。空中 下+普攻 发动银光落刃。"
			label(255,499,footer,15,GOLD)
			return
		for i in range(HELP.size()):
			var yy := 108 + 22*i
			draw_line(Vector2(251,yy+8),Vector2(709,yy+8),Color("#393d48"))
			if not in_training and HELP[i][0] == "P（修炼场）":
				label(254,yy,"M  地图",15,GOLD)
				label(458,yy,"展开街区 / 副本地图",15)
				continue
			label(254,yy,Keymap.hint_text(HELP[i][0]),15,GOLD)
			label(458,yy,Keymap.hint_text(HELP[i][1]),15)
		label(254,508,"普攻命中后可立即接",12,GOLD)
		label(391,508,Keymap.hint_text("2 捞斩 / Z 上挑 / F 抓取 / L 十字斩 / H+Z 裂波斩 / 疾跑+1 三段斩"),12,TEXT)
