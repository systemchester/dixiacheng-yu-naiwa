extends "res://_selftest/earth_wave.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("melee_followup_%d.cfg"%OS.get_process_id())
	for mode in ["turn","mirror","back","parry","leave"]:
		route.hp = route.MAX_HP
		await _room()
		current_scene.grace = 0
		hero.position = hero.floor_bounds.get_center()
		for cover in get_nodes_in_group("dungeon_cover"):
			cover.position = hero.floor_bounds.position+Vector2(8,8)
		var side := -1 if mode=="mirror" else 1
		hero.facing = side
		var first = current_scene._spawn(hero.position+Vector2(side*55,0),8,false)
		var second = current_scene._spawn(hero.position-Vector2(side*55,0),8,false)
		first.pace = 0
		second.pace = 0
		second.hp = 500
		second.max_hp = 500
		var contacts: Array[int] = []
		var guards: Array[int] = []
		first.counter_swing.connect(func(_heavy): contacts.append(Engine.get_physics_frames()))
		second.counter_swing.connect(func(_heavy): contacts.append(Engine.get_physics_frames()))
		hero.defended.connect(func(): guards.append(hero.facing))
		if mode!="parry": _key(KEY_H,true)
		await _frames(3)
		_expect(first.telegraph>0 and second.telegraph==0 and second.tell_text()=="伺机夹击","前后步兵错开起手 "+mode)
		if mode=="leave":
			_key(KEY_H,false)
			_key(KEY_W,true)
			await _frames(22)
			_key(KEY_W,false)
			_expect(second.tell_text()!="伺机夹击" and second.telegraph==0,"玩家离开攻击线后步兵重新追击")
			continue
		for i in 40:
			if not contacts.is_empty(): break
			if mode=="parry" and first.telegraph<=0.12: _key(KEY_H,true)
			await physics_frame
		if mode=="parry":
			_expect(first.opening_left>0 and second.wary_left>0 and second.telegraph==0,"精准格挡使另一侧尚未出刀的步兵退让")
		else:
			var turn_key := KEY_A if side>0 else KEY_D
			if mode!="back": _key(turn_key,true)
			for i in 40:
				if contacts.size()>=2: break
				await physics_frame
			_key(turn_key,false)
			_expect(contacts.size()==2 and contacts[1]-contacts[0]>=27,"第二刀保留完整前摇 "+mode)
			if mode=="back":
				_expect(guards==[side] and route.hp<route.MAX_HP,"只防正面会被背后命中")
				_tap(KEY_J)
				for i in 32:
					await physics_frame
					if hero.cut_connected: break
				_expect(hero.action==&"reverse_cut" and hero.cut_connected,"回身斩命中背击者")
				_tap(KEY_Z)
				for i in 32:
					await physics_frame
					if hero.wave_victim==second: break
				_expect(hero.action==&"wave_grab" and hero.wave_victim==second,"按住 H 接 Z 抓住刚才从背后挥刀的步兵")
				_tap(KEY_D)
				await _frames(36)
				_expect(hero.wave_victim==null and second.knockback_speed>0,"转向将背击者抛往另一侧")
			else:
				_expect(guards==[side,-side] and route.hp==route.MAX_HP,"按住格挡转身可连续防下两刀 "+mode)
		_key(KEY_H,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[MELEE FOLLOWUP] failures=",failures)
	quit(1 if failures else 0)
