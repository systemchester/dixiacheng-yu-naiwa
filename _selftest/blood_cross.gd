extends "res://_selftest/earth_wave.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("blood_cross_%d.cfg" % OS.get_process_id())
	for mode: String in ["single","repeat","late","mirror","shield","cover","scout","room"]:
		await _room()
		var side := -1 if mode=="mirror" else 1
		hero.position = hero.floor_bounds.get_center()
		hero.facing = side
		for mob in party: mob.max_hp = mob.hp
		for prop in get_nodes_in_group("dungeon_cover"):
			prop.position = hero.floor_bounds.position+Vector2(10,10)
		var near = party[0]
		var far = party[2]
		var scout = party[1]
		var shield = party[4]
		near.position = hero.position+Vector2(side*85,0)
		far.position = hero.position+Vector2(side*256,0)
		far.face = -side
		far.air_elevation = 58
		party[3].position = hero.position+Vector2(side*202,0)
		party[3].air_elevation = 130
		var near_hits: Array[int] = []
		var far_hits: Array[int] = []
		near.struck.connect(func(damage: int): near_hits.append(damage))
		far.struck.connect(func(damage: int): far_hits.append(damage))
		var cover = get_nodes_in_group("dungeon_cover")[0]
		var seal = current_scene.AbyssSeal.new()
		seal.position = hero.position+Vector2(side*246,0)
		current_scene.get_node("Actors").add_child(seal)
		if mode=="cover":
			cover.position = hero.position+Vector2(side*195,0)
			cover.hp = 1
		if mode=="shield":
			shield.position = hero.position+Vector2(side*182,0)
			shield.face = -side
			shield.guard_left = shield.HOLD
		if mode=="repeat":
			_tap(KEY_J)
			for i in 24:
				await physics_frame
				if hero.cut_connected: break
		_tap(KEY_L)
		for i in 60:
			await physics_frame
			if hero.action==&"cross" and hero.last_frame >= (10 if mode=="late" else 3): break
		if not _expect(hero.action==&"cross","十字斩起手 "+mode): continue
		if mode!="single":
			_tap(KEY_L)
			_tap(KEY_L)
		var close_finish: bool = mode in ["single","late"]
		_expect(hero.chain_queued!=close_finish,"末段开始前再次按 L 才能改变终结 "+mode)
		if close_finish:
			await _frames(105)
			_expect(near_hits.size()==3 and far_hits.is_empty(),"正常三段近斩，晚按也不会补发 "+mode)
			continue
		var wave: Node2D
		for i in 80:
			await physics_frame
			wave = get_first_node_in_group("dodgeable_waves")
			if wave: break
		if not _expect(is_instance_valid(wave) and wave.facing==side,"末刀放出血十字 "+mode): continue
		_expect(near_hits.size()==(3 if mode=="repeat" else 2) and far_hits.is_empty(),"飞刃生成时未提前结算第三刀 "+mode)
		if mode=="room":
			current_scene._room()
			await _frames(3)
			_expect(not is_instance_valid(wave),"换房清除血十字")
			continue
		if mode=="mirror":
			var at: Vector2 = wave.position
			_tap(KEY_M)
			await _frames(25)
			_expect(paused and wave.position==at and far_hits.is_empty(),"暂停期间飞刃和命中都停在当前帧")
			_tap(KEY_ESCAPE)
		if mode=="scout":
			scout.position = hero.position+Vector2(175,0)
			scout.set_physics_process(true)
		var missed := false
		for i in 95:
			await physics_frame
			if scout.dodge_left>0: missed = true
		_expect(not is_instance_valid(wave) and near_hits.size()==(4 if mode=="repeat" else 3),"近身只有一次终结伤害 "+mode)
		_expect(party[3].hp==500,"飞刃从高空目标下方通过 "+mode)
		_expect(seal.hp==(seal.MAX_HP if mode in ["shield","cover"] else seal.MAX_HP-hero._damage(22,&"cross")),"深渊封印按飞刃实际路线承受一次伤害 "+mode)
		match mode:
			"cover": _expect((not is_instance_valid(cover) or cover.hp==0) and far_hits.is_empty(),"击碎木栅后停止")
			"shield": _expect(far_hits.is_empty() and shield.hp==500,"正面举盾截停血十字，后排免伤")
			"scout": _expect(missed and scout.hp==500,"斥候看到剑气飞过来会换线")
			_: _expect(far_hits==[hero._damage(22,&"cross")],"贯穿后方低空目标一次，伤害继承十字斩 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BLOOD CROSS] failures=",failures)
	quit(1 if failures else 0)
