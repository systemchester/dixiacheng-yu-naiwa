extends "res://_selftest/boss_breakfall.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_answer_%d.cfg" % OS.get_process_id())
	for mode in ["normal","mirror","early","core","late","echo","pause","return"]:
		route.difficulty = 1 if mode=="echo" else 0
		await _room(2)
		var field = current_scene
		var bell = field.answering_bell
		var side := -1 if mode=="mirror" else 1
		hero.position = bell.position-Vector2(side*42,0)
		hero.facing = side
		boss.position = bell.position+Vector2(side*90,0)
		if mode=="core": boss.position = bell.position+Vector2(48,0)
		if mode=="echo":
			boss.position = bell.position+Vector2(14,-22)
			hero.position = bell.position-Vector2(42,14)
		var notes: Array[bool] = []
		bell.rang.connect(func(answered: bool): notes.append(answered))
		if mode=="early":
			_tap(KEY_J)
			await _frames(38)
			_expect(notes==[false] and bell.hp>0,"敲早只发出钟声，钟仍可用")
			boss.position = bell.position+Vector2(90,0)
		boss.next_heavy = true
		boss.pace = 0
		for i in 35:
			await physics_frame
			if boss.telegraph>0: break
		await _frames(2)
		_expect(boss.telegraph>0 and bell.ready_to_answer==(mode not in ["core","echo"]),"钟身亮起遵循实际环形判定 "+mode)
		if mode=="echo":
			for i in 35:
				if boss.echo_stage==boss.Echo.WAIT: break
				await physics_frame
			_key(KEY_S,true)
			for i in 18:
				if hero.position.y>=bell.position.y+6: break
				await physics_frame
			_key(KEY_S,false)
			for i in 62:
				await physics_frame
				if boss.signature.inner_echo and bell.ready_to_answer: break
			_expect(boss.echo_stage==boss.Echo.CAST and bell.ready_to_answer,"内圈追震使同一口钟转亮")
		if mode=="pause":
			_tap(KEY_M)
			await _frames(3)
			var clock: float = boss.telegraph
			await _frames(40)
			_expect(paused and bell.ready_to_answer and boss.telegraph==clock,"小地图冻结应声时机")
			_tap(KEY_M)
		if mode=="late":
			await _frames(35)
			_expect(route.hp<route.MAX_HP,"预警落地真实造成伤害")
			await _frames(40)
			hero.position=bell.position-Vector2(42,0)
		_tap(KEY_J)
		await _frames(16)
		if mode in ["core","late"]:
			_expect(notes==[false] and bell.hp>0 and not field.broken_cover.has(Vector2i(3,7)),"范围或时机不符保留铜钟 "+mode)
			continue
		_expect(notes.count(true)==1 and boss.hp==boss.max_hp and boss.opening_left>0.8 and not boss.signature.visible,"隔钟按 J 打断，剑没有直接打中首领 "+mode)
		await _frames(30)
		_expect(route.hp==route.MAX_HP and not is_instance_valid(bell) and field.broken_cover.has(Vector2i(3,7)),"成功消耗一次，原震波未落地 "+mode)
		if mode=="return":
			for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
			route.room = 2
			field._room()
			for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
			route.room = 3
			field._room()
			_expect(not is_instance_valid(field.answering_bell),"回访不再刷新已裂铜钟")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ANSWERING BELL] failures=",failures)
	quit(1 if failures else 0)
