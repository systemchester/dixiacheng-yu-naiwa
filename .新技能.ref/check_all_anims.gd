extends SceneTree
func _init() -> void:
	var sf := load("res://art/fighter_frames.tres") as SpriteFrames
	for n in sf.get_animation_names():
		print("ANIM %-14s frames=%d speed=%.1f" % [n, sf.get_frame_count(n), sf.get_animation_speed(n)])
	quit()
