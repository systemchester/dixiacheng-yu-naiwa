extends "res://_selftest/journey_route.gd"

var hero
var shade
var screen

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup(room: int) -> void:
	for k in held.keys(): _key(k,false)
	route.hp = route.MAX_HP
	route.room = room
	change_scene_to_file(route.DUNGEONS[3].scene)
	await scene_changed
	hero = current_scene.player
	var origin: Vector2 = hero.floor_bounds.position-Vector2(44,308)
	shade = null
	screen = null
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.has_signal("crosscut_hit"):
			shade = mob
		else:
			mob.set_physics_process(false)
			mob.position = origin+Vector2(790,333)
	for cover in get_nodes_in_group("dungeon_cover"):
		if cover.has_method("_scatter"): screen = cover
	hero.position = origin+Vector2(429,391)
	hero.facing = -1
	shade.position = hero.position-Vector2(80,0)
	shade.face = 1
	shade.pace = 0.12

func _until_stage(stage: int, limit := 65) -> bool:
	for i in limit:
		if shade.feint == stage: return true
		await physics_frame
	return shade.feint == stage

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_shade_%d.cfg" % OS.get_process_id())
	for response in ["hold","turn","sidestep","interrupt","screen","occupied"]:
		await _setup(4 if response == "turn" else 0)
		_expect(screen != null and shade.title == "残月刃客","真实房间生成刃客和晶屏")
		var initial_hp: int = route.hp
		_key(KEY_H,true)
		if not _expect(await _until_stage(shade.Feint.MARK),"正面格挡诱发换位预警"): break
		var start: Vector2 = shade.position
		var mark: Vector2 = shade.landing
		if response == "interrupt":
			_key(KEY_H,false)
			_tap(KEY_J)
		elif response == "screen":
			screen.position = start.lerp(mark,0.40)
		elif response == "occupied":
			for ally in get_nodes_in_group("fighter_targets"):
				if ally != shade:
					ally.position = mark
					break
		if response in ["interrupt","screen","occupied"]:
			await _frames(38)
			_expect(shade.feint == shade.Feint.NONE and shade.position.distance_to(start)<9 and not shade.ghost.visible and route.hp == initial_hp,"被打断或去路被占时不穿越："+response)
			if response == "interrupt": _expect(shade.hp < shade.max_hp,"J 抢招命中")
			continue
		if not _expect(await _until_stage(shade.Feint.CUT),"穿到锁定位置再亮出回斩预警"): break
		_expect(shade.position.is_equal_approx(mark) and shade.ghost.visible and absf(shade.ghost.global_position.x-start.x)<12 and route.hp==initial_hp,"残影留在原地，换位本身无伤害")
		var blocks: Array[int] = []
		hero.defended.connect(func(): blocks.append(1))
		if response == "turn":
			_key(KEY_D,true)
			await _frames(3)
			_key(KEY_D,false)
		elif response == "sidestep":
			_key(KEY_H,false)
			_key(KEY_W,true)
		await _until_stage(shade.Feint.NONE)
		_expect(shade.opening_left>0 and not shade.ghost.visible,"回斩收招暴露破绽")
		match response:
			"hold": _expect(route.hp==initial_hp-route.DUNGEONS[3].damage,"背朝刃客维持旧方向格挡会中一刀")
			"turn":
				_expect(route.hp==initial_hp and blocks.size()==1,"按住 H 转身可正面格挡")
				_key(KEY_H,false)
				_tap(KEY_J)
				await _frames(24)
				_expect(shade.opening_left==0 and shade.hp < shade.max_hp,"转身格挡后能用 J 抓收招破绽")
			"sidestep": _expect(route.hp==initial_hp and blocks.is_empty() and hero.position.y < mark.y-shade.DEPTH,"纵向移出刀路可无伤躲避")
	for turn in [false,true]:
		await _setup(0)
		shade.pace = 0.30
		var hp_before: int = route.hp
		_key(KEY_4,true)
		await _frames(8)
		_expect(shade.feint==shade.Feint.NONE,"刃客等到看清蓄力架势才出虚步")
		if not _expect(await _until_stage(shade.Feint.MARK),"正面持续蓄鬼斩诱发虚步换位"): break
		if turn:
			if not _expect(await _until_stage(shade.Feint.CUT),"刃客越过玩家再起回斩"): break
			_key(KEY_D,true)
			await _frames(2)
			_key(KEY_D,false)
		_key(KEY_4,false)
		await _frames(24)
		_expect(shade.feint==shade.Feint.NONE and shade.hp<shade.max_hp and route.hp==hp_before,"换位前松键可抢招，换位后转身可反斩")
		if turn: _expect(hero.facing==1 and shade.airborne,"蓄满后转身锁定新朝向，鬼斩挑空身后的刃客")
	await _setup(0)
	shade.set_physics_process(false)
	hero.position = screen.position-Vector2(64,0)
	hero.facing = 1
	shade.position = screen.position+Vector2(40,0)
	_expect(not shade._can_cross(hero.position-Vector2(50,0)),"晶屏挡住绕背路线")
	var before: int = shade.hp
	var other = get_nodes_in_group("fighter_targets").filter(func(mob): return mob!=shade)[0]
	var safe_hp: int = other.hp
	for attack in 3:
		_tap(KEY_J)
		await _frames(28)
		if current_scene.broken_cover.has(Vector2i(0,0)): break
	_expect(current_scene.broken_cover.has(Vector2i(0,0)) and shade.hp == before-9 and other.hp==safe_hp,"普攻击碎晶屏，碎晶只打到近处敌人一次")
	_expect(shade._can_cross(hero.position-Vector2(50,0)),"晶屏击碎后绕背通路打开")
	current_scene._room()
	_expect(not get_nodes_in_group("dungeon_cover").any(func(c): return c.has_method("_scatter")),"同次探索回房，碎屏持续消失")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SHADE] failures=",failures)
	quit(1 if failures else 0)
