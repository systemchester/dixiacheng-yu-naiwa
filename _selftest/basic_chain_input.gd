extends "res://_selftest/earth_wave.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("basic_chain_input_%d.cfg"%OS.get_process_id())
	for mode in ["turn","mirror","dual","stance","pause","early","late","pair","sprint","menu","hold"]:
		await _room()
		hero.position = hero.floor_bounds.get_center()
		var side := -1 if mode=="mirror" else 1
		var back := KEY_A if side>0 else KEY_D
		hero.facing = side
		for cover in get_nodes_in_group("dungeon_cover"): cover.position = hero.floor_bounds.position+Vector2(12,12)
		var front = party[0]
		var rear = party[1]
		front.position = hero.position+Vector2(side*60,0)
		rear.position = hero.position-Vector2(side*55,0)
		var front_hits: Array[StringName] = []
		var rear_hits: Array[StringName] = []
		front.struck.connect(func(_amount): front_hits.append(hero.action))
		rear.struck.connect(func(_amount): rear_hits.append(hero.action))
		if mode in ["pair","sprint","menu","hold"]:
			if mode=="sprint":
				_key(KEY_SHIFT,true)
				_key(KEY_D,true)
			_key(KEY_J,true)
			if mode!="hold":
				_key(KEY_J,false)
				if mode=="pair": _key(back,true)
				_tap(KEY_J)
				_tap(KEY_J)
			if mode=="menu":
				_tap(KEY_M)
				await _frames(3)
				_expect(paused and hero.pending==&"" and hero.action==&"idle","开地图清空还未出手的按键")
				_tap(KEY_M)
			await _frames(2)
			_key(back,false)
			_key(KEY_SHIFT,false)
			_key(KEY_D,false)
			await _frames(120)
			_key(KEY_J,false)
			if mode=="pair": _expect(front_hits==[&"slash_1"] and rear_hits==[&"slash_2"],"同帧连点保留起手和转身追刀，最多预存下一刀")
			if mode=="sprint": _expect(&"quick_pair" in front_hits and &"dash_thrust" in front_hits,"同帧双击疾跑攻击按原路径接出连突刺")
			if mode=="hold": _expect(front_hits==[&"slash_1"],"一直按住 J 只挥一次刀")
			if mode=="menu": _expect(front_hits.is_empty() and rear_hits.is_empty(),"关地图后仍然待机")
			continue
		if mode in ["dual","stance"]:
			_tap(KEY_Q)
			await _frames(110)
		_tap(KEY_J)
		for i in 70:
			await physics_frame
			if not front_hits.is_empty() and Engine.time_scale<1: break
		_expect(front_hits.size()==1 and Engine.time_scale<1,"第一刀真实命中并进入顿帧 "+mode)
		if mode not in ["early","late"]: _key(back,true)
		_tap(KEY_J)
		_key(back,false)
		if mode=="stance": _tap(KEY_Q)
		if mode=="pause":
			_tap(KEY_M)
			await _frames(3)
			_expect(paused and not hero.chain_queued,"地图清除尚未挥出的普通追刀")
			_tap(KEY_M)
			await _frames(80)
			_expect(front_hits.size()==1 and rear_hits.is_empty() and hero.action==&"idle","关地图后不补发旧按键")
			continue
		if mode not in ["early","late"]:
			_tap(KEY_J)
			await _frames(85)
			var next := &"dual_2" if mode=="dual" else (&"slash_1" if mode=="stance" else &"slash_2")
			_expect(front_hits.size()==1 and rear_hits==[next] and hero.action==&"idle","顿帧中预输入的转身只执行一刀 "+mode)
			continue
		for i in 100:
			await physics_frame
			if front_hits.size()>=2: break
		_tap(KEY_J)
		for i in 100:
			await physics_frame
			if hero.action==&"slash_3": break
		if mode=="late":
			var frames: SpriteFrames = hero.sprite.sprite_frames
			var duration := frames.get_frame_count(&"slash_3")/frames.get_animation_speed(&"slash_3")
			for i in 110:
				if hero.elapsed>=duration-0.12: break
				await physics_frame
		_key(back,true)
		_tap(KEY_J)
		_key(back,false)
		await _frames(120)
		_expect(front_hits==[&"slash_1",&"slash_2",&"slash_3"],"单刀三段完整命中 "+mode)
		_expect(rear_hits==([&"slash_1"] if mode=="late" else []) and hero.action==&"idle","第三刀只在收招窗口接受新的一轮 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BASIC CHAIN INPUT] failures=",failures)
	quit(1 if failures else 0)
