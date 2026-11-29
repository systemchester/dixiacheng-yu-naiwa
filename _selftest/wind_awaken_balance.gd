extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	seed(1903)
	route.dungeon = 8
	route.room = 0
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[8].scene)
	await scene_changed
	var field = current_scene
	var knight = get_nodes_in_group("fighter_targets")[0]
	var hero = field.player
	hero.position = hero.floor_bounds.get_center()
	field.grace = 100.0
	for frame in 1200:
		await physics_frame
		if knight.veil_left > 0.0: break
	var start: Vector2 = knight.position
	var ticks := 0
	var concealed := true
	while knight.veil_left > 0.0 and ticks < 120:
		concealed = concealed and not knight.art.visible and not knight.shadow.visible and not knight._can_wind_up() and knight.telegraph <= 0
		ticks += 1
		await physics_frame
	_expect(concealed and ticks >= 71 and ticks <= 103,"风骑士隐身 %d 帧，期间无起手或影子" % ticks)
	_expect(knight.position.distance_to(start)>40 and knight.art.visible and knight.shadow.visible,"绕位后显形")
	for frame in 24:
		await physics_frame
		if knight.telegraph>0:
			_expect(false,"显形后应留有反应时间")
			break
	for frame in 1200:
		await physics_frame
		if knight.veil_left>0: break
	_expect(knight.veil_left>0,"风骑士再次隐身")
	knight._damage(knight.max_hp)
	_expect(knight.art.visible and knight.dead,"隐身期间被击杀能显示死亡动作")

	route.dungeon = 0
	route.room = route.DUNGEONS[0].boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	hero.position = hero.floor_bounds.get_center()
	hero.facing = 1
	field.grace = 100.0
	var boss
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.set_physics_process(false)
		if enemy.boss: boss = enemy
	if not _expect(is_instance_valid(boss),"场景中有真实首领"):
		quit(1)
		return
	var center: Vector2 = hero.position + Vector2(198,-46)
	boss.position = center
	var mob = field._spawn(center,8,false)
	var weak = field._spawn(center,12,false)
	mob.set_physics_process(false)
	weak.set_physics_process(false)
	weak.hp = 1
	var finished := [false]
	weak.fallen.connect(func(): finished[0] = true)
	var mob_hp: int = mob.hp
	var boss_hp: int = boss.hp
	_tap(KEY_T)
	for frame in 240:
		await physics_frame
		if hero.awaken_ready_left>0 and hero.action==&"idle": break
	_tap(KEY_T)
	for frame in 180:
		await physics_frame
		if hero.awaken_tick_left>0: break
	var mob_impact: int = mob.hp
	var boss_impact: int = boss.hp
	_expect(mob_impact < mob_hp and boss_impact < boss_hp and finished[0],"觉醒首击命中满血敌人并收掉残血目标")
	for frame in 350:
		await physics_frame
		if hero.awaken_tick_left==0: break
	_expect(mob.hp < mob_impact and mob.hp >= ceili(mob_hp*0.24),"普通怪生命 %d → %d → %d" % [mob_hp,mob_impact,mob.hp])
	_expect(boss.hp < boss_impact and boss.hp >= ceili(boss_hp*0.68),"首领生命 %d → %d → %d" % [boss_hp,boss_impact,boss.hp])
	quit(int(failures>0))
