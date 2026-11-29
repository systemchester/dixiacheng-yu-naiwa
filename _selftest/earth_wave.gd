extends "res://_selftest/journey_route.gd"

var hero
var party: Array[Node]

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _room(boss_room := false) -> void:
	route.room = route.DUNGEONS[0].boss_room if boss_room else 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	hero.position = hero.floor_bounds.position+Vector2(85,94)
	hero.facing = 1
	party = get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(8,8)
		mob.face = -1
		mob.hp = 500
		mob.pace = 10

func _wave() -> Node2D:
	for i in 32:
		await physics_frame
		var wave := get_first_node_in_group("earth_waves")
		if wave: return wave
	return null

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("earth_wave_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	await _room()
	var near = party[0]
	var far = party[1]
	near.position = hero.position+Vector2(83,0)
	far.position = hero.position+Vector2(216,0)
	party[2].position = hero.position+Vector2(142,36)
	party[3].position = hero.position+Vector2(125,0)
	party[3].air_elevation = 64
	var contacts: Array[int] = []
	near.struck.connect(func(_d): contacts.append(0))
	far.struck.connect(func(_d): contacts.append(1))
	_tap(KEY_J)
	for i in 24:
		await physics_frame
		if hero.cut_connected: break
	_tap(KEY_5)
	var wave := await _wave()
	_expect(hero.action==&"earth_wave" and is_instance_valid(wave) and contacts==[0],"普攻命中后按 5，刀落地时才发出地波")
	for i in 64:
		await physics_frame
		if contacts.size()>=2: break
	_expect(contacts==[0,0] and near.knockback_speed>0 and far.hp==500,"近敌先被击退，远敌要等波前抵达才受伤")
	await _frames(64)
	_expect(contacts==[0,0,1] and far.hp<500 and not is_instance_valid(wave),"同一地波贯穿多名目标，每人只中一次并在射程末端消散")
	_expect(party[2].hp==500 and party[3].hp<500,"普通挥斩可触及低空目标，错线的敌人安全")

	await _room()
	hero.position.x += 280
	hero.facing = -1
	var high = party[3]
	high.position = hero.position-Vector2(75,0)
	high.air_elevation = 64
	var shield = party[4]
	shield.position = hero.position-Vector2(150,0)
	shield.face = 1
	shield.guard_left = 1.0
	near = party[0]
	near.position = hero.position-Vector2(201,0)
	var blocks: Array[bool] = []
	shield.shield_contact.connect(func(broken): blocks.append(broken))
	_tap(KEY_S)
	_tap(KEY_S)
	_tap(KEY_Z)
	wave = await _wave()
	_expect(is_instance_valid(wave) and wave.facing==-1 and hero.using_command,"双下加 Z 沿当前朝向出波")
	await _frames(68)
	_expect(high.hp==500 and blocks==[false] and near.hp==500,"地波从高处目标脚下经过，在盾面消散并保护后排")
	_tap(KEY_5)
	await _frames(5)
	_expect(hero.action==&"idle" and hero.cooldown_left(&"earth_wave")>0,"指令和快捷键共用冷却")

	await _room()
	var cover = get_nodes_in_group("dungeon_cover")[0]
	cover.position = hero.position+Vector2(129,0)
	cover.hp = 1
	near = party[0]
	near.position = cover.position+Vector2(44,0)
	_tap(KEY_5)
	await _frames(93)
	_expect((not is_instance_valid(cover) or cover.hp<=0) and near.hp==500,"地波打碎木栅，该道波停在木栅处")

	await _room()
	var scout = party[1]
	scout.position = hero.position+Vector2(158,0)
	_tap(KEY_5)
	wave = await _wave()
	scout.set_physics_process(true)
	var evaded := false
	for i in 56:
		await physics_frame
		if scout.dodge_left>0: evaded = true
	_expect(evaded and scout.hp==500,"斥候看到飞来的地波后横向让开")

	await _room()
	_tap(KEY_5)
	await _frames(2)
	hero.take_hit(hero.position.x+45)
	await _frames(30)
	_expect(get_nodes_in_group("earth_waves").is_empty(),"刀落地前被打断会取消地波")
	hero.cooldowns.clear()
	near = party[0]
	near.position = hero.position+Vector2(140,0)
	_tap(KEY_5)
	wave = await _wave()
	hero.take_hit(hero.position.x+45)
	await _frames(30)
	_expect(near.hp<500,"地波离手后施法者受击，已挥出的波仍会命中")
	current_scene._room()
	await _frames(2)
	_expect(not is_instance_valid(wave),"切换房间清除仍在飞行的地波")

	await _room(true)
	var boss = party.filter(func(mob): return mob.boss).front()
	boss.position = hero.position+Vector2(92,0)
	var start: Vector2 = boss.position
	_tap(KEY_5)
	await _frames(80)
	_expect(boss.hp<500 and boss.knockback_speed==0 and boss.position==start,"霸体首领受伤并站稳")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[EARTH WAVE] failures=",failures)
	quit(1 if failures else 0)
