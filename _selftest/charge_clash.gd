extends "res://_selftest/journey_route.gd"

func _forest() -> Array[Node]:
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = Vector2(870,423)
	return party

func _obstacles() -> void:
	var party := await _forest()
	var hero = current_scene.player
	var runner = party[3]
	var pillar = get_nodes_in_group("dungeon_cover")[1]
	var contacts: Array[bool] = []
	runner.rush_obstacle.connect(func(_cover, breached: bool): contacts.append(breached))
	runner.position = pillar.position-Vector2(151,0)
	hero.position = pillar.position-Vector2(70,0)
	hero.facing = 1
	runner.pace = 0
	runner.set_physics_process(true)
	var hp_before: int = route.hp
	for i in 8:
		await physics_frame
		if runner.telegraph > 0: break
	_key(KEY_W,true)
	for i in 9: await physics_frame
	_key(KEY_W,false)
	for i in 70:
		await physics_frame
		if not contacts.is_empty(): break
	_expect(contacts == [false] and runner.opening_left > 1 and route.hp == hp_before,"看见冲锋预警后换线，把冲锋兵引到石柱上撞晕")
	_expect(absf(pillar.position.x-runner.position.x-34) < 0.1,"冲锋兵停在石柱正面接触点")
	var openings: Array[bool] = []
	runner.opening_exploited.connect(func(): openings.append(true))
	_tap(KEY_J)
	for i in 27: await physics_frame
	_expect(openings == [true] and runner.hp < runner.max_hp,"侧移后按 J 命中撞柱破绽一次")

	party = await _forest()
	hero = current_scene.player
	runner = party[3]
	var fence = get_nodes_in_group("dungeon_cover")[0]
	var center: Vector2 = fence.position
	hero.position = center+Vector2(71,0)
	hero.facing = -1
	runner.position = center-Vector2(84,0)
	runner.pace = 0
	runner.set_physics_process(true)
	for i in 4: await physics_frame
	_expect(runner.telegraph == 0,"完整木栅挡路时冲锋兵会找路")
	runner.set_physics_process(false)
	for cut in 2:
		_tap(KEY_J)
		for i in 36: await physics_frame
	_expect(fence.hp > 0 and fence.hp <= runner.RUSH_IMPACT,"两次 J 砍裂木栅但尚未拆除")
	runner.set_physics_process(true)
	for i in 7:
		await physics_frame
		if runner.telegraph > 0: break
	_expect(runner.telegraph > 0,"冲锋兵会朝残破木栅后的玩家锁线")
	hp_before = route.hp
	for i in 80: await physics_frame
	_expect(current_scene.broken_cover.has(Vector2i(0,0)) and runner.position.x > center.x and route.hp < hp_before,"冲破残栅后继续前进并命中后方玩家")

	for slices in [1,24]:
		party = await _forest()
		runner = party[3]
		hero = current_scene.player
		pillar = get_nodes_in_group("dungeon_cover")[1]
		runner.position = pillar.position-Vector2(145,0)
		runner.aim = Vector2.RIGHT
		runner.rush_left = runner.RUSH_TIME
		hero.position = pillar.position-Vector2(74,0)
		hp_before = route.hp
		for i in slices:
			if runner.rush_left > 0: runner._rush(0.38/slices)
		_expect(route.hp < hp_before and runner.opening_left > 0 and absf(pillar.position.x-runner.position.x-34) < 0.1,"不同物理步长都先撞到柱前的玩家，再停在石柱")
		runner.aim = Vector2.LEFT
		runner.rush_left = runner.RUSH_TIME
		runner._rush(0.05)
		_expect(runner.rush_left > 0 and runner.position.x < pillar.position.x-45,"从柱边向外冲不会撞到身后的石柱")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_clash_%d.cfg" % OS.get_process_id())
	var party := await _forest()
	var player = current_scene.player
	var runner = party[3]
	var rogue = party[1]
	runner.position = Vector2(210,310)
	player.position = Vector2(369,310)
	rogue.position = Vector2(285,310)
	rogue.pace = 3
	runner.pace = 0
	runner.set_physics_process(true)
	rogue.set_physics_process(true)
	var gave_room := false
	for step in 65:
		await physics_frame
		if rogue.yielding_to == runner and runner.rush_left > 0 and rogue.position.y > 330: gave_room = true
	_expect(gave_room,"伏击手看见队友蓄势，从场地边沿向内让道")
	_expect(rogue.hp == rogue.max_hp and runner.rush_hit,"让出的冲锋路线能实际命中原地的玩家")
	_expect(not is_instance_valid(rogue.yielding_to),"冲锋结束后伏击手恢复自己的战术")

	party = await _forest()
	player = current_scene.player
	runner = party[3]
	var blocker = party[0]
	var rear = party[2]
	player.position = Vector2(392,385)
	runner.position = Vector2(238,385)
	blocker.position = Vector2(340,385)
	rear.position = Vector2(371,385)
	blocker.counter()  # An ally committed to its own attack cannot move aside.
	runner.pace = 0
	runner.set_physics_process(true)
	for step in 5:
		await physics_frame
		if runner.telegraph > 0: break
	_expect(runner.telegraph > 0,"近身敌人挡在面前时仍可诱导冲锋兵锁线")
	var before: int = route.hp
	_key(KEY_W,true)
	for step in 85:
		await physics_frame
		if runner.opening_left > 0: break
	_key(KEY_W,false)
	_expect(player.position.y < 360 and route.hp == before,"预警后按 W 换线可避开撞击")
	_expect(blocker.hp < blocker.max_hp and blocker.telegraph == 0 and rear.hp == rear.max_hp,"冲锋只撞第一名队友并打断其读条")
	_expect(runner.opening_left > 0 and runner.rush_left == 0 and not runner.rush_hit,"队友挡住去路，冲锋兵失衡")
	player.position = runner.position+Vector2(50,0)
	player.facing = -1
	var damage: Array[int] = []
	runner.struck.connect(func(amount: int): damage.append(amount))
	_tap(KEY_J)
	for step in 40:
		await physics_frame
		if not damage.is_empty(): break
	_expect(not damage.is_empty() and damage[0] == roundi(player._damage(12)*1.35) and runner.opening_left == 0,"J 正面打中失衡破绽，消耗一次 35% 增伤")

	party = await _forest()
	runner = party[3]
	blocker = party[0]
	player = current_scene.player
	player.position = Vector2(750,420)
	runner.position = Vector2(264,342)
	runner.aim = Vector2.RIGHT
	blocker.position = Vector2(395,342)
	runner.rush_left = runner.RUSH_TIME
	runner._rush(0.38)
	_expect(runner.rush_left == 0 and runner.opening_left == 0 and blocker.hp == blocker.max_hp,"栅栏先拦下冲锋，墙后的队友不受伤")
	runner.position = Vector2(220,390)
	blocker.position = Vector2(295,390)
	blocker.air_elevation = 54
	player.position = Vector2(354,390)
	runner.rush_left = runner.RUSH_TIME
	runner._rush(0.36)
	_expect(blocker.hp == blocker.max_hp and runner.rush_hit,"冲锋从浮空队友脚下穿过并命中后排玩家")
	await _obstacles()
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CLASH] failures=",failures)
	quit(1 if failures else 0)
