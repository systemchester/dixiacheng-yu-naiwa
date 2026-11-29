extends "res://_selftest/earth_wave.gd"

func _stage(boss_room := false) -> void:
	await _room(boss_room)
	hero.position = hero.floor_bounds.get_center()
	for cover in get_nodes_in_group("dungeon_cover"):
		cover.position = hero.floor_bounds.position+Vector2(12,12)

func _last_pulse() -> void:
	for i in 100:
		await physics_frame
		if hero.action == &"eruption" and hero.eruption_series != 0 and hero.eruption_tick_left == 0: return

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_eruption_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	for grab in [false,true]:
		await _stage()
		var mob = party[0]
		mob.position = hero.position+Vector2(62,0)
		mob.set_physics_process(true)
		var hits: Array[int] = []
		mob.struck.connect(func(damage): hits.append(damage))
		_tap(KEY_J)
		for i in 25:
			await physics_frame
			if hero.cut_connected: break
		_tap(KEY_U)
		await _frames(2)
		_expect(hero.action == &"eruption","普攻命中可立即取消接怒气")
		await _last_pulse()
		_expect(hits.size()==9 and hero.air_contact and hero.action==&"eruption","八段持续喷发后，存活的普通怪被末段挑起")
		var hit_count := hits.size()
		if grab:
			_key(KEY_F,true)
			await _frames(18)
			_expect(hero.action==&"soul_hand" and mob.pull_active,"末段后近身 F 抓住实际浮空的敌人")
			_key(KEY_F,false)
		else:
			_tap(KEY_SPACE)
			await _frames(5)
			_tap(KEY_J)
			await _frames(11)
			_expect(hero.action==&"air_cut" and hits.size()>hit_count,"末段接跳跃和 J 在空中实际命中")

	await _stage()
	var flank = party[1]
	flank.position = hero.position+Vector2(97,38)
	flank.set_physics_process(true)
	_tap(KEY_U)
	await _last_pulse()
	_expect(flank.dodge_rest>0 and flank.hp==500,"边缘的侧翼怪看到抬手后能走出喷发区（侧翼 %s，避让冷却 %.2f，剩余 HP %d，距中线 %.1f）"%[flank.flanker,flank.dodge_rest,flank.hp,absf(flank.position.y-hero.position.y)])

	await _stage(true)
	var boss = party.filter(func(mob): return mob.boss).front()
	boss.position = hero.position+Vector2(66,0)
	_tap(KEY_U)
	await _last_pulse()
	_expect(boss.hp<500 and not hero.air_contact and not boss.airborne,"站稳的霸体首领受伤，无法触发挑空追击")
	await _stage()
	var late = party[0]
	late.position = hero.position+Vector2(61,0)
	_tap(KEY_U)
	for i in 100:
		await physics_frame
		if hero.eruption_tick_left==1: break
	late.position.y += 75
	await _last_pulse()
	_expect(late.hp<500 and not hero.air_contact,"前七段命中后走出末段范围不触发追击")
	await _stage()
	var fragile = party[0]
	fragile.position = hero.position+Vector2(60,0)
	fragile.hp = hero.ERUPTION_TICKS * hero.ERUPTION_TICK_DAMAGE
	_tap(KEY_U)
	await _last_pulse()
	_expect(fragile.dead and not hero.air_contact,"末段击倒最后一个范围内的目标不触发追击")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ERUPTION CHAIN] failures=",failures)
	quit(1 if failures else 0)
