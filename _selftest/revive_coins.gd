extends "res://_selftest/journey_route.gd"

func _wait_for_offer(panel: Control) -> bool:
	var deadline := Time.get_ticks_msec()+4500
	while not panel.visible and Time.get_ticks_msec()<deadline:
		await process_frame
	return _expect(panel.visible and paused,"三秒保护期后显示复活选择")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	var path := OS.get_temp_dir().path_join("revive_test_%d.cfg" % OS.get_process_id())
	route.records_path = path
	route.records = ConfigFile.new()
	route.records.set_value("wallet","gold",12)
	route.records.save(path)
	route.records.load(path)
	_expect(route.revive_coins == 3,"已有存档获得初始复活币")
	route.start(4)
	if not await _scene(route.DUNGEONS[4].scene): quit(1); return
	var field = current_scene
	var hero = field.player
	var enemy = get_nodes_in_group("fighter_targets")[0]
	var enemy_hp: int = enemy.hp
	var where: Vector2 = hero.position
	route.hp = 1
	field.grace = 0.0
	var panel: Control = field.get_node("Interface/DungeonPause")
	var died_at := Time.get_ticks_msec()
	_expect(field._hurt(where.x+80,true,true) and not paused and route.hp == 0 and hero.action == &"defeat","致命攻击触发阵亡动画，场景继续运行")
	_expect(not panel.visible,"阵亡时不立即弹窗")
	var poses := {}
	var contacts := [0]
	hero.defeat_landed.connect(func(_at): contacts[0] += 1)
	while Time.get_ticks_msec()-died_at < 2450:
		poses[hero.sprite.frame] = true
		_tap(KEY_J)
		await process_frame
	_expect(poses.size() == 5 and hero.sprite.animation == &"defeat" and hero.sprite.frame == 4 and hero.elevation == 0 and contacts[0] == 1,"完整播放五帧倒地，只着地一次并保持趴地")
	var fallen_at: Vector2 = hero.position
	_expect(fallen_at.x < where.x and where.distance_to(fallen_at) < 80,"沿来袭反方向小幅击退")
	_tap(KEY_ESCAPE)
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	_click(panel.size*0.5+panel.BUTTONS[0].get_center())
	_tap(KEY_SPACE)
	_key(KEY_J,true)
	_expect(not panel.visible and not paused and route.hp==0 and route.revive_coins == 3,"连续战斗输入、回车和点击都不能提前确认")
	if not await _wait_for_offer(panel): quit(1); return
	_expect(Time.get_ticks_msec()-died_at >= 2950 and panel.selected==0,"延时期间的方向输入不会改变默认选项")
	var repeat := InputEventKey.new()
	repeat.keycode = KEY_J
	repeat.physical_keycode = KEY_J
	repeat.pressed = true
	repeat.echo = true
	Input.parse_input_event(repeat)
	Input.flush_buffered_events()
	_key(KEY_J,false)
	_expect(paused and panel.visible and route.revive_coins==3,"按住 J 跨过弹窗，自动重复和松键都不会扣币")
	route.records_path = path.path_join("missing.cfg")
	_tap(KEY_J)
	_expect(paused and route.revive_coins == 3 and route.revives_left == 3 and route.hp == 0,"存档失败不扣币或本次次数")
	route.records_path = path
	_tap(KEY_J)
	_expect(not paused and route.hp == route.MAX_HP and field.hud.hp_value == route.hp and hero.action == &"idle","起身后满血继续")
	_expect(hero.position == fallen_at and current_scene == field and enemy.hp == enemy_hp,"保留角色位置和原房间敌人")
	_expect(field.grace == 3.0 and not field._hurt(where.x+80,false,false),"复活保护挡住连续来袭")
	_expect(route.spend_revive_coin() != OK and route.records.load(path) == OK and route.revive_coins == 2,"只消耗一枚且重读存档有效")
	field.grace = 0.0
	route.hp = 1
	hero._start(&"jump")
	hero.elevation = 52
	field._hurt(where.x+80,false,false)
	_expect(hero.action == &"defeat" and hero.elevation == 52,"空中阵亡从当前高度倒下")
	if not await _wait_for_offer(panel): quit(1); return
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	_expect(await _scene(route.RESULT) and not paused and not route.won and route.revive_coins == 2,"放弃复活进入失败结算")
	route.start_tower()
	if not await _scene(route.TOWER): quit(1); return
	field = current_scene
	route.hp = 1
	field.grace = 0.0
	field._hurt(field.player.position.x+80,false,false)
	panel = field.get_node("Interface/DungeonPause")
	if not await _wait_for_offer(panel): quit(1); return
	_click(panel.size*0.5+panel.BUTTONS[0].get_center())
	_expect(not paused and current_scene == field and route.tower_floor == 1 and route.revive_coins == 1,"无尽之塔鼠标确认原层复活")
	route.clear_tower_floor()
	route.advance_tower_floor()
	if not await _scene(route.TOWER): quit(1); return
	field = current_scene
	panel = field.get_node("Interface/DungeonPause")
	_expect(route.tower_floor == 2 and route.revives_left == 2,"登到下一层保留本次已用次数")
	field.grace = 0.0
	route.hp = 1
	field._hurt(field.player.position.x+80,false,false)
	if not await _wait_for_offer(panel): quit(1); return
	_tap(KEY_J)
	_expect(route.revive_coins == 0 and route.records.load(path) == OK and route.revive_coins == 0,"耗尽后重读仍为零")
	field.grace = 0.0
	route.hp = 1
	field._hurt(field.player.position.x+80,false,false)
	_expect(await _scene(route.TOWER_RESULT) and not paused and not route.won,"没有复活币时正常战败")
	route.return_from_expedition()
	await _scene(route.expedition_origin)
	route.start(0)
	await _scene(route.DUNGEONS[0].scene)
	route.finish(true)
	await _scene(route.RESULT)
	_expect(route.claim_card(0) and not route.claim_card(0) and route.revive_coins == 1,"通关翻牌只补一枚")
	_expect(route.records.load(path) == OK and route.revive_coins == 1,"翻牌所得已存档")
	route.records.set_value("inventory","revive_coins",7)
	route.start(0)
	if not await _scene(route.DUNGEONS[0].scene): quit(1); return
	field = current_scene
	panel = field.get_node("Interface/DungeonPause")
	for i in 3:
		route.hp = 1
		field.grace = 0.0
		field._hurt(field.player.position.x+80,false,false)
		if not await _wait_for_offer(panel): quit(1); return
		_tap(KEY_J)
		_expect(route.hp == route.MAX_HP and route.available_revives == 2-i and route.revive_coins == 6-i,"第 %d 次复活只扣一枚" % (i+1))
		if i == 0:
			field._enter_gate(field.exits[0])
			await physics_frame
			_expect(route.room != 0 and route.revives_left == 2,"换房不重置复活次数")
	route.hp = 1
	field.grace = 0.0
	field._hurt(field.player.position.x+80,false,false)
	_expect(route.spend_revive_coin() == ERR_UNAVAILABLE,"达到上限后扣币入口拒绝复活")
	_expect(await _scene(route.RESULT) and not route.won and route.revive_coins == 4,"第四次阵亡直接结算，保留多余库存")
	route.start(0)
	if not await _scene(route.DUNGEONS[0].scene): quit(1); return
	_expect(route.available_revives == 3 and route.revive_coins == 4,"重新进同一副本恢复三次额度")
	unload_current_scene()
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(300)
	await process_frame
	DirAccess.remove_absolute(path)
	print("[REVIVE] failures=",failures)
	quit(1 if failures else 0)
