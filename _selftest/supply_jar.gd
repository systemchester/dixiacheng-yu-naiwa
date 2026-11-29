extends "res://_selftest/journey_route.gd"

var field
var jar
var hero
var foe

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup(dungeon := 0) -> void:
	for key in held.keys(): _key(key,false)
	route.room = 2 if dungeon==0 else 1
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[dungeon].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	jar = field.supply_jar
	var mobs := get_nodes_in_group("fighter_targets")
	foe = mobs[0]
	for mob in mobs:
		mob.set_physics_process(false)
		mob.position = hero.floor_bounds.end-Vector2(23,19)
	hero.position = jar.position-Vector2(53,0)
	hero.facing = 1
	foe.position = jar.position+Vector2(84,0)
	foe.pace = 0
	await _frames(2)

func _race() -> void:
	foe.receive_vent_hit(ceili(foe.max_hp*0.6))
	foe.set_physics_process(true)
	for i in 90:
		await physics_frame
		if foe.supply_swing: break
	_expect(foe.supply_swing and foe.tell_text()=="砸罐","受伤近战怪自行靠近并预告砸罐")

func _cross(target: int) -> void:
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
	for gate in field.exits:
		if gate.room_target==target:
			hero.position = gate.position
			field._physics_process(0)
			break
	await _frames(2)
	_expect(route.room==target,"经过已解封出口")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_supply_%d.cfg"%OS.get_process_id())
	await _setup(2)
	_expect(jar.is_in_group("dungeon_cover") and foe.supply==jar,"水道实体补给罐及守卫已接入")
	foe.set_physics_process(true)
	await _frames(20)
	_expect(not foe.seeking_supply and jar.hp>0,"健康守卫继续战斗")
	foe.set_physics_process(false)
	_tap(KEY_J)
	await _frames(45)
	_expect(jar.state==jar.State.OPEN and not jar.is_in_group("dungeon_cover") and jar.collision_layer==0,"实按 J 打碎罐子，掉药并让出通路")
	_key(KEY_D,true)
	await _frames(12)
	_key(KEY_D,false)
	_expect(is_instance_valid(jar) and jar.state==jar.State.OPEN,"满血经过时保留补给")
	route.hp -= 6
	await _frames(3)
	_expect(route.hp==route.MAX_HP and field.supply_states[1]==field.SupplyJar.State.EMPTY and field.hud.hp_value==route.hp,"玩家拾取并按缺失生命封顶")
	await _cross(0)
	await _cross(1)
	_expect(not is_instance_valid(field.supply_jar),"原路返回不能反复刷药")
	await _setup()
	await _race()
	var hp_before: int = foe.hp
	await _frames(100)
	_expect(foe.hp==hp_before+18 and field.supply_states[2]==field.SupplyJar.State.EMPTY and route.hp==route.MAX_HP,"怪物自行砸罐并拾取，只给自己回血")
	route.difficulty = 2
	await _setup()
	await _race()
	hero.position = foe.position+Vector2(50,-20)
	hero.facing = -1
	_tap(KEY_J)
	await _frames(11)
	_expect(foe.hp>0 and foe.hp<foe.max_hp*0.4 and not foe.supply_swing and jar.state==field.SupplyJar.State.SEALED,"抢攻能打断砸罐")
	route.difficulty = 0
	await _setup()
	route.hp -= 27
	await _race()
	_tap(KEY_J)
	await _frames(16)
	_key(KEY_D,true)
	await _frames(21)
	_key(KEY_D,false)
	await _frames(12)
	_expect(route.hp==route.MAX_HP-9 and field.supply_states[2]==field.SupplyJar.State.EMPTY,"实按 J 和 D 能在怪物面前抢药")
	await _setup()
	_tap(KEY_J)
	await _frames(35)
	await _cross(1)
	await _cross(2)
	_expect(field.supply_jar.state==field.SupplyJar.State.OPEN,"未拾取的药在重返房间后仍在地上")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SUPPLY] failures=",failures)
	quit(1 if failures else 0)
