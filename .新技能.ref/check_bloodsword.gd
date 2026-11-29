extends SceneTree
func _init() -> void:
	var sf := load("res://art/fighter_frames.tres") as SpriteFrames
	var n := sf.get_frame_count(&"blood_sword")
	var spd := sf.get_animation_speed(&"blood_sword")
	print("BLOODSWORD frames=%d speed=%.1f" % [n, spd])
	quit()
