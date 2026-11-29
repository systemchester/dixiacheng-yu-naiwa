extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("combat_fx_%d.cfg"%OS.get_process_id())
	route.dungeon = 0
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var hero = current_scene.player
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.set_physics_process(false)
		enemy.position = hero.floor_bounds.end
	hero.position = hero.floor_bounds.get_center()
	for side: int in [1,-1]:
		hero.facing = side
		_tap(KEY_J)
		var slash: SlashFx
		for tick in 45:
			await physics_frame
			for child in hero.sprite.get_children():
				if child is SlashFx: slash = child
			if slash: break
		_expect(is_instance_valid(slash),"J 触发刀光")
		if slash:
			var px := slash._px_node
			_expect(px.baked_frames != null and px._track == null,"首次出刀直接读取图集")
			_expect(slash.position.x*side > 0 and px._color.scale.x==side and px._light.scale.x==side,"剑光和发光层同时镜像")
			var tracking: Vector2 = hero.global_position
			var slash_before := slash.global_position
			hero.position += Vector2(17,-8)
			_expect(slash.global_position.is_equal_approx(slash_before+Vector2(17,-8)),"移动后仍锁定武器")
			hero.position = tracking
		for tick in 70: await physics_frame
	var target_body = get_nodes_in_group("fighter_targets")[0]
	hero.facing = 1
	target_body.position = hero.position + Vector2(84, 0)
	target_body.hp = 1000
	hero._start(&"slash_2")
	hero._advance(1)
	var early_trail := false
	for child in hero.sprite.get_children():
		if child is SlashFx: early_trail = true
	_expect(early_trail and target_body.hp == 1000, "第二刀在剑锋开始横扫时亮起")
	hero._advance(2)
	_expect(target_body.hp < 1000, "第二刀在原命中帧扣血")
	var flash_at_wound := false
	for child in current_scene.get_children():
		if child is FlashFx and child.global_position.distance_to(target_body.art.to_global(target_body._bleed_local)) < 0.1:
			flash_at_wound = true
	_expect(flash_at_wound, "命中闪光与首跳出血共用伤口位置")
	hero._start(&"idle")
	target_body.position = hero.floor_bounds.end
	var holder := Node2D.new()
	holder.position = Vector2(93,74)
	holder.scale = Vector2(1.25,1.25)
	current_scene.add_child(holder)
	var target: Vector2 = hero.global_position + Vector2(-80,-65)
	var enemy_fx := EnemyAttackFx.spawn_melee_slash(holder,target,-1,120)
	var world_slash := SlashFx.spawn(holder,&"slash_1",target,1,{})
	_expect(enemy_fx.global_position.is_equal_approx(target) and world_slash.global_position.is_equal_approx(target),"有父节点变换时仍命中世界坐标")
	var valid := true
	for id in PxFxHelper.CombatSheets.SHEETS:
		var px := PxFxHelper.spawn_effect(holder,id,-1,"blood",1.0,0.36)
		var sheet := px.baked_frames
		valid = valid and sheet != null and sheet.get_frame_count("color")==sheet.get_frame_count("light")
		px._process(0.10)
		valid = valid and px._track==null and px._shown>0
		px.free()
	_expect(valid,"全部战斗图集的着色、发光与换帧")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[COMBAT FX] failures=",failures)
	quit(int(failures>0))
