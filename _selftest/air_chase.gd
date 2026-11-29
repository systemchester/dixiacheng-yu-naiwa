extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_air_chase_%d.cfg" % OS.get_process_id())
	route.dungeon = 0
	route.room = 1
	route.difficulty = 3
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var hero = current_scene.player
	var stake = get_nodes_in_group("dungeon_cover")[0]
	var impacts: Array[int] = []
	var scout
	var target
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(10,10)
		if mob.flanker: scout = mob
		elif target == null: target = mob
	var start: Vector2 = stake.position-Vector2(162,0)
	hero.position = start
	hero.facing = 1
	var hits: Array[int] = []
	target.struck.connect(func(amount: int): hits.append(amount))
	target.slammed.connect(func(_dir: int, amount: int): impacts.append(amount))
	target.hp = 500  # 保证目标能承受整套追击。
	target.max_hp = 500
	_tap(KEY_Z)
	await _frames(8)
	_tap(KEY_SPACE)
	await _frames(10)
	_expect(hero.action == &"rise" and hero.elevation == 0,"上挑落空，空格不能提前取消收招")
	await _frames(100)
	target.position = start+Vector2(79,0)
	target.face = -1
	target.pace = 6
	target.set_physics_process(true)
	_tap(KEY_Z)
	await _frames(8)
	_tap(KEY_SPACE)
	for i in 30:
		if hero.action == &"jump": break
		await physics_frame
	_expect(hero.action == &"jump" and target.airborne and hits.size() == 1,"实按 Z 命中后，缓冲的空格立即追跳")
	await _frames(5)
	_tap(KEY_J)
	await _frames(4)
	_tap(KEY_J)
	for i in 60:
		if hits.size() >= 3: break
		await physics_frame
	_expect(hits.size() >= 3 and hero.elevation > 0,"空斩一轮走完再按 J 续轮，续轮命中浮空目标")
	_tap(KEY_J)
	await _frames(95)
	_expect(hits.size() == 3 and hero.action == &"idle" and hero.elevation == 0,"上挑接两刀空斩，第三次普攻不出刀并正常落地")
	target.set_physics_process(false)
	target.position = hero.floor_bounds.end-Vector2(10,10)
	start = hero.floor_bounds.position+Vector2(162,40)
	hero.position = start
	scout.position = start+Vector2(120,0)  # 站在刀程(90)外：续轮机制下侧闪后仍留在刀弧内会被后续轮蹭到
	scout.pace = 4
	scout.set_physics_process(true)
	var start_y: float = scout.position.y
	_tap(KEY_SPACE)
	for i in 25:
		if scout.dodge_left > 0: break
		await physics_frame
	_expect(scout.dodge_left > 0 and scout.tell_text() == "侧闪","游击怪观察正面起跳后侧闪")
	scout.pace = 0  # 读到侧闪后冻结走位：续轮期间不站回刀弧
	await _frames(14)
	var dodge_distance: float = absf(scout.position.y-start_y)
	scout.pace = 0  # 量完侧闪位移后冻结走位：续轮期间不站回刀弧
	_tap(KEY_J)
	await _frames(4)
	_tap(KEY_J)
	await _frames(12)
	_expect(dodge_distance>27 and scout.hp == scout.max_hp,"侧闪离开刀路，空中续轮挥空也不掉血")
	await _frames(35)
	scout.set_physics_process(false)
	scout.position = hero.floor_bounds.end-Vector2(10,10)
	for armored: bool in [false,true]:
		start = hero.floor_bounds.position+Vector2(240,50)
		var side := -1 if armored else 1
		hero.position = start
		hero.facing = side
		var footman = current_scene._spawn(start+Vector2(side*44,0),8,false)
		footman.pace = 8
		footman.face = -side
		if armored: footman.armor_left = 5
		var chain: Array[StringName] = []
		footman.struck.connect(func(_damage: int): chain.append(hero.action))
		for cut: StringName in [&"slash_1",&"slash_2",&"slash_3"]:
			_tap(KEY_J)
			for frame in 90:
				if cut in chain: break
				await physics_frame
		_expect(chain==[&"slash_1",&"slash_2",&"slash_3"],"三次按键打中真实副本步兵")
		if not armored: _key(KEY_D,true)
		_tap(KEY_SPACE)
		await _frames(3)
		if armored:
			_expect(hero.action==&"slash_3" and not footman.airborne,"砍中霸体时三刀不能提前跳取消")
		else:
			_expect(hero.action==&"jump" and footman.airborne,"三刀击退后能立刻追跳")
			_tap(KEY_J)
			await _frames(13)
			_expect(&"air_cut" in chain,"前移追斩打到仍在击退中的步兵")
			_key(KEY_D,false)
		await _frames(85)
		footman.set_physics_process(false)
		footman.position = hero.floor_bounds.end-Vector2(10,10)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[AIR CHASE] failures=",failures)
	quit(1 if failures else 0)
