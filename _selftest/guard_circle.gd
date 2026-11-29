extends "res://_selftest/journey_route.gd"

var hero
var foe

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup(mode: String) -> void:
	for key in held.keys(): _key(key,false)
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	foe = party[0]
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(19,18)
	var side := -1 if mode=="mirror" else 1
	hero.position = hero.floor_bounds.position+Vector2(216,74)
	if mode=="wall": hero.position.x = hero.floor_bounds.position.x+8
	hero.facing = side
	foe.position = hero.position+Vector2(side*62,0)
	if mode in ["cover","detour"]:
		var covers := get_nodes_in_group("dungeon_cover")
		covers[0].position = hero.position+Vector2(0,-49)
		if mode=="cover": covers[1].position = hero.position+Vector2(0,49)
	foe.pace = 0
	foe.set_physics_process(true)
	await _frames(2)
	_expect(foe.telegraph>0.38,"普通近战起手："+mode)
	if mode=="parry":
		while foe.telegraph>0.14: await physics_frame
	_key(KEY_H,true)
	await _frames(32 if mode!="parry" else 12)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.room = route.DUNGEONS[0].boss_room
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_circle_%d.cfg"%OS.get_process_id())
	for mode in ["hold","mirror","turn","move","interrupt","wall","cover","detour","parry"]:
		await _setup(mode)
		_expect(route.hp==route.MAX_HP,"第一刀可正常格挡："+mode)
		if mode in ["wall","cover","parry"]:
			_expect(foe.pincer_path.is_empty() and (mode!="parry" or foe.opening_left>0),"封住背面或精准招架时不绕后："+mode)
			continue
		_expect(foe.tell_text()=="绕后","格挡实际命中后出现绕后提示："+mode)
		if mode=="detour":
			_expect(not foe.pincer_path.is_empty() and foe.pincer_path[0].y>hero.position.y,"上侧被挡改走下侧")
		if mode=="interrupt":
			_key(KEY_H,false)
			_tap(KEY_J)
			await _frames(15)
			_expect(foe.hp<foe.max_hp and foe.pincer_path.is_empty(),"J 抢攻可中断绕后")
			continue
		if mode=="move":
			_key(KEY_H,false)
			_key(KEY_S,true)
			await _frames(38)
			_key(KEY_S,false)
			_expect(hero.position.distance_to(foe.pincer_anchor)>42 and foe.pincer_path.is_empty(),"离开原位可甩掉绕后")
			continue
		var initial_side: int = hero.facing
		var depth := 0.0
		for i in 225:
			await physics_frame
			if absf(foe.position.x-hero.position.x)<16: depth=maxf(depth,absf(foe.position.y-hero.position.y))
			if foe.telegraph>0: break
		_expect(depth>36 and (foe.position.x-hero.position.x)*initial_side < -30 and foe.telegraph>0.4,"离开剑线后从身后正常预警："+mode)
		if mode=="turn":
			_key(KEY_A,true)
			await _frames(2)
			_key(KEY_A,false)
		await _frames(33)
		_expect(route.hp==(route.MAX_HP if mode=="turn" else route.MAX_HP-route.DUNGEONS[0].damage),"背后命中，转身持盾可以挡住："+mode)
	_key(KEY_H,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[GUARD CIRCLE] failures=",failures)
	quit(1 if failures else 0)
