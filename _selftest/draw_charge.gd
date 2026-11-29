extends "res://_selftest/journey_route.gd"

# 拔刀斩蓄力专项：
#   按住保持 F41 / 完全锁定 / 聚气序列按蓄力切帧(加法混合) / 满 2s 自动释放 / 松键即放 / 横向×2 / 纵深不变

func _setup() -> void:
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var hero = current_scene.player
	hero.position = hero.floor_bounds.get_center()
	hero.facing = 1
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = hero.floor_bounds.end-Vector2(10,10)
		mob.max_hp = 500
		mob.hp = 500
	for wall in get_nodes_in_group("dungeon_cover"):
		wall.position = hero.floor_bounds.position+Vector2(5,5)

func _fx_count(hero) -> int:
	if hero.draw_charge_fx != null and is_instance_valid(hero.draw_charge_fx):
		return 1
	return 0

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("draw_charge_%d.cfg" % OS.get_process_id())
	route.dungeon = 0
	route.room = 0

	# === 场景1：按住蓄力 → 满 2s 自动释放（全程不松键）→ 横向×2 命中远目标 ===
	await _setup()
	var hero = current_scene.player
	var foes := get_nodes_in_group("fighter_targets")
	var far = foes[0]
	far.position = hero.position+Vector2(300,0)  # 基础 196 够不到，满蓄力 392 够得到
	var p0: Vector2 = hero.position
	var f0: int = hero.facing
	_key(KEY_7,true)
	for i in 24: await physics_frame
	_expect(hero.action==&"draw_slash" and hero.draw_release_at<0,"按住进入拔刀蓄力段")
	_expect(hero.sprite.animation==&"quick_pair" and hero.sprite.frame==5,"蓄力保持 F41(quick_pair 第5帧)")
	_expect(_fx_count(hero)==1,"蓄力中身上挂聚气序列特效")
	var fx_mat: Material = hero.draw_charge_fx.material
	_expect(fx_mat is ShaderMaterial and fx_mat.shader == preload("res://effects/pixel_sequence_add.gdshader"),"聚气特效用加法混合")
	_key(KEY_D,true)
	for i in 20: await physics_frame
	_expect(hero.position.distance_to(p0)<1.0 and hero.facing==f0,"蓄力期间完全锁定：按方向键不移动不转向")
	_key(KEY_D,false)
	# 继续按住直到跨过 2s：应自动释放，不需要松键
	for i in 90: await physics_frame  # 累计 134 帧 ≈ 2.23s > 2s
	_expect(hero.draw_release_at>=0,"满 2s 自动释放：未按松键也进入挥砍段")
	_expect(hero.draw_charge_power>=0.999,"自动释放时为满蓄力 power=1")
	_expect(_fx_count(hero)==0,"释放后聚气特效已回收")
	for i in 16: await physics_frame
	_expect(far.hp<500,"满蓄力横向×2 命中 300 远处目标")
	_key(KEY_7,false)  # 收尾：松开物理按键，避免影响下个场景

	# === 场景2：未满 2s 松键即放，按当前比例算范围（够不到远目标） ===
	await _setup()
	hero = current_scene.player
	foes = get_nodes_in_group("fighter_targets")
	far = foes[0]
	far.position = hero.position+Vector2(300,0)
	_key(KEY_7,true)
	for i in 24: await physics_frame  # 蓄力约 0.4s，power≈0.2
	_expect(hero.draw_release_at<0 and hero.draw_charge_power>0,"松键前仍在蓄力且比例已增长")
	_key(KEY_7,false)
	await physics_frame
	_expect(hero.draw_release_at>=0,"未满 2s 松键即放")
	_expect(hero.draw_charge_power<0.999,"提前松键按当前比例，非满蓄力")
	for i in 16: await physics_frame
	_expect(far.hp==500,"提前松键范围不足，打不到 300 远目标")

	# === 场景3：零蓄力点按，基础范围（对照） ===
	await _setup()
	hero = current_scene.player
	foes = get_nodes_in_group("fighter_targets")
	far = foes[0]
	far.position = hero.position+Vector2(300,0)
	_tap(KEY_7)
	for i in 16: await physics_frame
	_expect(far.hp==500,"零蓄力点按：基础横向 196 打不到 300 远目标")

	# === 场景4：蓄力只放大横向，纵深不变 ===
	await _setup()
	hero = current_scene.player
	foes = get_nodes_in_group("fighter_targets")
	var deep = foes[0]
	deep.position = hero.position+Vector2(60,80)  # 横向在范围内，纵深超 52
	_key(KEY_7,true)
	for i in 140: await physics_frame
	_key(KEY_7,false)
	for i in 16: await physics_frame
	_expect(deep.hp==500,"满蓄力纵深仍为 52：y=80 目标躲过")

	# === 场景5：聚气序列按蓄力比例推进帧号（黄→红渐进） ===
	await _setup()
	hero = current_scene.player
	_key(KEY_7,true)
	for i in 6: await physics_frame
	var charge_shader: ShaderMaterial = hero.draw_charge_fx.material
	var started: float = charge_shader.get_shader_parameter("started")
	var rate: float = charge_shader.get_shader_parameter("rate")
	var early := floori((preload("res://effects/pixel_fx.gd").seconds-started)*rate)
	for i in 80: await physics_frame
	var late := floori((preload("res://effects/pixel_fx.gd").seconds-started)*rate)
	_expect(late>early and late<26 and charge_shader.get_shader_parameter("count")==26,"聚气序列随蓄力推进切帧")
	_key(KEY_7,false)

	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(200)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[DRAW CHARGE] failures=",failures)
	quit(1 if failures else 0)
