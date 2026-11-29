extends "res://_selftest/journey_route.gd"

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_witness_%d.cfg" % OS.get_process_id())
	route.room = route.DUNGEONS[0].boss_room
	for mode in ["riposte","mirror","early","hidden","committed","distant","pause","two"]:
		_key(KEY_H,false)
		route.hp = route.MAX_HP
		change_scene_to_file(route.DUNGEONS[0].scene)
		await scene_changed
		var field = current_scene
		var hero = field.player
		var party := get_nodes_in_group("fighter_targets")
		var leader = party[0]
		var scout = party[1]
		var side := -1 if mode=="mirror" else 1
		for mob in party:
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(16,16)
		hero.position = hero.floor_bounds.position+Vector2(220,61)
		hero.facing = side
		leader.position = hero.position+Vector2(side*61,0)
		leader.pace = 0
		leader.set_physics_process(true)
		await _frames(2)
		if mode=="early": _key(KEY_H,true)
		for i in 35:
			if leader.telegraph <= 0.12: break
			await physics_frame
		scout.position = hero.position+Vector2(side*(220 if mode=="distant" else 98),34)
		scout.face = -side
		scout.pace = 3
		scout.set_physics_process(true)
		if mode=="hidden":
			get_nodes_in_group("dungeon_cover")[0].position = scout.position.lerp(leader.position,0.5)
		if mode=="committed": scout.counter()
		var second
		if mode=="two":
			field._spawn(hero.position+Vector2(side*127,25),8,false)
			second = get_nodes_in_group("fighter_targets").back()
			second.pace = 3
			second.face = -side
		_key(KEY_H,true)
		for i in 16:
			if leader.telegraph <= 0: break
			await physics_frame
		_expect((leader.opening_left>0)==(mode!="early"),"实际格挡判定 "+mode)
		var reacts: bool = mode in ["riposte","mirror","pause","two"]
		_expect((scout.wary_left>0)==reacts,"旁观者选择 "+mode)
		if mode=="two": _expect(second.wary_left==0,"只有最近一名旁观者退让")
		if mode=="committed": _expect(scout.telegraph>0,"已经举起的刀仍能落下")
		if not reacts: continue
		var start: Vector2 = scout.position
		_expect(scout.tell_text()=="避其锋芒","可读的后撤提示 "+mode)
		if mode=="pause":
			_tap(KEY_M)
			await _frames(2)
			var remaining: float = scout.wary_left
			var at: Vector2 = scout.position
			await _frames(25)
			_expect(paused and scout.wary_left==remaining and scout.position==at,"地图冻结后撤")
			_tap(KEY_M)
		_key(KEY_H,false)
		_tap(KEY_J)
		await _frames(23)
		_expect(leader.hp<leader.max_hp and route.hp==route.MAX_HP,"J 反斩实际命中 "+mode)
		_expect((scout.position.x-start.x)*side>12 and scout.face==-side,"面向玩家退出剑线 "+mode)
		await _frames(45)
		_expect(scout.wary_left==0,"重新投入战斗 "+mode)
		if mode=="riposte":
			for i in 220:
				if scout.telegraph>0: break
				await physics_frame
			_expect(scout.telegraph>0,"同一伏击手再次接近玩家并举刀")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[PARRY WITNESS] failures=",failures)
	quit(1 if failures else 0)
