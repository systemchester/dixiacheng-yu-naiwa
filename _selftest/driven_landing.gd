extends "res://_selftest/journey_route.gd"

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_driven_%d.cfg" % OS.get_process_id())
	route.room = 1
	route.difficulty = 3
	for mode in ["near","mirror","normal","airborne","cover","shield","pause","interrupt"]:
		change_scene_to_file(route.DUNGEONS[0].scene)
		await scene_changed
		var field = current_scene
		var hero = field.player
		var party := get_nodes_in_group("fighter_targets")
		for mob in party:
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(19,17)
		var body = party.back()
		var neighbor = party[4] if mode=="shield" else party[1]
		var side := -1 if mode=="mirror" else 1
		hero.position = hero.floor_bounds.position+Vector2(218 if side==1 else 320,35)
		hero.facing = side
		body.position = hero.position+Vector2(side*76,0)
		body.face = -side
		body.pace = 8
		body.set_physics_process(true)
		var landings: Array[Vector2] = []
		body.driven_landing.connect(func(at: Vector2): landings.append(at))
		_tap(KEY_Z)
		await _frames(8)
		_tap(KEY_SPACE)
		for i in 32:
			if hero.action==&"jump": break
			await physics_frame
		await _frames(5)
		_tap(KEY_J)
		await _frames(4)
		if mode!="normal": _key(KEY_S,true)
		_tap(KEY_J)
		_key(KEY_S,false)
		for i in 35:
			if body.driven_down or (mode=="normal" and body.knockback_speed!=0): break
			await physics_frame
		_expect(body.driven_down==(mode!="normal") and (body.air_speed<0 if mode!="normal" else body.knockback_speed*side>0),"第二刀实按分支 "+mode)
		neighbor.position = body.position+Vector2(side*61,5)
		var near_hp: int = neighbor.hp
		if mode=="airborne": neighbor.receive_hit(0,side,1,false)
		if mode=="cover": get_nodes_in_group("dungeon_cover")[0].position = body.position+Vector2(side*31,0)
		if mode=="shield":
			neighbor.face = -side
			neighbor.guard_left = 0.8
		if mode=="interrupt": body.receive_hit(1,side,1,false)
		var collisions: Array[int] = []
		body.struck.connect(func(power: int): collisions.append(power))
		var impact_power := clampi(roundi(6+float(body.driven_height)*0.1),6,18)
		if mode=="pause":
			_tap(KEY_M)
			await _frames(2)
			var height: float = body.air_elevation
			await _frames(30)
			_expect(paused and landings.is_empty() and body.air_elevation==height,"地图打开时坠击停在空中")
			_tap(KEY_M)
		await _frames(70)
		_expect(landings.size()==(0 if mode in ["normal","interrupt"] else 1),"每次砸地只结算一次 "+mode)
		if mode!="normal":
			_expect(collisions==([] if mode=="interrupt" else [impact_power]),"被砸目标在触地时单独承受一次撞地伤害 "+mode)
		_expect(near_hp-neighbor.hp==(8 if mode in ["near","mirror","pause"] else 0),"落点旁敌人实际伤害 "+mode)
	route.room = route.DUNGEONS[0].boss_room
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	for mob in get_nodes_in_group("fighter_targets"):
		if not mob.boss: continue
		mob.receive_hit(1,1,1,false)
		_expect(not mob.airborne,"常态霸体的首领抵抗浮空")
		mob.expose_opening()
		mob.receive_hit(1,1,1,false)
		await _frames(6)
		mob.drive_down()
		_expect(not mob.driven_down and mob.air_speed>0,"首领按自身浮空受身规则行动")
	change_scene_to_file(route.TRAINING)
	await scene_changed
	var arena = current_scene
	var mute_before: bool = not arena.player.ha_enabled
	for muted in [true,false]:
		if muted==arena.player.ha_enabled: _tap(KEY_F5)
		arena.dummy.receive_hit(1,1,1,false)
		await _frames(7)
		arena.dummy.drive_down()
		for i in 45:
			await physics_frame
			if not arena.dummy.airborne: break
		_expect(not arena.dummy.airborne and not arena.dummy.driven_down and arena.landing_audio.playing!=muted,"木桩落地与 F5 音效开关 "+str(muted))
	if mute_before==arena.player.ha_enabled: _tap(KEY_F5)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[DRIVEN LANDING] failures=",failures)
	quit(1 if failures else 0)
