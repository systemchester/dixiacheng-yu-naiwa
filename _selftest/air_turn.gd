extends "res://_selftest/earth_wave.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("air_turn_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	for mode in ["left","right","forward","down","whiff","buffer"]:
		await _room()
		var side := -1 if mode=="right" else 1
		var forward := KEY_D if side>0 else KEY_A
		var back := KEY_A if side>0 else KEY_D
		hero.position = hero.floor_bounds.get_center()
		hero.facing = side
		for cover in get_nodes_in_group("dungeon_cover"): cover.position = hero.floor_bounds.position+Vector2(8,8)
		var foe = current_scene._spawn(hero.position+Vector2(side*44,0),8,false)
		foe.hp = 500
		foe.max_hp = 500
		foe.pace = 8
		var cuts: Array[StringName] = []
		foe.struck.connect(func(_amount): cuts.append(hero.action))
		if mode!="whiff":
			_tap(KEY_Z)
			await _frames(8)
		_tap(KEY_SPACE)
		for i in 30:
			await physics_frame
			if hero.action==&"jump": break
		_key(KEY_SHIFT,true)
		_key(forward,true)
		await _frames(4)
		_tap(KEY_J)
		if mode=="whiff": foe.position.y += 100
		if mode=="buffer":
			await _frames(2)
		else:
			for i in 36:
				await physics_frame
				if (hero.position.x-foe.position.x)*side>28: break
			_expect((hero.position.x-foe.position.x)*side>28 and hero.action==&"air_cut","越过敌人后仍在第一刀的朝向 "+mode)
		_key(forward,false)
		_key(KEY_SHIFT,false)
		if mode!="forward": _key(back,true)
		if mode=="down": _key(KEY_S,true)
		_tap(KEY_J)
		_key(back,false)
		_key(KEY_S,false)
		if mode=="buffer":
			_key(forward,true)
			_tap(KEY_J)
			_key(forward,false)
			_expect(hero.facing==side and not hero.air_contact,"预输入和重复按键不改变第一刀判定")
		await _frames(12)
		if mode=="whiff":
			_expect(cuts.is_empty(),"首刀落空后续轮仍挥空，不误伤")
			continue
		if mode=="forward":
			_expect(hero.facing==side and cuts.count(&"air_cut")==1,"越过敌人后不转身，续轮挥空")
			continue
		if mode=="down":
			await _frames(2)
			_expect(hero.action==&"silver_fall" and hero.cooldown_left(&"silver_fall")>2,"按住下+普攻直接转银光落刃 "+mode)
			await _frames(90)
			_expect(hero.action==&"idle" and hero.elevation==0,"落刃落地收招 "+mode)
			continue
		if mode=="buffer":
			_expect(cuts.count(&"air_cut")>=1,"预输入和重复按键不改变第一刀判定")
			await _frames(40)
			continue
		var air_rounds := cuts.count(&"air_cut")
		for i in 40:
			if cuts.count(&"air_cut")>=2: break
			await physics_frame
		air_rounds = cuts.count(&"air_cut")
		_expect(air_rounds>=2,"第一刀命中浮空目标后按普攻续轮 "+mode)
		_expect(hero.facing==-side and cuts==[&"rise",&"air_cut",&"air_cut"],"转身续轮打回同一只浮空步兵 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[AIR TURN] failures=",failures)
	quit(1 if failures else 0)
