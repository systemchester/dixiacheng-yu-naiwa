extends "res://_selftest/quick_rebound.gd"

var runner

func _hold_getup() -> void:
	for code in held.keys(): _key(code,false)
	await _knockdown()
	_key(KEY_V,true)
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.charger: runner=mob
	for i in 24:
		await physics_frame
		if hero.action==&"rebound": break
	runner.position=hero.position+Vector2(126,0)
	runner.pace=0
	runner.set_physics_process(true)

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("getup_charge_%d.cfg"%OS.get_process_id())
	for mode in ["stay","dodge","strike","blocker","pillar","late_blocker","muted"]:
		await _hold_getup()
		if mode=="blocker": rogue.position=hero.position+Vector2(55,0)
		if mode=="pillar":
			var pillar=get_nodes_in_group("dungeon_cover")[1]
			hero.position=pillar.position-Vector2(64,0)
			runner.position=pillar.position+Vector2(62,0)
		await _frames(24)
		if mode in ["blocker","pillar"]:
			_expect(not runner.watched_feet.is_finite() and runner.telegraph<=0 and runner.rush_left<=0,"友军与石柱后不能锁起身线 "+mode)
			continue
		if not _expect(runner.watched_feet==hero.position and runner.telegraph<=0 and runner.tell_text()=="守候起身","受身期间守线并保留冲锋 "+mode): continue
		var before: int=route.hp
		_tap(KEY_M)
		await _frames(16)
		_expect(paused and runner.watched_feet==hero.position and runner.telegraph<=0,"暂停保留守候架势")
		_tap(KEY_ESCAPE)
		await process_frame
		if mode=="late_blocker": rogue.position=hero.position+Vector2(58,0)
		if mode=="muted": _tap(KEY_F5)
		_key(KEY_V,false)
		if mode=="dodge": _key(KEY_W,true)
		if mode=="late_blocker":
			await _frames(8)
			_expect(not runner.wake_rush and runner.telegraph<=0,"起身一刻有援兵进入跑道就撤销截击")
			continue
		for i in 8:
			await physics_frame
			if runner.telegraph>0: break
		_expect(runner.wake_rush and runner.telegraph>0.40 and runner.tell_text()=="截击 · 已锁线","起身后才开始完整冲锋预警")
		_expect(runner.steps.stream==runner.SCRAPE if mode!="muted" else not runner.steps.playing,"蓄力摩擦声服从 F5 开关")
		var locked: Vector2=runner.aim
		if mode=="strike":
			_key(KEY_D,true)
			await _frames(2)
			_key(KEY_D,false)
			_tap(KEY_J)
			await _frames(48)
			_expect(runner.hp<runner.max_hp and not runner.wake_rush and runner.rush_left<=0 and route.hp==before,"转身按 J 能截断起跑")
			continue
		if mode=="dodge":
			await _frames(12)
			_key(KEY_W,false)
			_expect(hero.position.y<runner.position.y-17 and runner.aim==locked,"换线后预警与冲锋方向一致")
		await _frames(56)
		if mode in ["stay","muted"]:
			_expect(route.hp<before and runner.opening_left<=0,"原地起身会被截击，命中不露破绽")
			_expect(runner.steps.stream==runner.FOOTFALLS if mode!="muted" else runner.steps.stream==null,"突进切换脚步声，静音时跳过")
			if mode=="muted": _tap(KEY_F5)
		else:
			_expect(route.hp==before and runner.opening_left>0,"截击落空露出反击破绽")
			var exploited: Array[bool]=[]
			runner.opening_exploited.connect(func(): exploited.append(true))
			_tap(KEY_J)
			await _frames(25)
			_expect(exploited==[true],"J 能命中冲过身后的敌人并利用破绽")
	await _knockdown()
	boss.position=boss.bounds.end-Vector2(2,2)
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.charger: runner=mob
	runner.position=hero.position-Vector2(117,0)
	runner.pace=0
	runner.set_physics_process(true)
	await _frames(4)
	_expect(hero.action==&"down" and runner.watched_feet.is_finite() and runner.telegraph<=0,"普通倒地期间也会观察玩家")
	for i in 120:
		await physics_frame
		if runner.telegraph>0: break
	_expect(hero.action!=&"down" and runner.wake_rush and runner.aim.x>0.9,"自然起身后从左侧截击")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[GETUP CHARGE] failures=",failures)
	quit(1 if failures else 0)
