extends "res://_selftest/journey_route.gd"

func _capture(name_: String) -> void:
	var folder := OS.get_environment("TOWER_CAPTURE")
	if folder.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name_+".png"))

func _defeat_floor_party() -> void:
	var sealed_sword: Node
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.receive_vent_hit(enemy.hp)
		if enemy.has_signal("form_revealed") and not enemy.dead:
			sealed_sword = enemy
	if is_instance_valid(sealed_sword):
		await sealed_sword.form_revealed
		sealed_sword.receive_vent_hit(sealed_sword.hp)

func _run() -> void:
	await process_frame
	root.size = Vector2i(960,540)
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("tower_test_%d.cfg" % OS.get_process_id())
	route.dungeon = 2
	route.go(route.SELECT)
	await _scene(route.SELECT)
	await _capture("entrance")
	_tap(KEY_G)
	if not _expect(await _scene(route.TOWER),"G 从选图进入无尽之塔"):
		quit(1)
		return
	var boss_names := ["熔金守门人","星盘裁决者"]
	for data in route.DUNGEONS:
		boss_names.append(data.boss)
		if data.has("element_kind"): boss_names.append(current_scene.ElementBoss.NAMES[data.element_kind])
	var seen_bosses := {}
	var previous_boss := ""
	var boss_levels := range(2,3*boss_names.size()+3,3)
	var last_level: int = boss_levels.back()
	for level in range(1,last_level+1):
		var field = current_scene
		var boss_floor := level in boss_levels
		_expect(route.tower_floor==level and field.exits[0].locked and field.exits[1].locked,"第 %d 层封门" % level)
		_expect(field.get_node("Backdrop").texture == (field.THRONE if boss_floor else field.HALL),"塔景切换")
		var party := get_nodes_in_group("fighter_targets")
		var points := {}
		var mob_titles := {}
		for enemy in party:
			_expect(enemy.motion.has_clip(&"idle"),"守塔者动画")
			points[enemy.position] = true
			if not enemy.boss: mob_titles[enemy.title] = true
		_expect(party.size()==field.living and party.size()==points.size(),"初始敌人数量和独立出生点")
		_expect(mob_titles.size()==party.size()-int(boss_floor),"同一层随机搭配不同兵种")
		if level==1:
			await _capture("hall")
			_tap(KEY_M)
			_expect(field.hud.map_open and paused,"地图暂停")
			_tap(KEY_ESCAPE)
			if not await _combat(field,field.player):
				quit(1)
				return
		else:
			if boss_floor:
				var name_: String = field.hud.boss_actor.title
				_expect(name_ in boss_names and name_ != previous_boss and field.hud.boss_hp==field.hud.boss_actor.max_hp,"随机首领与血条一致，相邻守门战不同")
				if level < last_level:
					_expect(not seen_bosses.has(name_),"每轮首领各出场一次："+name_)
					seen_bosses[name_] = true
				previous_boss = name_
				route.hp = 60
				if level==2: await _capture("throne")
			await _defeat_floor_party()
		_expect(route.tower_best==level and route.tower_cleared==level and not field.exits[0].locked,"清层与最高纪录")
		if boss_floor:
			field._update_gate()
			_expect(route.hp==90,"击败守门人仅恢复一次")
		field.player.position = field.exits[1 if level==last_level else 0].position
		await scene_changed
		await process_frame
	_expect(current_scene.scene_file_path==route.TOWER_RESULT and route.won and route.gold>0,"西门结算并收取掉落")
	await _capture("result")
	var saved := ConfigFile.new()
	_expect(saved.load(route.records_path)==OK and saved.get_value("tower","best_floor")==last_level,"最高纪录已落盘")
	for by_mouse in [false,true]:
		var floor_id: int = route.tower_floor
		var hp: int = route.hp
		var kills: int = route.kills
		var purse: int = route.gold
		var loot: int = route.picked_gold
		var elapsed: float = route.run_seconds
		var deck: Array = route.tower_boss_deck.duplicate(true)
		if by_mouse: _click(current_scene.PRIMARY_BUTTON.get_center())
		else: _tap(KEY_J)
		_tap(KEY_J)
		if not _expect(await _scene(route.TOWER),"西门结算继续进塔"): quit(1); return
		_expect(route.tower_floor==floor_id+1 and route.tower_cleared==floor_id and not route.won,"连按也只推进一层")
		_expect(route.hp==hp and route.kills==kills and route.gold==purse and route.picked_gold==loot and route.run_seconds>=elapsed,"保留挑战统计、金币及生命")
		_expect(route.tower_boss_deck==deck and current_scene.living>0 and current_scene.exits[1].locked,"保留首领抽取顺序，新层西门锁定")
		await _defeat_floor_party()
		current_scene.player.position = current_scene.exits[1].position
		if not _expect(await _scene(route.TOWER_RESULT),"继续后仍可从西门选择"): quit(1); return
	var best: int = route.tower_best
	_tap(KEY_R)
	if not await _scene(route.TOWER):
		quit(1)
		return
	_expect(route.tower_floor==1 and route.tower_cleared==0 and route.hp==route.MAX_HP,"再战重置挑战")
	route.hp = 1
	current_scene.grace = 0
	current_scene._hurt(current_scene.player.position.x+50,false,false)
	var panel = current_scene.get_node("Interface/DungeonPause")
	if not panel.visible: await panel.visibility_changed
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	if not _expect(await _scene(route.TOWER_RESULT),"战败进入结算"):
		quit(1)
		return
	_expect(not route.won and route.tower_best==best,"战败保留最高纪录")
	_click(current_scene.RESTART_BUTTON.get_center())
	_tap(KEY_R)
	_expect(not route.changing and current_scene.scene_file_path==route.TOWER_RESULT,"战败后没有续层入口")
	_tap(KEY_ESCAPE)
	_expect(await _scene(route.expedition_origin) and route.dungeon==2 and route.tower_floor==0,"返回原街区并还原副本")
	route.go(route.SELECT)
	await _scene(route.SELECT)
	_tap(KEY_J)
	_expect(await _scene(route.DUNGEONS[2].scene) and route.tower_floor==0,"普通地下城入口")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	quit(int(failures>0))
