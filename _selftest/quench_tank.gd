extends "res://_selftest/furnace_cover.gd"

var tank
var caster

func setup(id: int) -> void:
	for key in held.keys(): _key(key,false)
	route.room = id
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	tank = field.quench_tank
	for mob in get_nodes_in_group("fighter_targets"):
		mob.position = hero.floor_bounds.position+Vector2(45,18)
		mob.set_physics_process(false)
		if mob.boss: boss = mob
		if mob.caster: caster = mob

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_quench_%d.cfg"%OS.get_process_id())
	for side in [-1,1]:
		await setup(2)
		hero.position = tank.position-Vector2(side*52,0)
		hero.facing = side
		boss.position = tank.position+Vector2(side*64,0)
		boss.next_heavy = true
		boss.pace = 0
		boss.set_physics_process(true)
		await frames(2)
		_expect(boss.signature.visible and boss.telegraph>0,"巨像起手")
		_tap(KEY_J)
		await frames(35)
		_expect(boss.hp==boss.max_hp-14 and boss.opening_left>0 and not boss.signature.visible and route.hp==route.MAX_HP,"双向 J 冲开喷火并制造一次破绽")
		_expect(field.broken_cover.has(Vector2i(2,5)),"保存罐体消耗状态")
		route.room=3
		field._room()
		route.room=2
		field._room()
		_expect(not is_instance_valid(field.quench_tank),"返回房间水罐保持耗尽")

	for mode in ["hot","wall","pause"]:
		await setup(3)
		field.vent._press()
		hero.position=tank.position+Vector2(51,0)
		hero.facing=-1
		var victim=get_nodes_in_group("fighter_targets")[0]
		victim.position=tank.position-Vector2(87,0)
		if mode=="wall": get_nodes_in_group("dungeon_cover")[1].position=tank.position-Vector2(48,0)
		_tap(KEY_J)
		for i in 30:
			if tank.front>0: break
			await physics_frame
		if mode=="pause":
			_tap(KEY_M)
			await frames(2)
			var front: float=tank.front
			await frames(12)
			_expect(paused and is_equal_approx(front,tank.front),"暂停冻结水流")
			_tap(KEY_ESCAPE)
		await frames(23)
		if mode=="wall":
			_expect(field.vent.state==field.vent.State.WARNING and victim.hp==victim.max_hp,"石柱阻断冷却和伤害")
		else:
			_expect(field.vent.state==field.vent.State.COOLING and not field.vent.is_in_group("monster_hazard_warnings") and victim.hp==victim.max_hp-14,"水流横扫敌人且火口提前冷却")

	for mode in ["enemy","jump","friend","interrupt"]:
		await setup(2)
		hero.position=tank.position+Vector2(79,0)
		caster.position=tank.position-Vector2(111,0)
		caster.pace=0
		if mode=="friend": boss.position=tank.position+Vector2(46,-7)
		caster.set_physics_process(true)
		await frames(2)
		if mode=="friend":
			_expect(caster.breach_id==0 and tank.hp>0,"水路中有同伴时不射阀门")
			continue
		_expect(caster.tell_text()=="瞄准水阀","咒师主动锁阀")
		if mode=="interrupt": caster.receive_weapon_hit(5,-1,0,hero.position.x)
		if mode=="jump":
			for i in 100:
				if tank.side!=0: break
				await physics_frame
			_tap(KEY_SPACE)
		await frames(91)
		if mode=="interrupt":
			_expect(is_instance_valid(field.quench_tank) and tank.hp>0 and route.hp==route.MAX_HP,"打断施法可保留阀门")
		else:
			_expect(field.broken_cover.has(Vector2i(2,5)) and route.hp==route.MAX_HP-(route.DUNGEONS[1].damage if mode=="enemy" else 0),"飞弹开阀后按水流高度判定 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[QUENCH TANK] failures=",failures)
	quit(1 if failures else 0)
