extends "res://_selftest/journey_route.gd"

var hero
var scout
var victim

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup() -> void:
	for key in held.keys(): _key(key,false)
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	scout = party[1]
	victim = party[0]
	for mob in party:
		mob.position = mob.bounds.end-Vector2(24,10)
		mob.set_physics_process(false)
	hero.position = Vector2(190,371)
	hero.facing = 1
	victim.position = hero.position+Vector2(62,0)
	victim.pace = 6
	scout.position = hero.position+Vector2(172,-17)
	scout.pace = 0

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_scout_rescue_%d.cfg"%OS.get_process_id())
	for mode in ["hit","evade","parry","interrupt","early_wall","late_wall","no_launch"]:
		await _setup()
		var wall = get_nodes_in_group("dungeon_cover")[0]
		if mode == "early_wall": wall.position = hero.position+Vector2(115,0)
		scout.set_physics_process(true)
		victim.set_physics_process(true)
		_tap(KEY_J if mode=="no_launch" else KEY_Z)
		for i in 34:
			await physics_frame
			if scout.rescuing: break
		if mode in ["no_launch","early_wall"]:
			_expect(victim.hp<victim.max_hp and not scout.rescuing and scout.rescue_rest==0,"普攻或掩体不触发援护 "+mode)
			continue
		_expect(victim.airborne and scout.tell_text()=="援护突刺","实际 Z 挑空引发援护 "+mode)
		var stop: Vector2 = scout.rescue_end
		var before: Vector2 = scout.position
		var contacts: Array[Vector2] = []
		scout.counter_swing.connect(func(_heavy: bool): contacts.append(scout.position))
		match mode:
			"evade":
				_tap(KEY_SPACE)
				_key(KEY_W,true)
			"interrupt": scout.receive_weapon_hit(12,1,0,hero.position.x)
			"late_wall": wall.position = before.lerp(stop,0.5)
			"parry":
				while scout.telegraph>0.13: await physics_frame
				_key(KEY_H,true)
		await _frames(34 if mode!="parry" else 11)
		_expect(not scout.rescuing and scout.rescue_rest>0,"收招进入冷却 "+mode)
		match mode:
			"hit": _expect(route.hp==route.MAX_HP-route.DUNGEONS[0].damage and contacts.size()==1 and contacts[0].distance_to(stop)<1,"沿预警前进，只命中一次")
			"evade": _expect(route.hp==route.MAX_HP and scout.opening_left>0 and scout.position.distance_to(stop)<1,"出招后不追踪，闪过留下破绽")
			"parry": _expect(route.hp==route.MAX_HP and scout.opening_left>0 and hero.parry_left==0,"正面 H 精准招架")
			"interrupt": _expect(route.hp==route.MAX_HP and scout.position.distance_to(before)<1,"攻击援护者取消突刺")
			"late_wall": _expect(route.hp==route.MAX_HP and scout.position.x>wall.position.x and scout.opening_left>0,"新出现的障碍挡住突进")
	for key in held.keys(): _key(key,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SCOUT RESCUE] failures=",failures)
	quit(1 if failures else 0)
