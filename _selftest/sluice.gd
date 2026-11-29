extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_sluice_%d.cfg" % OS.get_process_id())
	route.room = 0
	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	var field = current_scene
	var hero = field.player
	var gate = field.sluice
	var center: Vector2 = gate.position
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = Vector2(845,330)
	var rogue = party[1]
	var brute = party[3]
	hero.position = gate.wheel_feet()-Vector2(61,0)
	hero.facing = 1
	await _frames(41)
	_tap(KEY_J)
	for i in 35:
		await physics_frame
		if gate.phase == gate.Phase.RISING: break
	_expect(gate.phase == gate.Phase.RISING and gate.is_in_group("monster_hazard_warnings"),"实际 J 刀击阀轮，水道提前预警")
	rogue.position = center+Vector2(0,11)
	rogue.pace = 4
	rogue.set_physics_process(true)
	brute.position = center+Vector2(22,4)
	var initial: Vector2 = brute.position
	for i in 75:
		await physics_frame
		if gate.phase == gate.Phase.FLOWING: break
	_expect(not gate._in_water(rogue.position,0) and rogue.trap_evasion.refuge.is_finite(),"伏击手看到泄洪预警后移到干地")
	_expect(initial.distance_to(brute.position) < 3,"预警期间重装怪物保持站位")
	hero.position = center-Vector2(22,0)
	hero.facing = -1
	_key(KEY_H,true)
	await _frames(16)
	var braced: Vector2 = hero.position
	await _frames(12)
	_expect(hero.action == &"guard" and braced.distance_to(hero.position)<1,"迎着水流按 H 可稳住位置")
	_expect(brute.position.x > initial.x+30 and brute.position.x <= 698-25-8+0.1,"贴地怪物被推到石柱前，无法穿过掩体")
	_key(KEY_H,false)
	hero.facing = 1
	_key(KEY_H,true)
	await _frames(8)
	_expect(hero.position.x > braced.x+9 and field.water_hint_shown,"背朝来水方向举盾会被冲走，首次受推显示应对提示")
	_key(KEY_H,false)
	_tap(KEY_SPACE)
	await _frames(5)
	var airborne: Vector2 = hero.position
	await _frames(11)
	_expect(hero.elevation > gate.CLEARANCE and hero.position.distance_to(airborne)<1,"C跳到水面以上可避开推力")
	_tap(KEY_M)
	await process_frame
	var left: float = gate.remaining
	await _frames(10)
	_expect(paused and is_equal_approx(left,gate.remaining),"地图暂停冻结泄洪周期")
	_tap(KEY_ESCAPE)
	await process_frame
	for mob in party: mob.receive_vent_hit(mob.hp)
	_expect(gate.phase == gate.Phase.OFF and not gate.is_in_group("monster_hazard_warnings"),"清场立即止水并移除警报")
	route.room = 1
	field._room()
	await _frames(2)
	gate = field.sluice
	party = get_nodes_in_group("fighter_targets")
	var guard = party[4]
	for mob in party: mob.set_physics_process(false)
	hero.position = gate.position+Vector2(0,67)
	guard.position = gate.position
	guard.face = 1
	guard.guard_left = 0.8
	for i in 300:
		await physics_frame
		if gate.phase == gate.Phase.FLOWING: break
	var start: Vector2 = guard.position
	await _frames(12)
	_expect(gate.direction == -1 and gate.phase == gate.Phase.FLOWING and guard.position == start,"石闸泵房自动向左泄洪，正面举盾的盾卫守住位置")
	guard.guard_left = 0
	await _frames(8)
	_expect(guard.position.x < start.x-7,"盾卫放下盾后也受到水流影响")
	for mob in party: mob.receive_vent_hit(mob.hp)
	route.room = 0
	field._room()
	_expect(field.sluice.phase == gate.Phase.OFF and get_nodes_in_group("sluice_wheels").is_empty(),"返回已清房间后水闸保持关闭")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SLUICE] failures=",failures)
	quit(1 if failures else 0)
