extends Node2D

# 临时取证脚本：真实触发暴走（frenzy）动作，验证红环 ×2.4 与屏幕抖动被触发。
# 用后即删，不参与游戏与自测。

func _ready() -> void:
	# 等初始场景挂载完成（root 解锁），否则 add_child 到 root 会被拒
	await get_tree().process_frame
	var packed := load("res://arena/main.tscn") as PackedScene
	var main: Node = packed.instantiate()
	# 等价模拟真实运行：main 必须挂在场景树根下才能设为 current_scene
	# （previous 尝试挂探针根导致 setter 报 parent != root 被拒）
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().process_frame
	await get_tree().process_frame
	var player = main.get_node("Actors/Player")
	var cam: Camera2D = main.get_node("ShakeCamera")
	print("[BRKSHOT] main.has_shake=", main.has_method("shake"))
	player._start(&"frenzy")
	var shake_seen := false
	var fx: AnimatedSprite2D = null
	for i in range(180):
		await get_tree().physics_frame
		if i % 10 == 0:
			print("[BRKSHOT] i=%d action=%s frame=%d elapsed=%.2f" % [i, player.action, player.sprite.frame, player.elapsed])
		if not shake_seen and main._shake_left > 0.0:
			shake_seen = true
			print("[BRKSHOT] shake_engaged at physics_frame=%d offset=%s" % [i, cam.offset])
		for child in main.get_children():
			if child is BerserkFx:
				fx = child
		if fx != null and fx.frame >= 2:
			break
	print("[BRKSHOT] shake_seen=", shake_seen,
		" ring_found=", fx != null,
		" ring_scale=", fx.scale if fx != null else Vector2.ZERO,
		" ring_pos=", fx.global_position if fx != null else Vector2.ZERO,
		" player_pos=", player.global_position)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_temp_dir().path_join("berserk_big_full.png"))
	if fx != null:
		var c: Vector2 = fx.global_position
		var crop := img.get_region(Rect2i(int(c.x) - 380, int(c.y) - 260, 760, 340))
		crop.save_png(OS.get_temp_dir().path_join("berserk_big_crop.png"))
	print("[BRKSHOT] saved")
	get_tree().quit()
