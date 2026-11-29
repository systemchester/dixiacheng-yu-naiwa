extends "res://_selftest/journey_route.gd"

var smith
var hero

func _setup(room: int) -> void:
	route.room = room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	var field = current_scene
	hero = field.player
	smith = null
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.has_signal("hammer_landed"): smith = mob
		else:
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(23,62)
	if not _expect(is_instance_valid(smith),"真实副本编组生成炉膛锤匠"): return
	smith.position = Vector2(room*field.ROOM_SPAN+164,374)
	hero.position = smith.position+Vector2(155,0)
	hero.facing = -1
	smith.pace = 0

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_anvil_%d.cfg" % OS.get_process_id())
	for scenario in ["stay","jump","sidestep","interrupt","guard","cart","wall"]:
		await _setup(1 if scenario == "interrupt" else 0)
		if not is_instance_valid(smith): continue
		var field = current_scene
		if scenario == "cart":
			smith.position = field.cart.position-Vector2(98,0)
			hero.position = field.cart.position+Vector2(64,0)
		if scenario == "interrupt": hero.position = smith.position+Vector2(74,0)
		if scenario == "sidestep": hero.position = smith.position+Vector2(116,0)
		var start: Vector2 = hero.position
		var cart_at: float = field.cart.position.x if is_instance_valid(field.cart) else 0.0
		var hits: Array[bool] = []
		smith.hammer_landed.connect(func(): hits.append(true))
		for step in 15:
			await physics_frame
			if smith.telegraph > 0: break
		_expect(smith.telegraph > 0,"站到攻击线上会触发举锤预警")
		match scenario:
			"guard": _key(KEY_H,true)
			"sidestep": _key(KEY_W,true)
			"interrupt": _tap(KEY_J)
			"wall":
				var fence = get_nodes_in_group("dungeon_cover")[0]
				fence.position = smith.position+Vector2(76,0)
		for step in 100:
			await physics_frame
			if not hits.is_empty(): break
			if scenario == "interrupt" and smith.hp < smith.max_hp: break
		if scenario != "interrupt":
			_expect(hits.size() == 1 and route.hp == route.MAX_HP,"落锤时震波才出发，玩家不会提前扣血")
		if scenario == "jump":
			for step in 14: await physics_frame
			_tap(KEY_SPACE)
		for step in 58: await physics_frame
		match scenario:
			"stay": _expect(route.hp == route.MAX_HP-route.DUNGEONS[1].damage,"原地接到震波只结算一次副本伤害")
			"jump": _expect(route.hp == route.MAX_HP and hero.position.distance_to(start) < 3,"原地按空格能越过低矮震波")
			"sidestep": _expect(route.hp == route.MAX_HP and start.y-hero.position.y > 25,"W 脱离预警带后波沿原方向前进")
			"guard": _expect(route.hp == route.MAX_HP,"正面持续按 H 可格挡")
			"interrupt": _expect(hits.is_empty() and smith.hp < smith.max_hp and route.hp == route.MAX_HP,"在举锤时用 J 打断，地面不会出波")
			"cart": _expect(field.cart.position.x > cart_at+18 and route.hp < route.MAX_HP,"锤匠主动隔车出招，矿车被震动并撞中后面的玩家")
			"wall": _expect(get_nodes_in_group("dungeon_cover")[0].hp == 12 and route.hp == route.MAX_HP,"途中木栅承伤并挡住震波")
		_key(KEY_H,false)
		_key(KEY_W,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ANVIL] failures=",failures)
	quit(1 if failures else 0)
