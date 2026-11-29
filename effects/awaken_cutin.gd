extends Control

const PORTRAIT := preload("res://art/ui/awakening_portrait.png")
# Frame the face, swept hair and claw from the transparent full-length artwork.
const BUST_UV := Rect2(0.40, 0.025, 0.60, 0.46)
const BUST_WIDTH := 500.0
const HUD_TOP := 450.0
const DURATION := 0.84
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)

func on_action_changed(action: StringName) -> void:
	if action == &"awaken":
		elapsed = 0.0
		show()
		set_process(true)
		queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		hide()
		set_process(false)
	else:
		queue_redraw()

func _draw() -> void:
	var enter := 1.0 - pow(1.0 - clampf(elapsed / 0.15, 0, 1), 3)
	var fade := smoothstep(0.55, DURATION, elapsed)
	var source := Rect2(BUST_UV.position * PORTRAIT.get_size(), BUST_UV.size * PORTRAIT.get_size())
	var bust_size := source.size * (BUST_WIDTH / source.size.x)
	var at := Vector2((enter - 1.0) * BUST_WIDTH - 12.0 * fade, HUD_TOP - bust_size.y)
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(960, 540))
	draw_texture_rect_region(PORTRAIT, Rect2(at, bust_size), source, Color(1, 1, 1, enter * (1.0 - fade)))
