extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _setup(index: int):
	route.room = 0
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[index].scene)
	await scene_changed
	var field = current_scene
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = Vector2(830,324)
	return field

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_vent_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	for index in [1,2]:
		var field = await _setup(index)
		var vent = field.vent
		var player = field.player
		var targets := get_nodes_in_group("fighter_targets")
		var grounded = targets[0]
		var airborne = targets[1]
		grounded.position = vent.position
		airborne.position = vent.position
		airborne.air_elevation = 90
		await _frames(5)
		_expect(vent.state == vent.State.READY,"怪物站在未启动的踏板上不自行引爆")
		player.position = vent.position - Vector2(62,0)
		_key(KEY_D,true)
		for i in 40:
			if vent.state == vent.State.WARNING: break
			await physics_frame
		_key(KEY_D,false)
		_expect(vent.state == vent.State.WARNING and route.hp == route.MAX_HP,"实际走上踏板后先预警")
		_tap(KEY_M)
		var remaining: float = vent.remaining
		await _frames(30)
		_expect(paused and is_equal_approx(remaining,vent.remaining),"地图打开时机关暂停")
		_tap(KEY_M)
		if index == 1:
			_key(KEY_A,true)
		else:
			for i in 80:
				if vent.remaining <= 0.22: break
				await physics_frame
			_tap(KEY_SPACE)
		for i in 100:
			if vent.state == vent.State.BURST: break
			await physics_frame
		_key(KEY_A,false)
		_expect(vent.state == vent.State.BURST and route.hp == route.MAX_HP,"走出火圈或按空格跃过水汽可以避伤")
		_expect(grounded.hp == grounded.max_hp-ceili(grounded.max_hp*0.32) and airborne.hp == airborne.max_hp,"只伤到喷口范围内的低空目标")
		_expect(field.hud.combo == 0 and route.counter_hits == 0,"环境伤害不计入刀击连段")
		var after: int = grounded.hp
		await _frames(32)
		_expect(grounded.hp == after and vent.state == vent.State.COOLING,"同一轮喷发仅结算一次")
		player.position = vent.position
		await _frames(200)
		_expect(grounded.hp == after and route.hp == route.MAX_HP and vent.state == vent.State.COOLING,"持续压住踏板不会反复喷发")
		# Clear a room with a final environmental kill. The normal loot/door path must run.
		for mob in targets:
			if mob != grounded: mob.receive_vent_hit(mob.hp)
		grounded.hp = 1
		player.position = vent.position - Vector2(120,0)
		await _frames(190)
		player.position = vent.position
		var kills_before: int = route.kills
		await _frames(105)
		_expect(route.hp < route.MAX_HP and grounded.dead and field.living == 0 and route.kills == kills_before+1,"留在喷口会受伤，最后一只怪正常计入击败")
		_expect(not field.exits[0].locked and field.drops.size() > 0 and vent.state == vent.State.OFF,"环境击杀掉金币、开门并关闭机关")
		var prior = vent
		await _cross_room(field,Vector2i.RIGHT,1)
		await _frames(2)
		_expect(not is_instance_valid(prior) and field.vent.global_position.x > field.ROOM_SPAN,"过门销毁旧机关，新房机关使用本房坐标")
		for mob in get_nodes_in_group("fighter_targets"):
			mob.receive_vent_hit(mob.hp)
		await _cross_room(field,Vector2i.LEFT,0)
		_expect(field.vent.state == field.vent.State.OFF,"返回已清场房间时机关保持关闭")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[VENT] failures=",failures)
	quit(1 if failures else 0)
