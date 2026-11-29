extends "res://_selftest/boss_breakfall.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("backstep_punish_%d.cfg"%OS.get_process_id())
	for mode in ["grip","mirror","turn_away","early","grace","miss","cut","cooldown","pause"]:
		await _room(1)
		var side := -1 if mode=="mirror" else 1
		for cover in get_nodes_in_group("dungeon_cover"):
			cover.position = boss.bounds.position+Vector2(8,8)
		boss.position = boss.bounds.get_center()
		boss.pace = 0
		hero.position = boss.position+Vector2(side*150,0)
		hero.facing = side
		for i in 35:
			await physics_frame
			if boss.telegraph>0: break
		_expect(boss.telegraph>0 and boss.has_super_armor(),"首领霸体起手 "+mode)
		if mode=="miss": hero.position.y += 55
		if mode=="grace": current_scene.grace = 2
		if mode=="cooldown": hero.cooldowns[&"soul_hand"] = 3.0
		for i in 35:
			if boss.telegraph <= (0.21 if mode=="early" else 0.085): break
			await physics_frame
		_tap(KEY_K)
		for i in 20:
			await physics_frame
			if boss.telegraph<=0: break
		var earned: bool = mode not in ["early","grace","miss"]
		_expect((hero.backstep_counter==hero.BackstepCounter.READY)==earned and route.hp==route.MAX_HP,"落点和闪避时机判定 "+mode)
		if not earned:
			_expect((boss.opening_left>0)==(mode=="miss"),"走出范围照常产生落空破绽，普通无敌帧不破霸体 "+mode)
			continue
		_expect(boss.opening_left>0 and not boss.has_super_armor(),"闪过重击后首领可抓 "+mode)
		_key(KEY_F,true)
		if mode=="cooldown":
			_expect(hero.backstep_counter==hero.BackstepCounter.READY,"抓取冷却期间无法预输入")
			_key(KEY_F,false)
			continue
		_expect(hero.backstep_counter==hero.BackstepCounter.GRAB and hero.cooldown_left(&"soul_hand")==0,"着地前只记录抓取意图")
		if mode=="pause":
			_tap(KEY_M)
			var frozen: float = hero.elapsed
			for i in 20: await physics_frame
			_expect(paused and hero.elapsed==frozen and hero.backstep_counter==hero.BackstepCounter.GRAB,"地图暂停冻结后跳与反抓")
			_tap(KEY_M)
		if mode=="cut": _tap(KEY_J)
		var away := KEY_A if side>0 else KEY_D
		if mode=="turn_away": _key(away,true)
		for i in 42:
			await physics_frame
			if hero.absorb_target==boss: break
		if mode=="cut":
			_expect(not boss.pull_active and hero.cooldown_left(&"soul_hand")==0,"改按 J 出后跳斩会放弃落地反抓")
		elif mode=="turn_away":
			_expect(hero.facing==-side and not boss.pull_active and hero.cooldown_left(&"soul_hand")>0,"落地反向出手能挥空")
			_key(away,false)
		else:
			_expect(hero.elevation==0 and hero.absorb_target==boss and boss.pull_active and boss.opening_left==0,"穿过首领后在另一侧落地，消耗破绽抓住首领 "+mode)
		_key(KEY_F,false)
		for i in 12: await physics_frame
		if mode in ["grip","mirror","pause"]:
			_expect(not boss.pull_active and boss.thrown_body,"松 F 完成反抛 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BACKSTEP PUNISH] failures=",failures)
	quit(1 if failures else 0)
