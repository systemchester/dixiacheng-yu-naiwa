extends "res://_selftest/earth_wave.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("melee_spacing_%d.cfg" % OS.get_process_id())
	for mode: String in ["open","mirror","edge","obstacle","move","interrupt","blind","opposite","pause"]:
		await _room()
		var bounds: Rect2 = hero.floor_bounds
		hero.position = bounds.get_center()
		var side := -1 if mode=="mirror" else 1
		hero.facing = side
		if mode=="edge": hero.position.y = bounds.position.y+8
		var covers := get_nodes_in_group("dungeon_cover")
		for cover in covers: cover.position = bounds.position+Vector2(12,12)
		var front = current_scene._spawn(hero.position+Vector2(side*58,0),8,false)
		var first = current_scene._spawn(hero.position+Vector2(side*105,0),12,false)
		var second = current_scene._spawn(first.position,16,false)
		var start: Vector2 = first.position
		front.pace = 0
		first.pace = 0.32
		second.pace = 0.32
		if mode=="opposite":
			second.position = hero.position-Vector2(side*57,0)
			second.pace = 0
		if mode=="obstacle": covers[0].position = hero.position+Vector2(side*70,43)
		if mode=="blind": covers[0].position = hero.position+Vector2(side*85,0)
		await _frames(5)
		_expect(front.telegraph>0 and front.ordinary_swing(),"同侧先头步兵自主起手 "+mode)
		if mode=="blind":
			_expect(not first.support_spot.is_finite() and not second.support_spot.is_finite(),"石柱隔开视野时不会隔墙配合")
			continue
		if mode=="opposite":
			_expect(second.waiting_to_follow and second.telegraph==0 and not second.support_spot.is_finite() and first.support_spot.is_finite(),"背面步兵守住夹击位置，同侧步兵让开前排刀路")
			continue
		if not _expect(first.support_spot.is_finite() and second.support_spot.is_finite(),"两只援兵为前排挥刀让位 "+mode): continue
		var a: Vector2 = first.support_spot
		var b: Vector2 = second.support_spot
		if mode=="pause":
			var feet: Vector2 = first.position
			_tap(KEY_M)
			await _frames(20)
			_expect(paused and first.position==feet and first.support_spot==a and second.support_spot==b,"打开地图冻结走位和接应位置")
			_tap(KEY_ESCAPE)
		_expect(a.distance_to(b)>34 and bounds.has_point(a) and bounds.has_point(b),"选择不同且在界内的接应位置 "+mode)
		if mode=="edge": _expect(a.y>hero.position.y and b.y>hero.position.y and absf(a.x-b.x)>=39,"靠边时沿可走的一侧前后错开")
		if mode=="obstacle": _expect(a.distance_to(covers[0].position)>30 and b.distance_to(covers[0].position)>30,"接应点不会落在木栅内部")
		if mode=="interrupt":
			_tap(KEY_J)
			for i in 25:
				await physics_frame
				if front.hurt_left>0: break
			await _frames(2)
			_expect(front.hurt_left>0 and not first.support_spot.is_finite() and not second.support_spot.is_finite(),"斩断起手后队友释放原先的站位")
			continue
		if mode=="move":
			_key(KEY_SHIFT,true)
			_key(KEY_S,true)
			await _frames(22)
			_key(KEY_S,false)
			_key(KEY_SHIFT,false)
			_expect(absf(hero.position.y-start.y)>35 and not first.support_spot.is_finite() and not second.support_spot.is_finite(),"玩家换出刀线，两人立即重新追击")
			continue
		await _frames(12)
		_expect(first.support_spot==a and second.support_spot==b,"前排挥刀期间各自沿同一条路线移动 "+mode)
		_expect(first.position.distance_to(second.position)>12 and first.position.distance_to(start)>3,"同点起步也能分开移动 "+mode)
		var next_swing := false
		for i in 110:
			await physics_frame
			if first.telegraph>0 or second.telegraph>0:
				next_swing = true
				break
		_expect(next_swing,"前排收刀后援兵进入攻击距离接手 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[MELEE SPACING] failures=",failures)
	quit(1 if failures else 0)
