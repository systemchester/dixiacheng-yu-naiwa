extends "res://_selftest/journey_route.gd"

var field
var hero
var boss
var rogue
var caster

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _knockdown() -> void:
	route.room = route.DUNGEONS[0].boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.boss: boss = mob
		else:
			if mob.flanker: rogue = mob
			if mob.caster: caster = mob
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(12,20)
	# Keep the follow-up projectile and charge lanes clear of the room's supply jar.
	boss.position = boss.bounds.position+Vector2(210,77)
	hero.position = boss.position+Vector2(83,0)
	hero.facing = -1
	boss.pace = 0
	for i in 70:
		await physics_frame
		if hero.action == &"down": break
	_expect(hero.action == &"down" and route.hp < route.MAX_HP,"首领实际重击造成倒地")
	boss.set_physics_process(false)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_rebound_%d.cfg" % OS.get_process_id())
	await _knockdown()
	_key(KEY_V,true)
	for i in 20:
		await physics_frame
		if hero.action == &"rebound": break
	_expect(hero.action == &"rebound" and hero.sprite.animation == &"crouch" and hero.cooldown_left(&"rebound") > 5,"倒地后按 V 进入蹲伏并开始副本冷却")
	var still: Vector2 = hero.position
	_key(KEY_D,true)
	_tap(KEY_J)
	await _frames(20)
	_expect(hero.action == &"rebound" and hero.position == still,"持 V 期间定身防御，不能边蹲伏边出刀")
	_key(KEY_D,false)
	_tap(KEY_M)
	await process_frame
	var timer: float = hero.elapsed
	var cd: float = hero.cooldown_left(&"rebound")
	await _frames(12)
	_expect(paused and timer == hero.elapsed and cd == hero.cooldown_left(&"rebound"),"展开地图时保护和冷却同步冻结")
	_tap(KEY_ESCAPE)
	await process_frame
	var before: int = route.hp
	var evades: Array[bool] = []
	hero.rebound_evaded.connect(func(): evades.append(true))
	# Give the caster a clear shot outside its point-blank retreat radius.
	caster.position = hero.position+Vector2(126,-24)
	caster.pace = 0
	caster.set_physics_process(true)
	rogue.position = hero.position+Vector2(hero.facing*72,0)
	rogue.pace = 0
	rogue.set_physics_process(true)
	var start: Vector2 = rogue.position
	await _frames(34)
	_expect(rogue.telegraph == 0 and rogue.flank_side == -hero.facing and rogue.position.distance_to(start)>10,"伏击手面对受身会横移绕背")
	rogue.set_physics_process(false)
	for i in 30:
		await physics_frame
		if not evades.is_empty(): break
	caster.set_physics_process(false)
	_expect(hero.action == &"rebound" and evades.size() == 1 and route.hp == before,"受身期间真实飞弹命中后出现回避反馈且不掉血")
	_expect(field.grace <= 0 and not field._hurt(still.x+60,false,false) and route.hp == before,"原有受击保护结束后，蹲伏仍能避过后方追击")
	_expect(evades.size() == 1,"同一次受身不重复刷回避字样")
	_key(KEY_V,false)
	_key(KEY_W,true)
	await _frames(4)
	_expect(hero.action == &"run" and hero.position.y < still.y and hero.rebound_exit_left > 0,"松 V 后能带短保护立即换线")
	_key(KEY_W,false)
	_tap(KEY_J)
	await _frames(2)
	_expect(hero.action == &"slash_1" and hero.rebound_exit_left == 0,"起身主动出刀会结束离场保护")
	_expect(field._hurt(hero.position.x-50,true,false),"结束保护后可再次被击倒")
	_tap(KEY_V)
	await _frames(16)
	_expect(hero.action == &"down" and hero.cooldown_left(&"rebound") > 0,"冷却中不能重复受身")
	await _knockdown()
	_key(KEY_V,true)
	await _frames(114)
	_expect(hero.action == &"crouch" and hero.rebound_exit_left == 0 and field._hurt(hero.position.x-40,false,false),"长按超过上限后回到普通蹲姿，可以被击中")
	_key(KEY_V,false)
	_key(KEY_V,true)
	await _knockdown()
	await _frames(26)
	_expect(hero.action != &"rebound" and hero.cooldown_left(&"rebound") == 0,"挨打前已按住 V 不会自动触发")
	_key(KEY_V,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[REBOUND] failures=",failures)
	quit(1 if failures else 0)
