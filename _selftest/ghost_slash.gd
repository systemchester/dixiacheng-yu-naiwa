extends "res://_selftest/journey_route.gd"

var hero
var target
var shield
var fence

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup(room := 0) -> void:
	for key in held.keys(): _key(key,false)
	route.room = room
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	hero.position = hero.floor_bounds.position+Vector2(75,65)
	hero.facing = 1
	var party := get_nodes_in_group("fighter_targets")
	target = party[0]
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(12,12)
		mob.face = -1
		if mob.has_signal("shield_contact"): shield = mob
	fence = get_nodes_in_group("dungeon_cover")[0]
	target.position = hero.position+Vector2(85,0)
	target.hp = 400

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("ghost_slash_%d.cfg"%OS.get_process_id())
	var damages: Array[int] = []
	for duration in [0,20,44]:
		await _setup()
		var hits: Array[int] = []
		target.struck.connect(func(amount): hits.append(amount))
		_key(KEY_4,true)
		await _frames(duration)
		_expect(hits.is_empty(),"刀蓄在手里时不提前结算伤害")
		_key(KEY_4,false)
		await _frames(26)
		_expect(hits.size()==1 and target.airborne==(duration==44),"每次出刀只命中一次，仅蓄满挑空")
		if not hits.is_empty(): damages.append(hits[0])
	_expect(damages.size()==3 and damages[0]<damages[1] and damages[1]<damages[2],"点按、部分蓄力和满蓄三档实测伤害逐次上升")

	await _setup()
	target.position = hero.position+Vector2(174,0)
	_tap(KEY_4)
	await _frames(30)
	_expect(target.hp==400,"短按的刀锋够不到远端")
	await _frames(30)  # 新出刀段 8帧@10fps≈0.8s，等动作回 idle 再测后续搓招
	_tap(KEY_W)
	_tap(KEY_W)
	_tap(KEY_Z)
	await _frames(4)
	_expect(hero.action==&"idle" and hero.cooldown_left(&"ghost_slash")>0,"指令和数字键共用副本冷却")
	hero.cooldowns.clear()
	_tap(KEY_W)
	_tap(KEY_W)
	_key(KEY_Z,true)
	await _frames(48)
	_expect(hero.action==&"ghost_slash" and hero.using_command and hero.ghost_release_at<0 and target.hp==400,"双上指令用 Z 保持满蓄")
	await _frames(65)
	await _frames(30)  # 自动出刀后动作需 0.8s 才回 idle
	_expect(hero.action==&"idle" and target.hp<400 and target.airborne,"持续按住也会自动出刀并够到远端")

	await _setup()
	shield.position = hero.position+Vector2(76,0)
	shield.guard_left = 0.8
	var shield_hp: int = shield.hp
	_tap(KEY_4)
	await _frames(32)
	_expect(shield.hp==shield_hp and target.hp==400,"短按鬼斩被正面盾牌挡住")
	await _frames(30)  # 短按出刀段 0.8s 走完才回 idle，否则进不了下一次满蓄
	hero.cooldowns.clear()
	_key(KEY_4,true)
	await _frames(45)
	_key(KEY_4,false)
	for i in 60:  # 命中推迟到 swing 0.2s，放宽等待窗口
		await physics_frame
		if hero.air_contact: break
	_expect(shield.hp<shield_hp and shield.guard_left==0 and shield.airborne,"蓄满斩击破盾并挑空")
	_tap(KEY_SPACE)
	await _frames(3)
	_expect(hero.action==&"jump" and hero.elevation>0,"确认挑空后空格可追跳")

	await _setup()
	hero.position = fence.position-Vector2(67,0)
	target.position = fence.position+Vector2(45,0)
	_key(KEY_4,true)
	await _frames(44)
	_key(KEY_4,false)
	await _frames(20)
	_expect(target.hp==400 and not target.airborne and not hero.air_contact,"满蓄也不能穿过木栅伤到后排")

	await _setup()
	_tap(KEY_J)
	for i in 35:
		await physics_frame
		if hero.cut_connected: break
	_key(KEY_4,true)
	await _frames(15)
	_expect(hero.action==&"ghost_slash" and is_instance_valid(hero.ghost_blade),"普攻命中后可以取消进鬼斩，蓄力特效出现")
	var before: int = target.hp
	_expect(current_scene._hurt(hero.position.x-30,true,true) and hero.action==&"down","蓄力中受重击会倒地")
	_key(KEY_4,false)
	await _frames(50)
	_expect(target.hp==before and not is_instance_valid(hero.ghost_blade),"受击打断后不会残留刀光或补发伤害")
	await _setup(route.DUNGEONS[0].boss_room)
	var boss = get_nodes_in_group("fighter_targets").filter(func(mob): return mob.boss).front()
	boss.position = hero.position+Vector2(83,0)
	target.position = hero.position+Vector2(65,46)
	var boss_hp: int = boss.hp
	_key(KEY_4,true)
	await _frames(44)
	_key(KEY_4,false)
	await _frames(24)  # 命中推迟到 swing 0.2s，给足出刀命中窗口
	_tap(KEY_SPACE)
	await _frames(2)
	_expect(boss.hp<boss_hp and not boss.airborne and not hero.air_contact and hero.action==&"ghost_slash","满蓄命中霸体首领造成伤害，不触发挑空追跳")
	_expect(target.hp==400,"错开刀路的怪物不受鬼斩伤害")
	unload_current_scene()
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[GHOST SLASH] failures=",failures)
	quit(1 if failures else 0)
