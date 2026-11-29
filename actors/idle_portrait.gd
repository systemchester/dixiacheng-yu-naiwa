extends AnimatedSprite2D

@export var display_height := 117.0

func _ready() -> void:
	var frame_tex := sprite_frames.get_frame_texture(&"idle", 0)
	var foot: Vector2 = sprite_frames.get_meta(&"foot", Vector2(frame_tex.get_width() * 0.5, frame_tex.get_height()))
	var height: float = sprite_frames.get_meta(&"standing_height", float(frame_tex.get_height()))
	centered = false
	offset = -foot
	scale = Vector2.ONE * display_height / height
	play(&"idle")
