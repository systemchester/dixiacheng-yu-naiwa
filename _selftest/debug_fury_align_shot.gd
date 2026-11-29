extends Node2D

# 临时取证脚本：开启血之狂暴 buff 后截屏存图，验证飘血底缘是否对齐奶蛙脚底。
# 用后即删，不参与游戏与自测。

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var player = main.get_node("Actors/Player")
	player.buff_left = 999.0
	for i in range(5):
		await get_tree().physics_frame
	var fx: AnimatedSprite2D = player._fury_fx
	var tex: Texture2D = player.sprite.sprite_frames.get_frame_texture(player.sprite.animation, player.sprite.frame)
	var atlas := tex as AtlasTexture
	print("[FURYSHOT] player_global=", player.global_position,
		" sprite_pos.y=", player.sprite.position.y,
		" action=", player.sprite.animation,
		" region=", atlas.region, " margin=", atlas.margin,
		" get_size=", tex.get_size(),
		" fx_pos.y=", fx.position.y,
		" fx_bottom_sprite_local=", fx.position.y + BloodFuryFx.DISPLAY_HALF_HEIGHT)
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_temp_dir().path_join("fury_align_full.png"))
	# 裁玩家周边区域放大看飘血与脚底相对位置
	var center: Vector2 = player.global_position
	var crop := img.get_region(Rect2i(int(center.x) - 120, int(center.y) - 220, 240, 240))
	crop.resize(480, 480, Image.INTERPOLATE_NEAREST)
	crop.save_png(OS.get_temp_dir().path_join("fury_align_crop.png"))
	print("[FURYSHOT] saved")
	get_tree().quit()
