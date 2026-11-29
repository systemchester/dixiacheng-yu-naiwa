extends "res://_selftest/journey_route.gd"

var boss
var hero

func _room(index: int) -> void:
	route.dungeon = index
	route.room = route.DUNGEONS[index].boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[index].scene)
	await scene_changed
	hero = current_scene.player
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.boss: boss = mob
		else:
			mob.position = mob.bounds.end-Vector2(12,12)
			mob.set_physics_process(false)
	boss.position = boss.bounds.position+Vector2(365,78)
	boss.pace = 3.0
	hero.position = boss.position-Vector2(88,0)
	hero.facing = 1

func _prime_drop() -> void:
	boss.expose_opening()
	boss.receive_hit(1,1,1,false)
	for i in 8: await physics_frame
	boss.receive_hit(1,1,0,false)
	boss.receive_hit(1,1,0,false)
	_expect(boss.tell_text() == "即将受身" and boss.air_speed > 0,"第三次空中追击前先给出提示")
	boss.receive_hit(1,1,0,false)
	var before: int = boss.hp
	boss.receive_hit(2,1,1,false)
	_expect(boss.breaking_fall and boss.air_speed < 0 and boss.hp == before-2,"受身下落仍受伤，追加上挑无法再次抬高")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_breakfall_%d.cfg" % OS.get_process_id())
	for index in route.DUNGEONS.size():
		await _room(index)
		await _prime_drop()
		for frame in 45:
			if boss.telegraph > 0: break
			await physics_frame
		_expect(not boss.airborne and boss.telegraph > 0.40 and boss.signature.visible and boss.signature.kind == route.DUNGEONS[index].signature,"落地后完整预警本副本首领招式")
		match index:
			0:
				_tap(KEY_J)
				for frame in 24: await physics_frame
				_expect(boss.telegraph > 0 and boss.opening_left == 0 and boss.signature.visible,"受身后的霸体反击承受普攻后继续")
			1:
				for frame in 37: await physics_frame
				_expect(route.hp < route.MAX_HP,"站在熔炉扇区受到实际首领伤害")
			2:
				_tap(KEY_SPACE)
				for frame in 35: await physics_frame
				_expect(route.hp == route.MAX_HP and boss.opening_left > 0,"C跳过震波，首领留出反击破绽")
			3:
				boss.expose_opening()
				boss.receive_hit(1,1,1,false)
				for i in 5: boss.receive_hit(1,1,0,false)
				_expect(boss.air_speed > 0 and not boss.breaking_fall,"冷却期间仍能打完整浮空连段")
	await _room(0)
	boss.expose_opening()
	_tap(KEY_U)
	var saw_drop := false
	var hits: Array[int] = []
	boss.struck.connect(func(damage: int): hits.append(damage))
	for frame in 110:
		await physics_frame
		if boss.breaking_fall: saw_drop = true
	_expect(saw_drop and hits.size() == hero.ERUPTION_TICKS,"实按 U 怒气爆发触发受身，八段伤害全部结算")
	await _room(0)
	await _prime_drop()
	boss.pull_toward(30)
	for frame in 50: await physics_frame
	_expect(boss.telegraph == 0 and not boss.breaking_fall,"落地前抓取首领可取消反击")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BREAKFALL] failures=",failures)
	quit(1 if failures else 0)
