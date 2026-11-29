extends "res://_selftest/journey_route.gd"

var field
var hero
var caller
var first

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup(index: int) -> void:
	route.room = 1 if index == 0 else 2
	change_scene_to_file(route.DUNGEONS[index].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	caller = field.sentry
	first = null
	for mob in get_nodes_in_group("fighter_targets"):
		if mob == caller: continue
		mob.set_physics_process(false)
		if first == null and not mob.has_method("can_screen"): first = mob
	caller.pace = 4
	_expect(caller.title == "鸣锣哨兵" and field.gong.hp == 30 and not field.gong.alert,"进房时哨兵就位，铜锣保持安静")

func _casualty() -> void:
	first.hp = 5
	first.position = hero.position+Vector2(72,0)
	hero.facing = 1
	_tap(KEY_J)
	for i in 36:
		await physics_frame
		if first.dead: break
	_expect(first.dead,"实按 J 击倒首名守军")

func _windup() -> bool:
	for i in 480:
		if caller.call_state == caller.Call.RAISING: return true
		await physics_frame
	return false

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_watch_%d.cfg" % OS.get_process_id())
	await _setup(0)
	var party := get_nodes_in_group("fighter_targets")
	await _casualty()
	_expect(caller.tell_text() == "奔向警锣" and field.gong.alert,"队友倒下后转身报警")
	_expect(await _windup(),"从原生阵位实际跑到警锣旁举槌")
	_tap(KEY_M)
	await _frames(37)
	_expect(paused and not field.gong.rang,"查看地图期间暂停警报倒计时")
	_tap(KEY_M)
	await _frames(40)
	var reserves: Array[Node] = []
	for mob in get_nodes_in_group("fighter_targets"):
		if not mob in party: reserves.append(mob)
	_expect(reserves.size() == 2 and field.gong.rang and field.living == party.size()+1 and field.exits[0].locked,"警锣一次召来两名可战斗援军并计入封门人数")
	for mob in reserves:
		_expect(mob.position.distance_to(hero.position)>115 and mob.hp > 0,"援兵从玩家远侧入场")
	for mob in get_nodes_in_group("fighter_targets"):
		if mob not in reserves: mob.receive_hit(1000,1,0,false)
	_expect(field.living == 2 and field.exits[0].locked,"只剩援兵时仍要清场")
	for mob in reserves: mob.receive_hit(1000,1,0,false)
	_expect(field.living == 0 and not field.exits[0].locked and route.kills == party.size()+2,"援兵全部倒下后开门，击杀只登记一次")
	await _setup(2)
	await _casualty()
	_expect(await _windup(),"回声拱廊的哨兵也能抵达铜锣")
	hero.position = caller.position+Vector2(-caller.face*60,0)
	hero.facing = caller.face
	_tap(KEY_J)
	await _frames(95)
	_expect(caller.call_state == caller.Call.SPENT and not field.gong.rang and field.living == 3,"举槌时从身后按 J 打断，本房不再报警")
	await _setup(0)
	var initial_defenders: int = field.living
	caller.set_physics_process(false)
	hero.position = field.gong.position-Vector2(80,0)
	hero.facing = 1
	for i in 3:
		_tap(KEY_J)
		await _frames(50)
	_expect(not is_instance_valid(field.gong) and field.broken_cover.has(Vector2i(1,4)),"可提前用普通攻击拆锣")
	hero.position = hero.floor_bounds.position+Vector2(105,67)
	caller.set_physics_process(true)
	await _casualty()
	await _frames(120)
	_expect(caller.call_state == caller.Call.SPENT and field.living == initial_defenders - 1,"警锣被毁后哨兵进行常规战斗")
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_hit(1000,1,0,false)
	route.room = 0
	field._room()
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_hit(1000,1,0,false)
	route.room = 1
	field._room()
	_expect(not is_instance_valid(field.gong) and field.living == 0 and not field.exits[0].locked,"返回已清房间保留已毁警锣与开门状态")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[WATCH GONG] failures=",failures)
	quit(1 if failures else 0)
