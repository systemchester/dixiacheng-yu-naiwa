extends "res://_selftest/soul_throw.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("vortex_wave_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	for mode in ["front","mirror","cooldown","miss","screen","edge"]:
		await _setup()
		var side := -1 if mode=="mirror" else 1
		hero.facing = side
		hero.position = hero.floor_bounds.get_center()
		for cover in get_nodes_in_group("dungeon_cover"): cover.position = hero.floor_bounds.position+Vector2(8,8)
		var near = current_scene._spawn(hero.position+Vector2(side*110,-35),8,false)
		var far = current_scene._spawn(hero.position+Vector2(side*145,38),12,false)
		for mob in [near,far]:
			mob.pace = 7
			mob.speed = 0
			mob.hp = 500
			mob.max_hp = 500
		if mode=="cooldown": hero.cooldowns[&"wave_grab"] = 4
		if mode=="miss":
			near.position.y += 130
			far.position.y += 60
		if mode in ["screen","edge"]:
			shield.position = hero.position+Vector2(160,45 if mode=="screen" else 68)
			shield.face = -1
			shield.speed = 0
			shield.set_physics_process(true)
			far.position = hero.position+Vector2(202,54)
		_key(KEY_E,true)
		if mode in ["screen","edge"]:
			await _frames(32)
			if mode=="screen":
				_expect(shield.tell_text()=="架盾抗吸" and not shield.pull_active and not far.pull_active and near.pull_active,"侧排盾卫举盾，护住斜后方同伴，另一排仍被卷入")
				for i in 95:
					await physics_frame
					if far.pull_active: break
				_expect(far.pull_active and shield.pull_active,"盾势耗尽后同一次吸附突破盾线")
			else:
				_expect(far.pull_active and not shield.pull_active,"吸取宽度外的盾卫无法掩护侧排")
			_key(KEY_E,false)
			continue
		await _frames(78)
		if mode!="miss": _expect(near.pull_active and far.pull_active and near.position.distance_to(far.position)<8,"两排怪实际聚到身前 "+mode)
		var near_hits: Array[StringName] = []
		var far_hits: Array[StringName] = []
		near.struck.connect(func(_amount): near_hits.append(hero.action))
		far.struck.connect(func(_amount): far_hits.append(hero.action))
		_key(KEY_E,false)
		for i in 40:
			await physics_frame
			if hero.last_frame>=10: break
		_key(KEY_H,true)
		var actions: Array[StringName] = []
		hero.action_changed.connect(func(next): actions.append(next))
		_tap(KEY_Z)
		_key(KEY_H,false)
		for i in 26:
			await physics_frame
			if hero.wave_victim or hero.last_frame>=12: break
		if mode in ["cooldown","miss"]:
			await _frames(25)
			_expect(&"wave_grab" not in actions and hero.action==&"idle" and not hero.wave_victim,"挥空或裂波冷却时不补发追抓 "+mode)
			continue
		var caught = hero.wave_victim
		if not _expect(caught in [near,far] and hero.has_grab_protection() and hero.vortex_targets.is_empty(),"终结斩命中，群吸结束后只抓住一只 "+mode): continue
		var other = far if caught==near else near
		var other_hits: Array[StringName] = far_hits if caught==near else near_hits
		var collisions: Array[Node2D] = []
		caught.throw_clash.connect(func(body,_damage,_impact): collisions.append(body))
		_expect(not other.pull_active and near_hits.count(&"soul_grasp")==1 and far_hits.count(&"soul_grasp")==1,"松 E 两敌各受一次斩击 "+mode)
		_tap(KEY_A if side>0 else KEY_D)
		for i in 55:
			await physics_frame
			if hero.throw_released: break
		_expect(other_hits.count(&"wave_grab")>0 and hero.thrown_target==caught and hero.facing==-side and collisions==[other],"波轮波及同伴，反抛时两敌发生碰撞 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[VORTEX WAVE] failures=",failures)
	quit(1 if failures else 0)
