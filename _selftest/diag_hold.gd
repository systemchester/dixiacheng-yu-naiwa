extends Node2D

## micro test：_hold_layer 的定格层在动画真实播完后是否存活（disconnect 是否生效）。

const FRAMES: SpriteFrames = preload("res://art/fx_awaken_lava_base_n_frames.tres")

func _ready() -> void:
	await get_tree().process_frame
	var fx: AnimatedSprite2D = AwakenLavaFx._hold_layer(self, FRAMES, Vector2.ZERO, false, 0, 15.0)
	print("[HOLDTEST] spawned, playing=", fx.is_playing())
	await get_tree().create_timer(1.0).timeout
	print("[HOLDTEST] 1s后: valid=", is_instance_valid(fx), " visible=", fx.visible if is_instance_valid(fx) else false, " frame=", fx.frame if is_instance_valid(fx) else -1, " playing=", fx.is_playing() if is_instance_valid(fx) else false)
	await get_tree().create_timer(0.5).timeout
	print("[HOLDTEST] 1.5s后(应仍在保持): valid=", is_instance_valid(fx))
	get_tree().quit(0)
