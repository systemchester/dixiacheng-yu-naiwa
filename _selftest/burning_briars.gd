extends "res://_selftest/journey_route.gd"

const Briars := preload("res://world/brambles.gd")
var field
var hero
var patch: Briars
var mobs: Array[Node]

func _enter(dungeon: int, room: int) -> void:
	route.room = room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[dungeon].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	patch = field.briars
	mobs = get_nodes_in_group("fighter_targets")
	for mob in mobs:
		mob.set_physics_process(false)
		mob.position = hero.floor_bounds.end-Vector2(9,9)

func _forest() -> void:
	await _enter(0,0)
	var bomber = mobs[0]
	var rogue = mobs[1]
	var brute = mobs[3]
	hero.position = patch.position-Vector2(45,0)
	bomber.position = patch.position+Vector2(156,-49)
	bomber.pace = 0
	bomber.set_physics_process(true)
	rogue.position = patch.position+Vector2(15,0)
	brute.position = patch.position+Vector2(36,2)
	for i in 55:
		await physics_frame
		if not get_nodes_in_group("incoming_oil_bombs").is_empty(): break
	bomber.set_physics_process(false)
	_key(KEY_W,true)
	for i in 40: await physics_frame
	_key(KEY_W,false)
	for i in 35:
		await physics_frame
		if patch.state == Briars.State.SMOLDER: break
	_expect(patch.state == Briars.State.SMOLDER and route.hp == route.MAX_HP and brute.hp == brute.max_hp,"引诱投手向荆棘抛油弹，离开落点免伤，火势有预警")
	rogue.pace = 4
	rogue.set_physics_process(true)
	for i in 56: await physics_frame
	_expect(patch.pulses == 1 and rogue.trap_evasion.refuge.is_finite() and rogue.hp == rogue.max_hp and brute.hp < brute.max_hp,"伏击手躲开火场，滞留的重甲怪受到第一轮灼烧")
	var after: int = brute.hp
	hero.position = patch.position
	for i in 83: await physics_frame
	_expect(brute.hp == after-ceili(brute.max_hp*0.12) and route.hp < route.MAX_HP and patch.state == Briars.State.ASH,"第二轮灼烧同时伤到怪物和站在火里的玩家")
	_expect(Briars.speed_factor(self,patch.position) == 1.0 and not patch.is_in_group(patch.Evasion.WARNING_GROUP),"烧尽后可全速穿过灰烬，怪物不再绕行")
	for mob in mobs: mob.receive_vent_hit(mob.hp)
	route.room = 3
	field._room()
	route.room = 0
	field._room()
	_expect(field.briars.state == Briars.State.ASH and field.living == 0,"副本内折返仍是灰烬")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_briars_%d.cfg" % OS.get_process_id())
	await _forest()
	await _enter(0,1)
	hero.position = patch.position-Vector2(225,-30)
	hero.facing = 1
	_tap(KEY_R)
	for i in 150:
		await physics_frame
		if patch.state == Briars.State.SMOLDER: break
	_expect(patch.state == Briars.State.SMOLDER,"实按 R 的落地熔岩可引燃另一房间的荆棘")
	hero.position = patch.position
	hero.set_physics_process(false)
	hero.elevation = 65
	for i in 58: await physics_frame
	_expect(patch.pulses == 1 and route.hp == route.MAX_HP,"空中超过火苗高度可躲过灼烧")
	await _enter(2,4)
	var gate = field.sluice
	hero.position = gate.wheel_feet()-Vector2(51,0)
	hero.facing = 1
	for i in 42: await physics_frame
	_tap(KEY_J)
	for i in 36:
		await physics_frame
		if gate.phase == gate.Phase.RISING: break
	_expect(gate.phase == gate.Phase.RISING,"实际按 J 转动手轮开始蓄水")
	for i in 15: await physics_frame
	field._ignite_briars(patch.position,Vector2(25,10))
	_expect(patch.state == Briars.State.SMOLDER,"泵闸蓄水时荆棘仍可引燃")
	for i in 45: await physics_frame
	_expect(gate.phase == gate.Phase.FLOWING and patch.state == Briars.State.ASH and patch.pulses == 0,"开闸水流扑灭相交的火场，灼烧不会结算")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BRIARS] failures=",failures)
	quit(1 if failures else 0)
