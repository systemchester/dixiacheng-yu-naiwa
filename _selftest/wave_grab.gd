extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _resisted_finish(hero, boss, pillar, behind_cover: bool) -> void:
	hero.cooldowns.clear()
	var at: Vector2 = hero.floor_bounds.position + Vector2(110,73)
	if behind_cover:
		at = pillar.position-Vector2(100,0)
		boss.position = pillar.position+Vector2(35,0)
	else:
		boss.position = at+Vector2(170,0)
	hero.position = at
	boss.opening_left = 0
	boss.airborne = false
	boss.air_elevation = 0
	var hp: int = boss.hp
	_tap(KEY_W)
	_tap(KEY_D)
	_tap(KEY_Z)
	await _frames(3)
	for next in [1,2]:
		_tap(KEY_Z)
		for i in 50:
			await physics_frame
			if hero.rush_cut_stage==next: break
	var before_finisher: int = boss.hp
	for i in 30:
		await physics_frame
		if hero.last_frame>=hero.TRIPLE_CONTACT[2]: break
	_tap(KEY_SPACE)
	await _frames(2)
	_expect(hero.action==&"triple_cut" and hero.rush_cut_stage==2 and not hero.air_contact and hero.elevation==0,"未挑空时C不能取消第三刀后摇")
	if behind_cover:
		_expect(hero.position.x<pillar.position.x-pillar.HALF.x and boss.hp==hp,"三段突进均被石柱挡住，不能隔柱挑空或伤敌")
	else:
		_expect(boss.hp<before_finisher and not boss.airborne,"三段斩末刀对霸体首领只结算伤害")
	await _frames(85)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_wave_%d.cfg" % OS.get_process_id())
	route.dungeon = 0
	route.room = route.DUNGEONS[0].boss_room
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var field = current_scene
	var hero = field.player
	var boss
	var victim
	var scout
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(10,10)
		if mob.boss: boss = mob
		elif mob.flanker: scout = mob
		else: victim = mob
	var at: Vector2 = boss.bounds.position + Vector2(220,74)
	hero.position = at
	hero.facing = 1
	victim.position = at+Vector2(52,0)
	victim.hp = 250
	scout.hp = 500
	_tap(KEY_J)
	for i in 36:
		await physics_frame
		if hero.cut_connected: break
	_expect(hero.action==&"slash_1" and hero.cut_connected,"普攻刀锋确实命中")
	_key(KEY_H,true)
	_tap(KEY_Z)
	await _frames(2)
	_expect(hero.action==&"wave_grab","命中后强制取消普攻接裂波斩")
	_key(KEY_H,false)
	for i in 35:
		await physics_frame
		if hero.wave_victim==victim: break
	_expect(hero.wave_victim==victim and victim.pull_active,"只抓住近身的一个对象")
	var hp_before: int = route.hp
	var hits_before: int = route.hits_taken
	_expect(not field._hurt(at.x-20,true,true) and hero.action==&"wave_grab" and route.hp==hp_before and route.hits_taken==hits_before,"裂波斩抓稳时避开身后重击并继续施放")
	_expect(not field._hurt(at.x-20,false,false,Callable(),false) and field.grace<=0,"连续受到不可格挡攻击时免伤，不消耗挨打保护时间")
	scout.pincer_rest = 0
	scout.position = at+Vector2(125,9)
	var start_lane: float = scout.position.y
	scout.set_physics_process(true)
	await _frames(6)
	_expect(not scout.pincer_path.is_empty() and absf(scout.position.y-start_lane)>1,"同伴被抓后侧击怪离开正面波轮范围绕背")
	scout.set_physics_process(false)
	var before_pulses: int = victim.hp
	await _frames(90)
	_expect(victim.hp < before_pulses-17 and not victim.pull_active and victim.thrown_body,"两次波动切割与终结抛投生效")
	hero.cooldowns.clear()
	victim.position = boss.bounds.end
	boss.position = at+Vector2(48,0)
	_key(KEY_H,true)
	_tap(KEY_Z)
	await _frames(19)
	_expect(hero.action==&"wave_grab" and hero.wave_victim==null and not boss.pull_active,"霸体首领面前抓空")
	field.grace = 0
	_expect(field._hurt(at.x+15,true,true) and hero.action==&"down","抓空露出可被击倒的破绽")
	_key(KEY_H,false)
	hero.rise_after_revive()
	hero.cooldowns.clear()
	boss.expose_opening()
	_key(KEY_H,true)
	_tap(KEY_Z)
	await _frames(24)
	_expect(hero.wave_victim==boss and boss.pull_active,"首领露出破绽时可以抓取")
	_key(KEY_H,false)
	await _frames(80)
	_expect(not boss.pull_active and hero.wave_victim==null,"首领在终结段释放")
	hero.position = at
	_key(KEY_D,true)
	_key(KEY_SHIFT,true)
	await _frames(2)
	_tap(KEY_1)
	await _frames(4)
	_expect(hero.action==&"triple_cut" and hero.rush_cut_stage==0 and hero.position.x>at.x,"横向疾跑点 1 发动三段斩并向前突进")
	_key(KEY_D,false)
	_key(KEY_A,true)
	_tap(KEY_1)
	_key(KEY_A,false)
	for i in 35:
		await physics_frame
		if hero.rush_cut_stage==1: break
	_expect(hero.action==&"triple_cut" and hero.rush_cut_stage==1 and hero.facing==-1,"反方向与续段一起点按，松开方向后第二段仍会折返")
	var front_target = scout
	front_target.position = hero.position-Vector2(160,0)
	front_target.hp = 240
	front_target.combo_hits = 0
	front_target.armor_left = 0
	_tap(KEY_1)
	for i in 65:
		await physics_frame
		if hero.rush_cut_stage==2 and hero.last_frame>=3: break
	_expect(hero.rush_cut_stage==2 and front_target.airborne and front_target.hp<240,"第三段命中并将敌人挑起")
	var wait_left: float = hero.cooldown_left(&"triple_cut")
	_key(KEY_SHIFT,false)
	_tap(KEY_SPACE)
	await _frames(3)
	_expect(hero.action==&"jump" and hero.elevation>0,"第三段确实挑空后可以立刻跳取消")
	var launched_hp: int = front_target.hp
	_tap(KEY_J)
	await _frames(20)
	_expect(front_target.hp<launched_hp,"追跳接 J 的空斩实际命中原目标")
	await _frames(70)
	_expect(hero.action==&"idle" and wait_left>0 and wait_left<4,"整套只在首段消耗冷却")
	_tap(KEY_1)
	await _frames(3)
	_expect(hero.action==&"overhead","站立时 1 仍然发动下斩")
	await _frames(70)
	hero.position = at
	hero.facing = 1
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(12,12)
	_tap(KEY_J)
	await _frames(5)
	_tap(KEY_Z)
	await _frames(2)
	_expect(hero.action==&"slash_1" and not hero.cut_connected,"空挥时不能提前强制上挑")
	await _frames(75)
	hero.cooldowns.clear()
	front_target.position = hero.position + Vector2(62,0)
	front_target.hp = 1
	_tap(KEY_J)
	for i in 30:
		await physics_frame
		if hero.cut_connected: break
	_tap(KEY_Z)
	await _frames(2)
	_expect(hero.action==&"rise" and not front_target.is_in_group("fighter_targets"),"击杀也能确认命中并取消接上挑")
	await _frames(80)
	var pillar = get_nodes_in_group("dungeon_cover")[0]
	for cover_first in [false,true]:
		await _resisted_finish(hero,boss,pillar,cover_first)
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	victim = get_first_node_in_group("fighter_targets")
	hero.position = hero.floor_bounds.position+Vector2(194,97)
	hero.facing = 1
	for mob in get_nodes_in_group("fighter_targets"):
		mob.position = mob.bounds.end-Vector2(12,12)
		mob.set_physics_process(false)
	victim.position = hero.position+Vector2(57,0)
	victim.pace = 10
	victim.hp = 500
	victim.set_physics_process(true)
	_tap(KEY_Z)
	for i in 32:
		await physics_frame
		if hero.air_contact: break
	_key(KEY_H,true)
	_tap(KEY_Z)
	for i in 15:
		await physics_frame
		if hero.wave_victim==victim: break
	_expect(hero.wave_victim==victim and victim.pull_active,"上挑命中后 H+Z 取消收招，裂波斩接住同一个浮空目标")
	_key(KEY_H,false)
	_tap(KEY_A)
	for i in 60:
		await physics_frame
		if victim.thrown_body: break
	_expect(victim.thrown_body and hero.facing==-1,"接住后点 A 将目标抛向背后")
	unload_current_scene()
	await process_frame
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[WAVE GRAB] failures=",failures)
	quit(1 if failures else 0)
