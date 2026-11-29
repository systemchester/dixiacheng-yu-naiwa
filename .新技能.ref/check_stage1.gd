extends SceneTree

func _init() -> void:
	var sf := load("res://art/fighter_frames.tres") as SpriteFrames
	var names := sf.get_animation_names()
	var expect := ["frenzy","eruption","cross","slam","soul_hand","soul_grasp","earth_crush","blood_sword"]
	var pass_n := 0
	for e in expect:
		var ok := names.has(StringName(e))
		var cnt := sf.get_frame_count(StringName(e)) if ok else -1
		var spd := sf.get_animation_speed(StringName(e)) if ok else -1.0
		print("ANIM %-12s exists=%s frames=%d speed=%.1f" % [e, ok, cnt, spd])
		if ok and spd == 18.0 and cnt > 0:
			pass_n += 1
	print("STAGE1_RESULT pass=%d/%d" % [pass_n, expect.size()])
	quit()
