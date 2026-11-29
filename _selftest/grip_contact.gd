extends "res://_selftest/boss_breakfall.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("grip_contact_%d.cfg"%OS.get_process_id())
	for mode in ["edge","mirror","hand","opening","shield","wall","far","high","aligned","ko"]:
		await _room(0)
		hero.position = hero.floor_bounds.get_center()
		var side := -1 if mode=="mirror" else 1
		hero.facing = side
		var covers := get_nodes_in_group("dungeon_cover")
		for cover in covers: cover.position = hero.floor_bounds.position+Vector2(8,8)
		var foot = current_scene._spawn(hero.position+Vector2(side*77,0),8,false)
		foot.set_physics_process(false)
		var radius := float(boss.get_meta("hit_radius"))
		var edge := 77.0-float(foot.get_meta("hit_radius",22))-5.0
		boss.position = hero.position+Vector2(side*(edge+radius),0)
		boss.face = -side
		boss.set_physics_process(false)
		var guard = get_first_node_in_group("shield_bearers")
		match mode:
			"shield":
				if not guard: guard = current_scene._spawn(hero.position,4,false)
				guard.set_physics_process(false)
				guard.position = boss.position-Vector2(side*9,0)
				guard.face = -side
				guard.guard_left = guard.HOLD
				foot.position.y += 70
			"wall": covers[0].position = hero.position+Vector2(side*(edge-6),0)
			"opening": boss.expose_opening()
			"ko": boss.hp = 1
			"far":
				foot.position.y += 70
				boss.position = hero.position+Vector2(side*(hero.WAVE_GRAB_REACH.x+radius+2),0)
			"high": boss.air_elevation = 80
			"aligned":
				boss.position.y += 80
				var offset_foot = current_scene._spawn(foot.position,8,false)
				offset_foot.set_physics_process(false)
				foot.position.y += 15
				foot = offset_foot
		var impacts: Array[int] = []
		var sparks: Array[Vector2] = []
		boss.struck.connect(func(amount): impacts.append(amount))
		hero.grip_repelled.connect(func(at): sparks.append(at))
		if mode=="hand":
			_key(KEY_F,true)
		else:
			_key(KEY_H,true)
			_tap(KEY_Z)
			_key(KEY_H,false)
		for i in 24:
			await physics_frame
			if hero.has_grab_protection() or hero.grip_resisted or not impacts.is_empty(): break
		match mode:
			"edge","mirror","hand":
				_expect(boss.position.distance_to(hero.position)>foot.position.distance_to(hero.position) and impacts.size()==1 and impacts[0]>0 and sparks.size()==1,"先碰到首领身体，起手只结算一次 "+mode)
				_expect(hero.grip_resisted and not hero.has_grab_protection() and not foot.pull_active,"霸体会拦下朝小怪伸出的抓取 "+mode)
				_tap(KEY_K)
				_expect(hero.action==&"dodge" and not hero.grip_resisted,"抵抗提示后 K 取消收势 "+mode)
			"opening": _expect(hero.wave_victim==boss and impacts.size()==1 and boss.opening_left==0,"同一站位下抓住露出破绽的首领")
			"shield": _expect(hero.wave_victim==guard and impacts.is_empty(),"从盾底挑起盾卫，不穿透盾面抓身后目标")
			"high","aligned": _expect(hero.wave_victim==foot and impacts.is_empty(),"按剑线纵深和浮空高度取舍 "+mode)
			"ko": _expect(boss.dead and not hero.grip_resisted and not hero.has_grab_protection(),"起手击杀没有抵抗或抓稳反馈")
			_:
				_tap(KEY_K)
				_expect(impacts.is_empty() and sparks.is_empty() and hero.action==&"wave_grab" and not hero.has_grab_protection(),"隔障碍或剑尖够不到时挥空 "+mode)
		_key(KEY_F,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[GRIP CONTACT] failures=",failures)
	quit(1 if failures else 0)
