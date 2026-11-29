extends Control

signal revived

const FONT := preload("res://arena/ui_font.tres")
const WINDOW := preload("res://art/ui/iron/window.tres")
const BUTTON := preload("res://art/ui/enter_normal.png")
const HIGHLIGHT := preload("res://art/ui/enter_hover.png")
const OPTIONS := ["继续战斗", "返回城镇"]
const REVIVE_OPTIONS := ["使用 1 枚复活币", "放弃挑战"]
const BUTTONS := [Rect2(-90,-36,180,38), Rect2(-90,12,180,38)]
const REVIVE_DELAY_MS := 3000
var selected := 0
var pressed_button := -1
var revival := false
var save_failed := false
var offer_at_ms := 0

func _ready() -> void:
	name = "DungeonPause"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	hide()

func begin_defeat() -> void:
	if revival: return
	revival = true
	save_failed = false
	get_parent().move_child(self,-1)
	hide()
	offer_at_ms = Time.get_ticks_msec()+REVIVE_DELAY_MS

func fall_finished() -> void:
	if not revival: return
	if Journey.available_revives == 0:
		revival = false
		Journey.finish(false)
		return
	set_process(true)

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() < offer_at_ms: return
	set_process(false)
	_open()

func _open() -> void:
	selected = 0
	pressed_button = -1
	get_tree().paused = true
	show()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if Journey.changing: return
	if revival and not visible:
		get_viewport().set_input_as_handled()
		return
	if not visible:
		if get_tree().paused or not event.is_action_pressed("ui_cancel"): return
		_open()
		get_viewport().set_input_as_handled()
		return

	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		if revival:
			selected = 1
		else:
			_choose(0)
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up") or event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		selected = 1 - selected
	elif revival and (event.is_action_pressed("attack") or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER])):
		_choose(selected)
	elif not revival and (event.is_action_pressed("attack") or event.is_action_pressed("ui_accept")):
		_choose(selected)
	elif not revival and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_BACKSPACE:
		_choose(1)
	elif event is InputEventMouse:
		var point: Vector2 = make_input_local(event).position - (size * 0.5).round()
		var hovered := -1
		for i in BUTTONS.size():
			if BUTTONS[i].has_point(point):
				hovered = i
				selected = i
				break
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed_button = hovered
			else:
				if hovered >= 0 and hovered == pressed_button: _choose(hovered)
				pressed_button = -1
	queue_redraw()

func _choose(index: int) -> void:
	if revival and index == 0 and Journey.spend_revive_coin() != OK:
		save_failed = true
		return
	hide()
	get_tree().paused = false
	if revival:
		revival = false
		if index == 0: revived.emit()
		else: Journey.finish(false)
	elif index == 1:
		Journey.return_from_expedition()

func _exit_tree() -> void:
	if revival or visible: get_tree().paused = false

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#080b12a8"))
	draw_set_transform((size * 0.5).round())
	draw_style_box(WINDOW,Rect2(-182,-100,364,200))
	var heading := "%s   ·   复活币 ×%d" % ["角色阵亡" if revival else "副本暂停",Journey.revive_coins]
	draw_string(FONT,Vector2(-160,-58),heading,HORIZONTAL_ALIGNMENT_CENTER,320,21,Color("#f2d59a"))
	for i in OPTIONS.size():
		var rect: Rect2 = BUTTONS[i]
		draw_texture_rect(HIGHLIGHT if selected == i else BUTTON,rect,false)
		var caption: String = REVIVE_OPTIONS[i] if revival else OPTIONS[i]
		draw_string(FONT,rect.position + Vector2(0,25),caption,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,17,Color("#fff1cf"))
	var town: String = Journey.TOWNS[Journey.expedition_origin].title
	var hint := "本次可复活 %d 次   ·   返回%s将结束挑战" % [Journey.available_revives,town]
	if revival:
		hint = "本次可复活 %d 次   ·   ↑↓ 选择   ·   J 确认" % Journey.available_revives
		if save_failed: hint = "保存失败，复活币已保留。请重试。"
	draw_string(FONT,Vector2(-165,78),hint,HORIZONTAL_ALIGNMENT_CENTER,330,14,Color("#d0beb0"))
