extends Control

const FONT := preload("res://arena/ui_font.tres")
const FRAME := preload("res://art/ui/iron/window.tres")
const BUTTON := preload("res://art/ui/enter_normal.png")
const BUTTON_HOVER := preload("res://art/ui/enter_hover.png")
const PANEL := Rect2(-163, -79, 326, 158)
const CONFIRM := Rect2(-47, 28, 94, 31)
var previously_paused := false
var hovered := false
var button_down := false

func open_notice() -> void:
	if visible: return
	previously_paused = get_tree().paused
	get_tree().paused = true
	hovered = CONFIRM.has_point(get_local_mouse_position() - size * 0.5)
	button_down = false
	show()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible:
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_KP_ADD or event.keycode == KEY_KP_ADD):
			open_notice()
			get_viewport().set_input_as_handled()
		return

	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_close()
	elif event is InputEventMouse:
		hovered = CONFIRM.has_point(make_input_local(event).position - size * 0.5)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed and button_down and hovered:
				_close()
			button_down = event.pressed and hovered
		queue_redraw()

func _close() -> void:
	hide()
	get_tree().paused = previously_paused

func _exit_tree() -> void:
	if visible:
		get_tree().paused = previously_paused

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#08090d64"))
	draw_set_transform((size * 0.5).round())
	draw_rect(Rect2(PANEL.position + Vector2(3, 5), PANEL.size), Color("#080808a8"))
	draw_style_box(FRAME, PANEL)
	draw_string_outline(FONT, Vector2(PANEL.position.x, -61), "提示", HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x, 15, 3, Color("#15131c"))
	draw_string(FONT, Vector2(PANEL.position.x, -61), "提示", HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x, 15, Color("#f2da9f"))
	draw_string(FONT, Vector2(PANEL.position.x, 2), "网络连接已断开", HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x, 20, Color("#fff1d6"))
	draw_texture_rect(BUTTON_HOVER if hovered else BUTTON, CONFIRM, false)
	draw_string(FONT, Vector2(CONFIRM.position.x, 49 + int(button_down and hovered)), "确定", HORIZONTAL_ALIGNMENT_CENTER, CONFIRM.size.x, 15, Color("#ffe6b4"))
