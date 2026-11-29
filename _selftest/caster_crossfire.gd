extends "res://_selftest/journey_route.gd"

var mage
var ally
var hero
var intercepted := 0

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _encounter() -> void:
	_key(KEY_W,false)
	route.hp = route.MAX_HP
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var party := get_nodes_in_group("fighter_targets")
	hero = current_scene.player
	mage = party[2]
	ally = party[4]
	for other in party:
		other.set_physics_process(false)
		other.position = Vector2(870,320)
	hero.position = Vector2(604,375)
	mage.position = Vector2(818,375)
	mage.face = -1
	mage.pace = 0
	mage.set_physics_process(true)
	intercepted = 0

func _launch():
	for i in 180:
		for child in current_scene.get_node("Actors").get_children():
			if child.has_signal("ally_hit"):
				child.ally_hit.connect(func(_mob,_facing): intercepted += 1)
				return child
		await physics_frame
	return null

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_crossfire_%d.cfg"%OS.get_process_id())
	for mode in ["lane","bait","stay","above","wall","cross","shooter_gone"]:
		await _encounter()
		ally.position = Vector2(733,375) if mode in ["lane","above"] else Vector2(568,375)
		if mode=="above": ally.air_elevation = 80
		if mode=="lane":
			await _frames(8)
			_expect(mage.tell_text()=="寻找射角" and mage.telegraph==0 and absf(mage.position.y-375)>5,"队友挡在中间时，咒师先横移寻找射角")
		var bolt = await _launch()
		if not _expect(is_instance_valid(bolt),"咒师取得射角并射出飞弹："+mode): continue
		var start_hp: int = ally.hp
		if mode=="bait" or mode=="shooter_gone":
			_key(KEY_W,true)
			if mode=="shooter_gone":
				mage._damage(mage.hp)
		elif mode=="wall" or mode=="cross":
			ally.position = Vector2(680,375)
			ally.telegraph = 1
			if mode=="wall":
				get_nodes_in_group("dungeon_cover")[0].position = Vector2(742,375)
		for i in 140:
			await physics_frame
			if not is_instance_valid(bolt): break
		match mode:
			"bait","shooter_gone","cross":
				_expect(intercepted==1 and ally.hp == start_hp-route.DUNGEONS[0].damage and route.hp==route.MAX_HP,"误伤最近的同伴一次，玩家无伤："+mode)
				_expect(ally.bleed_left==0 and ally.telegraph<=0,"误伤打断动作且不会附加玩家出血")
			"wall":
				_expect(ally.hp==start_hp and intercepted==0 and route.hp==route.MAX_HP and get_nodes_in_group("dungeon_cover")[0].hp==23,"更近的木栅先吃弹，双方都安全")
			_:
				_expect(ally.hp==start_hp and intercepted==0 and route.hp==route.MAX_HP-route.DUNGEONS[0].damage,"开阔射线正常命中玩家："+mode)
	_key(KEY_W,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CROSSFIRE] failures=",failures)
	quit(1 if failures else 0)
