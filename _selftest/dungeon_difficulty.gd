extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_difficulty_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	var data: Dictionary = route.DUNGEONS[0]
	route.records.set_value("centiseconds",data.scene,100)
	_expect(route.best_clear_time(0) == 100 and route.unlocked_difficulty(0) == 0,"旧存档保留普通纪录")
	change_scene_to_file(route.SELECT)
	await _scene(route.SELECT)
	_tap(KEY_E)
	_tap(KEY_J)
	_expect(current_scene.selected_tier == 1 and not route.changing,"可预览锁定难度，无法进入")
	_tap(KEY_Q)
	for tier in range(route.TIERS.size()):
		if tier > 0:
			await _scene(route.SELECT)
			_click(current_scene._tier_rect(tier).get_center())
		_tap(KEY_J)
		if not _expect(await _scene(data.scene) and route.difficulty == tier,"选图进入选定难度"): break
		var enemy = get_nodes_in_group("fighter_targets")[0]
		_expect(enemy.max_hp == roundi(data.hp * route.TIERS[tier].hp),"怪物使用当前难度生命")
		current_scene._hurt(current_scene.player.position.x+30,false,false)
		_expect(route.MAX_HP-route.hp == roundi(data.damage * route.TIERS[tier].damage),"当前难度伤害")
		if tier == 1:
			route.finish(false)
			await _scene(route.RESULT)
			_tap(KEY_J)
			_expect(await _scene(data.scene) and route.difficulty == tier,"失败重试保持冒险难度")
			route.hits_taken = 7
			route.best_combo = 20
			route.finish(true)
			await _scene(route.RESULT)
			_expect(route.clear_rank() == "A" and route.unlocked_difficulty(0) == tier,"冒险 A 评级不能解锁勇士")
			_tap(KEY_ESCAPE)
			await _scene(route.STREET)
			route.start(0,tier)
			await _scene(data.scene)
		route.best_combo = 20
		route.hits_taken = 0
		route.kills = 10
		route.run_seconds = 30.0
		route.finish(true)
		await _scene(route.RESULT)
		var unlocked := mini(tier+1,route.TIERS.size()-1)
		_expect(route.unlocked_difficulty(0) == unlocked and route.unlocked_difficulty(1) == 0,"逐档解锁且各副本独立")
		_expect(route.best_clear_time(0) == 100,"解锁不覆盖旧普通纪录")
		_expect(route.clear_cards.min() == roundi(130.0*route.TIERS[tier].gold),"翻牌金币使用难度倍率")
		_tap(KEY_ESCAPE)
		await _scene(route.STREET)
		route.records = ConfigFile.new()
		_expect(route.records.load(route.records_path) == OK and route.unlocked_difficulty(0) == unlocked,"解锁进度可重新读档")
		if tier+1 < route.TIERS.size():
			route.go(route.SELECT)
	DirAccess.remove_absolute(route.records_path)
	root.get_node("Music").stop()
	OS.delay_msec(250)
	await process_frame
	print("[DIFFICULTY] failures=",failures)
	quit(1 if failures else 0)
