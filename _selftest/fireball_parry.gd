extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_fireball_%d.cfg" % OS.get_process_id())
	route.dungeon = 1
	var data: Dictionary = route.DUNGEONS[1]
	for sample in ["grab","counter","early","back","cover","shield","ground"]:
		route.room = data.element_room
		route.hp = route.MAX_HP
		change_scene_to_file(data.scene)
		await scene_changed
		var field = current_scene
		var hero = field.player
		var boss = field.hud.boss_actor
		var side := -1 if sample == "counter" else 1
		var center: Vector2 = hero.floor_bounds.get_center()
		hero.position = center-Vector2(side*105,0)
		hero.facing = -side if sample == "back" else side
		boss.position = center+Vector2(side*105,0)
		boss.face = -side
		boss.pace = 0
		if sample == "ground": boss.casts = 1
		var guards: int = route.perfect_guards
		var shot: Node2D
		for i in 90:
			await physics_frame
			if not boss.pending.is_empty():
				shot = boss.pending[0]
				break
		if not _expect(is_instance_valid(shot),"火女在房间内主动施法 "+sample): break
		if sample in ["early","ground"]: _key(KEY_H,true)
		for i in 150:
			await physics_frame
			if not is_instance_valid(shot): break
			if shot.launched and shot.kind == shot.Kind.FIREBALL and absf(hero.position.x-shot.position.x)<65:
				_key(KEY_H,true)
				break
		var bolt: Node2D
		for i in 20:
			await physics_frame
			bolt = get_first_node_in_group("returned_spell_bolts")
			if bolt or not is_instance_valid(shot): break
		_key(KEY_H,false)
		if sample in ["early","back","ground"]:
			_expect(not bolt and route.perfect_guards==guards and (route.hp==route.MAX_HP)==(sample=="early"),"正面提前格挡可防火球，背向与地火受伤 "+sample)
			continue
		if not _expect(bolt and route.hp==route.MAX_HP and route.perfect_guards==guards+1,"火球精准格挡一次 "+sample): continue
		_expect(bolt.direction.x*side>0.95 and field.contact_audio.stream==field.REFLECT_SOUND,"回弹沿来路并播放格挡回响")
		var cover: Node2D
		var shield: Node2D
		if sample == "cover":
			cover = field.Cover.new()
			cover.position = bolt.position+Vector2(side*90,0)
			field.get_node("Actors").add_child(cover)
		elif sample == "shield":
			shield = field._spawn(bolt.position+Vector2(side*100,0),4,false)
			shield.guard_left = shield.HOLD
			shield.face = -side
			shield.set_physics_process(false)
		elif sample == "grab":
			_key(KEY_D,true)
		for i in 90:
			await physics_frame
			if not is_instance_valid(bolt): break
		match sample:
			"cover": _expect(cover.hp==16 and boss.hp==boss.max_hp and not boss.counter_with_firewall,"木栅截住回弹")
			"shield": _expect(shield.guard_left==0 and shield.opening_left>0 and boss.hp==boss.max_hp,"盾兵挡住回弹后失衡")
			"counter","grab":
				_expect(boss.hp<boss.max_hp and boss.opening_left>0 and not boss.has_super_armor(),"击中施法者后留下可抓破绽")
				if sample=="grab":
					for i in 60:
						if hero.position.distance_to(boss.position)<59: break
						await physics_frame
					_key(KEY_D,false)
					_key(KEY_H,true)
					_tap(KEY_Z)
					for i in 32:
						await physics_frame
						if hero.wave_victim==boss: break
					_expect(hero.wave_victim==boss and boss.pull_active,"玩家追上火女并用裂波斩抓住")
					_key(KEY_H,false)
				else:
					boss.casts=2
					boss.pace=0
					for i in 150:
						await physics_frame
						if not boss.pending.is_empty(): break
					_expect(not boss.pending.is_empty() and boss.next_spell==field.ElementSpell.Kind.FIREWALL and boss.cast_tell=="地火反制" and not boss.counter_with_firewall,"火女下一次主动改用地火")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[FIREBALL] failures=",failures)
	quit(1 if failures else 0)

