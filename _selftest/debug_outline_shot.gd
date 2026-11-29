extends Node2D

# 临时取证脚本：进入技能（霸体）后截屏存图，验证金色描边是否画在角色身上。
# 用后即删，不参与游戏与自测。

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var player = main.get_node("Actors/Player")
	player._start(&"soul_hand")
	for i in range(8):
		await get_tree().physics_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_temp_dir().path_join("outline_full.png"))
	# 裁玩家周边区域放大看描边
	var center: Vector2 = player.global_position
	var crop := img.get_region(Rect2i(int(center.x) - 120, int(center.y) - 220, 240, 240))
	crop.resize(480, 480, Image.INTERPOLATE_NEAREST)
	crop.save_png(OS.get_temp_dir().path_join("outline_crop.png"))
	print("[OUTLINESHOT] saved, armor_visible=", player._outline_copies[0].visible if player._outline_copies.size() > 0 else false)
	get_tree().quit()
