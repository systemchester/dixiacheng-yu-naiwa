extends "res://world/earth_wave.gd"

const FLIGHT_DISTANCE := 310.0

func _ready() -> void:
	remaining = FLIGHT_DISTANCE
	travel_speed = 465.0
	body_clearance = 100.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("dodgeable_waves")
	_layer(CrossSlashFx.FINISH_ARC_FRAMES,&"finish_arc",Vector2(74,106))
	_layer(CrossSlashFx.FINISH_CROSS_FRAMES,&"finish_cross",Vector2(82,110))

func _hit_body(mob: Node2D, source_x: float) -> void:
	if mob.receive_weapon_hit(weapon_damage,facing,0.0,source_x) and mark_on_hit:
		AwakenMarkFx.apply(mob)

# The parent renders its own wave. This variant renders two atlas sprites instead.
func _draw() -> void:
	pass

func _layer(frames: SpriteFrames, clip: StringName, size: Vector2) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.position = Vector2(0,-55)
	sprite.scale = size / frames.get_frame_texture(clip,0).get_size()
	sprite.flip_h = facing < 0
	add_child(sprite)
	var rate := 3.0*travel_speed/FLIGHT_DISTANCE
	PixelFX.play_clip(sprite,clip,rate/frames.get_animation_speed(clip))
