extends Node2D

# 临时取证脚本：玩家贴脸木桩触发暴走，验证冲击波伤害 + 出血红染 + 飘字。
# 用后即删，不参与游戏与自测。

func _ready() -> void:
	await get_tree().process_frame
	var packed := load("res://arena/main.tscn") as PackedScene
	var main: Node = packed.instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().process_frame
	await get_tree().process_frame
	var player = main.get_node("Actors/Player")
	var dummy = main.get_node("Actors/Dummy")
	# 玩家挪到木桩左侧 80px（冲击波半径 150 内）
	player.position = dummy.position + Vector2(-80.0, 0.0)
	await get_tree().physics_frame
	player._start(&"frenzy")
	var ticks: int = 0
	for i in range(480):
		await get_tree().physics_frame
		ticks = dummy._bleed_jumps
		if i == 25:  # 冲击波命中瞬间（frenzy 第6帧附近）截第一张
			var img1 := get_viewport().get_texture().get_image()
			var c1: Vector2 = dummy.global_position
			img1.get_region(Rect2i(int(c1.x) - 260, int(c1.y) - 240, 520, 300)) \
				.save_png(OS.get_temp_dir().path_join("bleed_hit.png"))
		if i == 90:  # 首个 clock 跳伤后（≈1.5s）截第二张：红染 + 飘字
			var img2 := get_viewport().get_texture().get_image()
			var c2: Vector2 = dummy.global_position
			img2.get_region(Rect2i(int(c2.x) - 260, int(c2.y) - 240, 520, 300)) \
				.save_png(OS.get_temp_dir().path_join("bleed_tick.png"))
			print("[BLEEDSHOT] tick时 bleed_left=", dummy.bleed_left, " jumps_left=", ticks)
	print("[BLEEDSHOT] done, total_ticks=", 5 - ticks if ticks > 0 else 5,
		" bleed_left=", dummy.bleed_left)
	get_tree().quit()
