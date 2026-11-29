extends "res://_selftest/journey_route.gd"

const Evasion := preload("res://world/trap_evasion.gd")
const Keg := preload("res://world/powder_keg.gd")

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_evasion_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var field = current_scene
	var mobs := get_nodes_in_group("fighter_targets")
	var rogue = mobs[1]
	var caster = mobs[2]
	var charger = mobs[3]
	var keg: Keg
	for cover in get_nodes_in_group("dungeon_cover"):
		if cover is Keg: keg = cover
	for mob in mobs:
		mob.set_physics_process(false)
		mob.position = Vector2(815,320)
	field.player.position = keg.position-Vector2(57,0)
	field.player.facing = 1
	_tap(KEY_J)
	for i in 30:
		await physics_frame
		if keg.burning: break
	var warnings := get_nodes_in_group(Evasion.WARNING_GROUP)
	if not _expect(keg.burning and warnings.size() == 1,"普通攻击点燃的是怪物也能看见的火药桶"):
		quit(1)
		return
	var blast = warnings[0]
	rogue.position = keg.position+Vector2(46,-10)
	caster.position = keg.position+Vector2(-42,7)
	charger.position = keg.position+Vector2(102,12)
	rogue.pace = 4
	caster.receive_hit(1,1,0,false)
	var hurt_hp: int = caster.hp
	charger.aim = Vector2.LEFT
	charger.rush_left = charger.RUSH_TIME
	charger.recovery_left = 1.1
	var start_x: float = charger.position.x
	for mob in [rogue,caster,charger]: mob.set_physics_process(true)
	await _frames(5)
	_expect(not rogue.trap_evasion.refuge.is_finite(),"伏击手有反应时间")
	_expect(charger.position.x < start_x-15 and charger.rush_left > 0,"冲锋兵继续沿已选定的路线突进")
	await _frames(12)
	_expect(rogue.trap_evasion.refuge.is_finite() and not blast.reaches(rogue.trap_evasion.refuge,0),"伏击手选择圈外的落脚点")
	_expect(not caster.trap_evasion.refuge.is_finite(),"受击硬直中的咒师无法脱身")
	await _frames(39)
	_expect(rogue.hp == rogue.max_hp and not blast.reaches(rogue.position,0),"伏击手真实走出爆炸范围并免伤")
	_expect(charger.hp < charger.max_hp and caster.hp < hurt_hp,"冲锋兵撞桶、受控的咒师留在圈内并受到爆破伤害")
	_expect(not blast.is_in_group(Evasion.WARNING_GROUP),"爆炸结算后立即解除桶的警报")
	rogue.position = field.player.position-Vector2(36,0)
	rogue.pace = 0
	await _frames(2)
	_expect(rogue.telegraph > 0,"危险解除后伏击手重新攻击")
	var other_hazards := get_nodes_in_group(Evasion.WARNING_GROUP)
	field._throw_bomb(rogue.position,rogue.position)
	_expect(get_nodes_in_group(Evasion.WARNING_GROUP) == other_hazards,"同伴抛出油弹时不增加逃跑目标")

	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	field = current_scene
	rogue = get_nodes_in_group("fighter_targets")[1]
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
	var vent = field.vent
	rogue.position = vent.position+Vector2(29,3)
	rogue.pace = 5
	field.player.position = vent.position
	await _frames(2)
	_expect(vent.is_in_group(Evasion.WARNING_GROUP),"踩下水道踏板才出现喷口预警")
	rogue.set_physics_process(true)
	await _frames(62)
	_expect(rogue.hp == rogue.max_hp and not vent.contains_feet(rogue.position,0) and not vent.is_in_group(Evasion.WARNING_GROUP),"水道喷发前撤出，喷发后恢复追击")
	field.player.position = vent.position+Vector2(175,0)
	rogue.set_physics_process(false)
	await _frames(230)
	charger = get_nodes_in_group("fighter_targets")[3]
	charger.position = vent.position-Vector2(72,0)
	charger.aim = Vector2.RIGHT
	charger.rush_left = charger.RUSH_TIME
	charger._rush(0.31)
	_expect(vent.state == vent.State.WARNING and absf(charger.position.x-vent.position.x) > vent.PLATE.x,"冲锋兵整步跨过压力板也能触发机关")
	vent.disarm()
	_expect(not vent.is_in_group(Evasion.WARNING_GROUP),"房间解除机关时同步清掉撤离目标")

	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	field = current_scene
	vent = field.vent
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		if mob.flanker: rogue = mob
	for cover in get_nodes_in_group("dungeon_cover"):
		if cover is Keg: keg = cover
	field.player.position = vent.position
	keg.strike(1)
	rogue.position = vent.position.lerp(keg.position,0.54)
	rogue.pace = 5
	rogue.set_physics_process(true)
	await _frames(17)
	var goal: Vector2 = rogue.trap_evasion.refuge
	_expect(goal.is_finite() and not vent.contains_feet(goal,0) and ((goal-keg.position)/Vector2(115,51)).length() > 1,"两处预警重叠时选择同时避开喷口和火药桶的落脚点")
	await _frames(44)
	_expect(rogue.hp == rogue.max_hp,"双重预警的真实结算中伏击手能顺利脱险")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[EVASION] failures=",failures)
	quit(1 if failures else 0)
