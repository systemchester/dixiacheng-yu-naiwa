extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")
var hero
var mob
var fence

func _setup(index: int, room := 0) -> void:
	route.room = room
	change_scene_to_file(route.DUNGEONS[index].scene)
	await scene_changed
	hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	mob = party[0]
	for other in party:
		other.set_physics_process(false)
		other.position = other.bounds.end-Vector2(15,23)
		if other.boss: mob = other
	fence = get_nodes_in_group("dungeon_cover")[0]

func _combo(dual: bool) -> void:
	var sequence: Array = hero.DUAL_CUTS if dual else hero.CUTS
	for action in sequence:
		_tap(KEY_J)
		for frame in 100:
			await physics_frame
			if hero.action == action: break
		if not _expect(hero.action == action,"按 J 衔接至 "+String(action)): return

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_finisher_%d.cfg" % OS.get_process_id())
	for dual in [false,true]:
		await _setup(0,7) # 雷杉栈道首个敌人是普通步兵，营地首个敌人是投弹手。
		mob.max_hp = 120
		mob.hp = 120
		# 保留物理时钟，否则前两刀的脱身计数会被冻结到收招。
		mob.set_physics_process(true)
		mob.speed = 0
		mob.pace = 10
		mob.position = fence.position-Vector2(80,0)
		hero.position = mob.position-Vector2(138,0)
		hero.facing = 1
		if dual: hero.buff_left = 12
		var start: Vector2 = mob.position
		var impacts: Array[int] = []
		mob.slammed.connect(func(_dir,damage): impacts.append(damage))
		await _combo(dual)
		_expect(mob.position.is_equal_approx(start) and impacts.is_empty(),"收招命中前普通连段维持站位")
		for frame in 90:
			await physics_frame
			if not impacts.is_empty(): break
		_expect(impacts == [8] and mob.position.x > start.x+25 and mob.position.x < fence.position.x-fence.HALF.x,"收招真正推开怪物，撞栅只结算一次 8 点伤害")
		_expect(fence.hp < 30 and mob.knockback_speed == 0,"栅栏也承伤，怪物停在栅栏前")
	await _setup(1)
	var cart = current_scene.cart
	var cart_start: float = cart.position.x
	mob.position = cart.position+Vector2(73,0)
	hero.position = mob.position+Vector2(138,0)
	var killed: int = route.kills
	mob.hp = 1
	Combat.strike(self,hero.position,-1,144,0,20,0,false,true)
	for frame in 40: await physics_frame
	_expect(route.kills == killed+1 and cart.position.x < cart_start-10,"向左收招击杀后余势仍能推车，击杀只记一次")
	await _setup(0)
	var stone = get_nodes_in_group("dungeon_cover")[1]
	mob.position = stone.position-Vector2(83,0)
	var stone_health: int = stone.hp
	mob.knock_back(1)
	mob._slide_back(0.4)
	_expect(mob.hp == mob.max_hp-8 and stone.hp == stone_health and mob.position.x < stone.position.x-stone.HALF.x,"石柱吸收冲击且不会被大步长穿透")
	mob.position = Vector2(470,318)
	var open_start: float = mob.position.x
	mob.knock_back(1)
	mob._slide_back(0.4)
	_expect(mob.position.x-open_start > 60 and mob.position.x-open_start < 70 and mob.knockback_speed == 0,"空地上滑行一个身位后自然减速停下")
	for guard in get_nodes_in_group("fighter_targets"):
		if not guard.has_signal("shield_contact"): continue
		guard.position = Vector2(472,397)
		guard.guard_left = 0.8
		guard.face = -1
		Combat.strike(self,guard.position-Vector2(70,0),1,120,0,20,0,false,true)
		_expect(guard.hp == guard.max_hp and guard.knockback_speed == 0,"未破盾的收招不推走盾卫")
	await _setup(0,route.DUNGEONS[0].boss_room)
	mob.position = mob.bounds.get_center()
	hero.position = mob.position-Vector2(70,0)
	Combat.strike(self,hero.position,1,145,0,18,0,false,true)
	_expect(mob.hp < mob.max_hp and mob.knockback_speed == 0,"首领受到刀伤但能稳住位置")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[FINISHER] failures=",failures)
	quit(1 if failures else 0)
