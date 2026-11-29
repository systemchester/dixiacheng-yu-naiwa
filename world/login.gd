extends Control

const FONT = preload("res://arena/ui_font.tres")
const BG_4K = preload("res://art/ui/login_bg_4k.png")
const WINDOW = preload("res://art/ui/iron/window.tres")
const RAIL = preload("res://art/ui/iron/rail.tres")
const BTN_NORMAL = preload("res://art/ui/enter_normal.png")
const BTN_HOT = preload("res://art/ui/enter_hover.png")

const GOLD := Color("#f3ce88")
const LIGHT := Color("#fff3dd")
const MUTED := Color("#b7c0cc")
const CRIMSON := Color("#ff6b4a")

const OPTIONS := ["开始游戏", "调试模式", "选项", "退出游戏"]
const OPTION_SUBS := ["ENTER GAME", "FX LAB", "OPTIONS", "QUIT"]
const MENU_X := 58.0
const MENU_Y0 := 232.0
const MENU_STEP := 56.0
const MENU_SIZE := Vector2(246.0, 46.0)

const PANEL_RECT := Rect2(168.0, 54.0, 624.0, 432.0)
const ROW_Y0 := 136.0
const ROW_H := 38.0
const RESET_RECT := Rect2(224.0, 424.0, 186.0, 42.0)
const CLOSE_RECT := Rect2(550.0, 424.0, 186.0, 42.0)

var selected_option := 0
var hover_option := -1
var debug_open := false
var debug_row := 0
var _hover_control := ""
var _ember_clock := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)

func _process(delta: float) -> void:
	_ember_clock += delta
	queue_redraw()

func _option_rect(index: int) -> Rect2:
	return Rect2(Vector2(MENU_X, MENU_Y0 + float(index) * MENU_STEP), MENU_SIZE)

func _row_minus_rect(row: int) -> Rect2:
	return Rect2(578.0, ROW_Y0 + float(row) * ROW_H + 5.0, 34.0, 26.0)

func _row_plus_rect(row: int) -> Rect2:
	return Rect2(716.0, ROW_Y0 + float(row) * ROW_H + 5.0, 34.0, 26.0)

func _row_toggle_rect(row: int) -> Rect2:
	return Rect2(598.0, ROW_Y0 + float(row) * ROW_H + 5.0, 132.0, 26.0)

func _debug_rows() -> Array[Dictionary]:
	return [
		{"key": "player_dmg", "label": "玩家伤害倍率", "kind": "step", "value": "%.2fx" % Journey.debug_player_damage},
		{"key": "enemy_dmg", "label": "敌人伤害倍率", "kind": "step", "value": "%.2fx" % Journey.debug_enemy_damage},
		{"key": "awaken2_spd", "label": "二觉演出倍速", "kind": "step", "value": "%.1fx" % Journey.debug_awaken2_speed},
		{"key": "no_cd", "label": "技能无冷却模式", "kind": "bool", "value": "开启" if Journey.debug_no_cooldown else "关闭", "on": Journey.debug_no_cooldown},
		{"key": "god_mode", "label": "角色无敌模式", "kind": "bool", "value": "开启" if Journey.debug_god_mode else "关闭", "on": Journey.debug_god_mode},
		{"key": "voice", "label": "战斗语音与音效", "kind": "bool", "value": "开启" if Journey.voice_enabled else "关闭", "on": Journey.voice_enabled},
		{"key": "bgm_db", "label": "背景音乐音量", "kind": "step", "value": "%.0f dB" % Journey.debug_bgm_db},
	]

func _adjust_row(row: int, delta_dir: int) -> void:
	match row:
		0:
			Journey.debug_player_damage = snappedf(clampf(Journey.debug_player_damage + float(delta_dir) * 0.25, 0.5, 3.0), 0.25)
		1:
			Journey.debug_enemy_damage = snappedf(clampf(Journey.debug_enemy_damage + float(delta_dir) * 0.25, 0.5, 3.0), 0.25)
		2:
			Journey.debug_awaken2_speed = snappedf(clampf(Journey.debug_awaken2_speed + float(delta_dir) * 0.1, 0.5, 1.5), 0.1)
		3:
			Journey.debug_no_cooldown = not Journey.debug_no_cooldown
		4:
			Journey.debug_god_mode = not Journey.debug_god_mode
		5:
			Journey.voice_enabled = not Journey.voice_enabled
		6:
			Journey.debug_bgm_db = snappedf(clampf(Journey.debug_bgm_db + float(delta_dir) * 2.0, -28.0, 0.0), 1.0)
			Music.apply_debug_volume()
	queue_redraw()

func _activate_option(index: int) -> void:
	match index:
		0:
			Journey.go(Journey.ROSTER)
		1:
			Journey.go(Journey.FX_DEBUG)
		2:
			debug_open = true
			debug_row = 0
			queue_redraw()
		3:
			get_tree().quit(0)

func _input(event: InputEvent) -> void:
	if Journey.changing:
		return
	if event is InputEventMouseMotion:
		var pos: Vector2 = (make_input_local(event) as InputEventMouseMotion).position
		if debug_open:
			_update_debug_hover(pos)
		else:
			var next_hover := -1
			for i in OPTIONS.size():
				if _option_rect(i).has_point(pos):
					next_hover = i
					selected_option = i
					break
			if next_hover != hover_option:
				hover_option = next_hover
				queue_redraw()
		return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
			return
		var pos: Vector2 = (make_input_local(event) as InputEventMouseButton).position
		get_viewport().set_input_as_handled()
		if debug_open:
			_click_debug(pos)
		else:
			for i in OPTIONS.size():
				if _option_rect(i).has_point(pos):
					selected_option = i
					_activate_option(i)
					return
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if debug_open:
			_key_debug(event)
		else:
			_key_menu(event)

func _key_menu(event: InputEventKey) -> void:
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		selected_option = posmod(selected_option - 1, OPTIONS.size())
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		selected_option = posmod(selected_option + 1, OPTIONS.size())
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_activate_option(selected_option)

func _key_debug(event: InputEventKey) -> void:
	var rows := _debug_rows()
	if event.is_action_pressed("ui_cancel"):
		debug_open = false
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		debug_row = posmod(debug_row - 1, rows.size())
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		debug_row = posmod(debug_row + 1, rows.size())
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_adjust_row(debug_row, -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right") or event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
		_adjust_row(debug_row, 1)
		get_viewport().set_input_as_handled()

func _update_debug_hover(pos: Vector2) -> void:
	var next_hover := ""
	var rows := _debug_rows()
	for i in rows.size():
		if rows[i].kind == "step":
			if _row_minus_rect(i).has_point(pos): next_hover = "m%d" % i
			elif _row_plus_rect(i).has_point(pos): next_hover = "p%d" % i
		else:
			if _row_toggle_rect(i).has_point(pos): next_hover = "t%d" % i
	if RESET_RECT.has_point(pos): next_hover = "reset"
	elif CLOSE_RECT.has_point(pos): next_hover = "close"
	if next_hover != _hover_control:
		_hover_control = next_hover
		queue_redraw()

func _click_debug(pos: Vector2) -> void:
	var rows := _debug_rows()
	for i in rows.size():
		if rows[i].kind == "step":
			if _row_minus_rect(i).has_point(pos):
				debug_row = i
				_adjust_row(i, -1)
				return
			if _row_plus_rect(i).has_point(pos):
				debug_row = i
				_adjust_row(i, 1)
				return
		elif _row_toggle_rect(i).has_point(pos):
			debug_row = i
			_adjust_row(i, 1)
			return
	if RESET_RECT.has_point(pos):
		Journey.reset_debug_params()
		Music.apply_debug_volume()
		queue_redraw()
		return
	if CLOSE_RECT.has_point(pos) or not PANEL_RECT.has_point(pos):
		debug_open = false
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(BG_4K, Rect2(0, 0, 960, 540), false)
	# Subtle left atmospheric vignette so menu typography pops cleanly while right-side artwork shines
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(490, 0), Vector2(410, 540), Vector2(0, 540)]),
		PackedColorArray([Color("#090d14eb"), Color.TRANSPARENT, Color.TRANSPARENT, Color("#090d14e0")])
	)
	_draw_embers()
	# Title block
	draw_string(FONT, Vector2(60, 84), "DNF_FIGHTER  ·  4K LOGIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)
	draw_string_outline(FONT, Vector2(58, 134), "奶蛙剑士", HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 6, Color("#140d0b"))
	draw_string(FONT, Vector2(58, 134), "奶蛙剑士", HORIZONTAL_ALIGNMENT_LEFT, -1, 46, LIGHT)
	draw_string_outline(FONT, Vector2(61, 170), "灰烬修炼场", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 4, Color("#140d0b"))
	draw_string(FONT, Vector2(61, 170), "灰烬修炼场", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#ffaa5c"))
	draw_rect(Rect2(60, 192, 240, 2), Color(GOLD, 0.72))
	draw_rect(Rect2(60, 196, 128, 1), Color(CRIMSON, 0.72))

	# Primary 3 options
	for i in OPTIONS.size():
		var rect := _option_rect(i)
		var hot := (i == selected_option) or (i == hover_option)
		draw_texture_rect(BTN_HOT if hot else BTN_NORMAL, rect, false)
		if hot:
			draw_rect(Rect2(rect.position.x - 10.0, rect.position.y + 10.0, 4.0, rect.size.y - 20.0), CRIMSON)
		draw_string(FONT, rect.position + Vector2(24, 31), OPTIONS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, LIGHT if hot else GOLD)
		draw_string(FONT, rect.position + Vector2(0, 30), OPTION_SUBS[i], HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 28.0, 11, Color(LIGHT if hot else MUTED, 0.78))

	draw_string(FONT, Vector2(58, 508), "W / S 选择   ·   J / Enter 确认   ·   支持鼠标点击", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(MUTED, 0.85))
	if debug_open:
		_draw_debug_modal()

func _draw_embers() -> void:
	for i in 16:
		var seed_x := float((i * 197 + 83) % 920)
		var speed := 22.0 + float(i % 5) * 8.0
		var y := fmod(540.0 - fmod(_ember_clock * speed + float(i * 41), 560.0), 560.0)
		var x := seed_x + sin(_ember_clock * 1.4 + float(i)) * 14.0
		var a := 0.25 + 0.35 * sin(_ember_clock * 2.5 + float(i))
		var col := CRIMSON if i % 3 == 0 else GOLD
		draw_circle(Vector2(x, y), 1.4 + float(i % 3) * 0.6, Color(col, clampf(a, 0.1, 0.65)))

func _draw_debug_modal() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color("#070a10c8"))
	draw_style_box(WINDOW, PANEL_RECT)
	draw_string(FONT, PANEL_RECT.position + Vector2(28, 40), "选项设置", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, LIGHT)
	draw_string(FONT, PANEL_RECT.position + Vector2(28, 62), "游戏音画与全局数值选项（战斗/二觉/无尽之塔即时生效）", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)
	draw_rect(Rect2(PANEL_RECT.position.x + 24, PANEL_RECT.position.y + 72, PANEL_RECT.size.x - 48, 1), Color(GOLD, 0.45))

	var rows := _debug_rows()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var ry := ROW_Y0 + float(i) * ROW_H
		var active := i == debug_row
		if active:
			draw_style_box(RAIL, Rect2(PANEL_RECT.position.x + 22, ry, PANEL_RECT.size.x - 44, ROW_H - 3))
		draw_string(FONT, Vector2(PANEL_RECT.position.x + 36, ry + 24), row.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, LIGHT if active else MUTED)
		if row.kind == "step":
			_draw_chip(_row_minus_rect(i), "-", _hover_control == "m%d" % i)
			draw_string(FONT, Vector2(612, ry + 24), row.value, HORIZONTAL_ALIGNMENT_CENTER, 104, 16, GOLD)
			_draw_chip(_row_plus_rect(i), "+", _hover_control == "p%d" % i)
		else:
			var col := Color("#7ce89e") if row.on else Color("#b6bcc7")
			_draw_chip(_row_toggle_rect(i), row.value, _hover_control == "t%d" % i, col)

	draw_texture_rect(BTN_HOT if _hover_control == "reset" else BTN_NORMAL, RESET_RECT, false)
	draw_string(FONT, RESET_RECT.position + Vector2(0, 27), "恢复默认", HORIZONTAL_ALIGNMENT_CENTER, RESET_RECT.size.x, 16, LIGHT if _hover_control == "reset" else GOLD)
	draw_texture_rect(BTN_HOT if _hover_control == "close" else BTN_NORMAL, CLOSE_RECT, false)
	draw_string(FONT, CLOSE_RECT.position + Vector2(0, 27), "保存并返回 (Esc)", HORIZONTAL_ALIGNMENT_CENTER, CLOSE_RECT.size.x, 16, LIGHT if _hover_control == "close" else GOLD)

func _draw_chip(rect: Rect2, title: String, hot: bool, ink: Color = LIGHT) -> void:
	draw_rect(rect, Color("#3a2a24" if hot else "#1d2431"))
	draw_rect(rect, GOLD if hot else Color("#5e6b7c"), false, 1.5)
	draw_string(FONT, rect.position + Vector2(0, 19), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, LIGHT if hot else ink)
