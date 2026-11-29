extends "res://_selftest/journey_route.gd"

var hunter
var hero
var charger
var origin: Vector2

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _arrive() -> void:
	for code in held.keys(): _key(code,false)
	route.hp = route.MAX_HP
	route.room = 5
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	origin = Vector2(route.room*current_scene.ROOM_SPAN,0)
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = origin+Vector2(820,315)
		if mob.has_signal("wire_set"): hunter = mob
		if mob.charger: charger = mob
	hero.position = origin+Vector2(238,389)
	hero.facing = 1
	hunter.position = origin+Vector2(444,389)
	hunter.pace = 0

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_hunter_wire_%d.cfg"%OS.get_process_id())
	for mode in ["cut","jump","trip","clash","interrupt","occupied","clear"]:
		await _arrive()
		hunter.set_physics_process(true)
		if mode == "occupied": charger.position = hunter.position.lerp(hero.position,0.54)
		await _frames(3)
		if mode == "occupied":
			_expect(not hunter.placing,"猎手避开站有同伴的落点")
			continue
		if not _expect(hunter.placing,"猎手读条布索 "+mode): continue
		var locked: Vector2 = hunter.target_site
		if mode == "interrupt":
			hero.position = hunter.position-Vector2(53,0)
			_tap(KEY_J)
			await _frames(44)
			_expect(not hunter.placing and get_nodes_in_group("hunting_wires").is_empty(),"挥刀打断布索")
			continue
		await _frames(34)
		if not _expect(is_instance_valid(hunter.wire) and hunter.wire.position==locked,"绊索落在预警位置"): continue
		hunter.set_physics_process(false)
		if mode == "clear":
			for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(999)
			_expect(current_scene.living==0 and get_nodes_in_group("hunting_wires").is_empty(),"清场当帧回收绊索")
			continue
		await _frames(35)
		hero.position = locked-Vector2(53,0)
		if mode == "cut":
			_tap(KEY_J)
			await _frames(26)
			_expect(not is_instance_valid(hunter.wire) and route.hp==route.MAX_HP,"地面普通攻击斩断绊索")
		elif mode == "clash":
			hero.position = locked-Vector2(86,0)
			charger.position = locked+Vector2(75,0)
			charger.pace = 0
			charger.set_physics_process(true)
			var old_hp: int = charger.hp
			for i in 85:
				await physics_frame
				if charger.hp < old_hp: break
			_expect(charger.hp==old_hp-12 and charger.opening_left>0 and charger.rush_left==0 and route.hp==route.MAX_HP,"追兵冲入绊索会跌倒并露出破绽")
		else:
			_key(KEY_D,true)
			if mode == "jump": _tap(KEY_SPACE)
			await _frames(41)
			_key(KEY_D,false)
			if mode == "jump":
				_expect(hero.position.x>locked.x+14 and route.hp==route.MAX_HP and is_instance_valid(hunter.wire),"C跃过后绊索仍能阻拦追兵")
			else:
				_expect(route.hp==route.MAX_HP-route.DUNGEONS[0].damage and not is_instance_valid(hunter.wire),"徒步触索只受一次副本伤害")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[HUNTER WIRE] failures=",failures)
	quit(1 if failures else 0)
