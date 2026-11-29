extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("draw_slash_%d.cfg" % OS.get_process_id())
	route.dungeon = 0
	route.room = 0
	for sample in ["sweep","cover","shield","empty","interrupt","combo"]:
		change_scene_to_file(route.DUNGEONS[0].scene)
		await scene_changed
		var hero = current_scene.player
		hero.position = hero.floor_bounds.get_center()
		hero.facing = 1
		var foes := get_nodes_in_group("fighter_targets")
		for mob in foes:
			mob.set_physics_process(false)
			mob.position = hero.floor_bounds.end-Vector2(10,10)
			mob.max_hp = 500
			mob.hp = 500
		var covers := get_nodes_in_group("dungeon_cover")
		for wall in covers: wall.position = hero.floor_bounds.position+Vector2(5,5)
		var front = foes[0]
		var rear = foes[1]
		var edge = foes[2]
		var high = foes[3]
		var guard = foes[4]
		if sample!="empty": front.position = hero.position+Vector2(56,0)
		match sample:
			"sweep":
				rear.position = hero.position-Vector2(138,18)
				edge.position = hero.position+Vector2(162,47)
				high.position = hero.position+Vector2(47,16)
				high.air_elevation=127
			"cover":
				covers[0].position=hero.position+Vector2(90,0)
				covers[0].hp=1
				front.position=hero.position+Vector2(145,0)
				rear.position=hero.position-Vector2(145,0)
			"shield":
				guard.position = hero.position+Vector2(149,0)
				guard.face = -1
				guard.pace = 10
				guard.set_physics_process(true)
				front.position = hero.position+Vector2(189,0)
			"combo":
				_tap(KEY_J)
				for i in 25:
					await physics_frame
					if hero.cut_connected: break
				_expect(hero.cut_connected,"普攻实击确认")
		if sample=="sweep":
			_tap(KEY_W)
			_tap(KEY_D)
			_tap(KEY_A)
			_tap(KEY_Z)
		else: _tap(KEY_7)
		for i in 5: await physics_frame
		_expect(hero.action==&"draw_slash" and hero.cooldown_left(&"draw_slash")>0,"拔刀起手 "+sample)
		# 空挥场景：动作帧改为 F41–F47 后挥砍更短，需在挥砍段内确认 F 不能提前接抓。
		if sample=="empty":
			_tap(KEY_F)
			for i in 3: await physics_frame
			_expect(hero.action==&"draw_slash" and not hero.cut_connected,"空挥不能提前接抓")
		if sample=="sweep": _expect(hero.using_command and hero.facing==-1,"镜像方向指令")
		if sample=="interrupt": hero.take_hit(hero.position.x+50,false)
		var blocked_hits: Array[bool] = []
		guard.shield_contact.connect(func(broken: bool): blocked_hits.append(broken))
		var seen := {}
		for i in 19:
			await physics_frame
			for child in hero.get_parent().get_children():
				if child is Sprite2D and child.texture==hero.DRAW_SLASH_SHEET:
					seen[child.get_instance_id()] = signf(child.scale.x)==hero.facing and ((child.position.y<hero.position.y)==(child.frame<20))
		_expect(seen.size()==(0 if sample=="interrupt" else 2) and not seen.values().has(false),"拔刀时前后弧按面向分层且只出现一次 "+sample)
		match sample:
			"sweep":
				_expect(front.hp<500 and rear.hp<500 and edge.hp==500 and high.hp==500,"一次横扫覆盖两侧，纵深边缘及高空目标躲过")
				for i in 35: await physics_frame
				_tap(KEY_7)
				await physics_frame
				_expect(hero.action==&"idle","方向指令和数字键共用冷却")
			"cover": _expect(covers[0].hp<=0 and front.hp==500 and rear.hp<500,"本刀劈碎木栅，栅后目标仍被遮挡")
			"shield": _expect(blocked_hits==[false] and guard.hp==500 and front.hp==500 and not hero.cut_connected,"盾兵读到收刀后保护同线队友")
			"empty": pass
			"interrupt": _expect(front.hp==500 and not hero.cut_connected,"收刀期间被打断不产生延时斩击")
			"combo":
				_key(KEY_F,true)
				for i in 20:
					await physics_frame
					if is_instance_valid(hero.absorb_target): break
				_expect(hero.absorb_target==front and front.pull_active,"J → 7 → F 命中后确实抓住目标")
				_key(KEY_F,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[DRAW SLASH] failures=",failures)
	quit(1 if failures else 0)
