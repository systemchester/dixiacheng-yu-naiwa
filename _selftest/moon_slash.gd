extends "res://_selftest/journey_route.gd"

var hero
var foes: Array[Node]

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _room(boss_room := false) -> void:
	for key in held: _key(key,false)
	route.room = route.DUNGEONS[0].boss_room if boss_room else 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	hero.position = hero.floor_bounds.position+Vector2(194,97)
	hero.facing = 1
	foes = get_nodes_in_group("fighter_targets")
	for foe in foes:
		foe.set_physics_process(false)
		foe.position = foe.bounds.end-Vector2(7,7)
		foe.hp = 500
		foe.face = -1
		foe.pace = 10

func _finish() -> void:
	for i in 55:
		await physics_frame
		if hero.action==&"full_moon" and hero.last_frame>=4: break

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("moon_slash_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	await _room()
	var target = foes[0]
	target.position = hero.position+Vector2(64,0)
	var cuts: Array[int] = []
	target.struck.connect(func(n): cuts.append(n))
	_key(KEY_6,true)
	await _frames(60)
	_key(KEY_6,false)
	_expect(cuts==[hero._damage(16,&"moon_slash"),hero._damage(22,&"moon_slash")] and hero.action==&"idle","长按只挥两刀，不会自动追加满月斩")
	_tap(KEY_S)
	_tap(KEY_W)
	_tap(KEY_Z)
	await _frames(3)
	_expect(hero.action==&"idle" and hero.cooldown_left(&"moon_slash")>0,"方向指令与数字键共用冷却")

	for follow in [KEY_6,KEY_F]:
		await _room()
		target = foes[0]
		target.position = hero.position+Vector2(63,0)
		target.set_physics_process(true)
		_tap(KEY_6)
		for i in 34:
			await physics_frame
			if hero.air_contact: break
		_expect(hero.action==&"moon_slash" and target.air_elevation>0,"回挑让实际行动中的怪物短暂离地")
		_key(follow,true)
		if follow==KEY_6:
			await _finish()
			_expect(hero.air_contact and target.air_speed>0,"对同一敌人追加满月斩，接住浮空并再次挑高")
		else:
			for i in 24:
				await physics_frame
				if is_instance_valid(hero.absorb_target): break
			_expect(hero.action==&"soul_hand" and hero.absorb_target==target and target.pull_active,"回挑命中后 F 抓住同一个浮空敌人")
			_key(KEY_F,false)
			await _frames(4)
			_expect(not target.pull_active and target.thrown_body,"松 F 正常抛出被抓住的浮空敌人")

	for follow in [KEY_Z,KEY_F]:
		await _room()
		target = foes[0]
		target.position = hero.position+Vector2(49,0)
		target.set_physics_process(true)
		_tap(KEY_6)
		await _frames(5)
		_tap(KEY_6)
		await _finish()
		if follow==KEY_Z: _key(KEY_H,true)
		_key(follow,true)
		for i in 24:
			await physics_frame
			if hero.has_grab_protection(): break
		if follow==KEY_Z:
			_expect(hero.action==&"wave_grab" and hero.wave_victim==target,"满月斩挑空后可以用 H+Z 接住同一目标")
			_tap(KEY_A)
			for i in 48:
				await physics_frame
				if hero.throw_released: break
			_expect(target.thrown_body and hero.facing==-1,"抓稳后点反方向把目标抛向身后")
		else:
			_expect(hero.action==&"soul_hand" and hero.absorb_target==target,"满月斩挑空后按 F 可抓住同一目标")
		_key(follow,false)
		_key(KEY_H,false)

	await _room()
	var edge_scout = foes[1]
	edge_scout.position = hero.position+Vector2(69,21)
	_key(KEY_H,true)
	_tap(KEY_Z)
	_key(KEY_H,false)
	for i in 15:
		await physics_frame
		if hero.last_frame==1: break
	edge_scout.set_physics_process(true)
	await _frames(10)
	_expect(edge_scout.dodge_rest>0 and not edge_scout.pull_active and edge_scout.hp==500,"斥候在裂波斩外沿看见起手可侧移避抓")

	await _room()
	var front = foes[0]
	var rear = foes[3]
	front.position = hero.position+Vector2(75,0)
	rear.position = hero.position-Vector2(70,0)
	rear.face = 1
	_tap(KEY_J)
	for i in 28:
		await physics_frame
		if hero.cut_connected: break
	_tap(KEY_6)
	await _frames(5)
	_expect(hero.action==&"moon_slash" and hero.cooldown_left(&"moon_slash")>0,"普攻命中可取消进月光斩")
	_key(KEY_A,true)
	_tap(KEY_6)
	_key(KEY_A,false)
	await _finish()
	_expect(hero.action==&"full_moon" and hero.facing==-1 and rear.airborne and rear.hp<500 and front.hp<500,"短按反向追加：前两刀打正面，第三刀回身挑空")
	_tap(KEY_SPACE)
	await _frames(3)
	_tap(KEY_J)
	await _frames(8)
	_expect(hero.action==&"air_cut" and hero.air_contact,"反向满月挑空后可跳取消接空斩")

	await _room()
	var shield = foes[4]
	shield.position = hero.position+Vector2(69,0)
	shield.guard_left = 1
	var shield_hits: Array[bool] = []
	shield.shield_contact.connect(func(broken): shield_hits.append(broken))
	_tap(KEY_S)
	_tap(KEY_W)
	_tap(KEY_Z)
	await _frames(6)
	_expect(hero.action==&"moon_slash" and hero.using_command and shield_hits==[false],"盾面挡住月光首刀，指令起手保持当前朝向")
	_tap(KEY_Z)
	await _finish()
	_expect(shield_hits==[false,true] and hero.air_contact and shield.airborne,"回挑破盾，指令追加 Z 完成满月挑空")

	await _room()
	var scout = foes[1]
	scout.position = hero.position-Vector2(93,18)
	_tap(KEY_6)
	await _frames(5)
	_key(KEY_A,true)
	_tap(KEY_6)
	_key(KEY_A,false)
	for i in 36:
		await physics_frame
		if hero.action==&"full_moon": break
	scout.set_physics_process(true)
	var sidestepped := false
	for i in 29:
		await physics_frame
		if scout.dodge_left>0: sidestepped = true
	_expect(sidestepped and scout.hp==500,"活动的斥候看到回身起手后从刀口侧边撤开")

	await _room()
	var cover = get_nodes_in_group("dungeon_cover")[0]
	cover.position = hero.position+Vector2(54,0)
	cover.hp = 250
	target = foes[0]
	target.position = hero.position+Vector2(104,0)
	_tap(KEY_6)
	await _frames(5)
	_tap(KEY_6)
	await _finish()
	_expect(cover.hp<250 and target.hp==500 and not hero.air_contact,"三刀都由未破的木栅挡住")

	await _room(true)
	var boss = foes.filter(func(foe): return foe.boss).front()
	boss.position = hero.position+Vector2(61,0)
	_tap(KEY_6)
	await _frames(5)
	_tap(KEY_6)
	await _finish()
	_expect(boss.hp<500 and not boss.airborne and not hero.air_contact,"霸体首领承受连击但不授予跳取消")
	_tap(KEY_SPACE)
	await _frames(2)
	_expect(hero.action==&"full_moon","打中霸体时继续完成收招")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[MOON SLASH] failures=",failures)
	quit(1 if failures else 0)
