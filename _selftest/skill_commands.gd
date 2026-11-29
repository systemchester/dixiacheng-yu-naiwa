extends "res://_selftest/journey_route.gd"

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _cancel_into_rush(command: bool, hit: bool) -> void:
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(15,15)
	hero.position = hero.floor_bounds.position+Vector2(125,78)
	hero.facing = 1
	if hit: party[0].position = hero.position+Vector2(66,0)
	_tap(KEY_J)
	for i in 30:
		await physics_frame
		if hero.last_frame>=2: break
	_expect(hero.action==&"slash_1" and hero.cut_connected==hit,"只在刀刃接触目标后取得取消资格")
	if command:
		_tap(KEY_W)
		_tap(KEY_A)
		_tap(KEY_Z)
	else:
		_key(KEY_SHIFT,true)
		_key(KEY_A,true)
		_tap(KEY_1)
	await _frames(2)
	_key(KEY_SHIFT,false)
	_key(KEY_A,false)
	if hit:
		_expect(hero.action==&"triple_cut" and hero.facing==-1 and hero.using_command==command,"普攻命中后可用指令或疾跑快捷键立即反向接三段斩")
	else:
		_expect(hero.action==&"slash_1" and hero.cooldown_left(&"triple_cut")==0,"普攻空挥不能提前取消进三段斩")

func _chase_scout(steer: bool) -> void:
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var hero = current_scene.player
	var scout
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.flanker:
			scout = mob
		else:
			mob.position = mob.bounds.end-Vector2(12,12)
			mob.set_physics_process(false)
	hero.position = hero.floor_bounds.position+Vector2(80,70)
	scout.position = hero.position+Vector2(181,2)
	scout.pace = 10
	var hp: int = scout.hp
	var lane: float = hero.position.y
	_tap(KEY_W)
	_tap(KEY_D)
	_tap(KEY_Z)
	for i in 25:
		await physics_frame
		if scout.dodge_left > 0: break
	_expect(scout.dodge_left>0 and hero.rush_cut_stage==0 and hero.last_frame>=hero.TRIPLE_CONTACT[0] and scout.hp==hp,"斥候看见第一刀挥空后才侧闪")
	var depth := KEY_S if scout.dodge_goal.y > lane else KEY_W
	if steer: _key(depth,true)
	_tap(KEY_Z)
	if steer: _key(depth,false)
	for i in 60:
		await physics_frame
		if hero.rush_cut_stage==1 and hero.last_frame>=hero.TRIPLE_CONTACT[1]: break
	if steer:
		_expect(absf(hero.position.y-lane)>14 and scout.hp<hp,"短按换线续段，斜向第二刀追上正在躲闪的斥候")
	else:
		_expect(is_equal_approx(hero.position.y,lane) and scout.hp==hp,"直行第二刀被离开原线的斥候躲开")
	await _frames(60)
	_expect(hero.action==&"idle" and hero.rush_cut_stage==1,"未再次确认时在第二刀收招")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_commands_%d.cfg" % OS.get_process_id())
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var hero = current_scene.player
	var hud = current_scene.hud
	var mobs := get_nodes_in_group("fighter_targets")
	for mob in mobs:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(15,15)
	var at: Vector2 = hero.floor_bounds.position+Vector2(220,64)
	hero.position = at
	for side in [1,-1]:
		var forward := KEY_D if side==1 else KEY_A
		hero.facing = -side
		_tap(KEY_S)
		_tap(forward)
		_tap(KEY_Z)
		await _frames(3)
		_expect(hero.action==&"wave_grab" and hero.facing==side and hero.cooldown_left(&"wave_grab")>0,"左右镜像指令均能瞬间向最后输入侧出招")
		await _frames(62)
		_key(KEY_H,true)
		_tap(KEY_Z)
		await _frames(3)
		_expect(hero.action==&"guard","快捷键与指令共用裂波斩冷却")
		_key(KEY_H,false)
		await _frames(3)
		hero.cooldowns.clear()
	_tap(KEY_W)
	_tap(KEY_D)
	_tap(KEY_Z)
	await _frames(5)
	_tap(KEY_Z)
	for i in 35:
		await physics_frame
		if hero.rush_cut_stage==1: break
	_expect(hero.action==&"triple_cut" and hero.rush_cut_stage==1 and hero.using_command,"指令发动三段斩后再按 Z 续第二段")
	await _frames(65)
	hero.position = at
	var victim = mobs[0]
	victim.position = at-Vector2(55,0)
	victim.hp = 240
	_tap(KEY_A)
	_tap(KEY_S)
	_tap(KEY_A)
	_key(KEY_Z,true)
	await _frames(21)
	_expect(hero.action==&"soul_hand" and hero.facing==-1 and hero.absorb_target==victim and victim.pull_active,"三方向优先匹配噬魂之手，长按 Z 保持抓取")
	_key(KEY_Z,false)
	await _frames(4)
	_expect(hero.absorb_target==null and victim.thrown_body,"松开确认键后朝指令方向喷出")
	await _frames(90)
	for reason in ["slow","pause","opposite"]:
		hero.cooldowns.clear()
		_tap(KEY_S)
		if reason=="slow": await _frames(24)
		if reason=="pause":
			_tap(KEY_F1)
			_tap(KEY_TAB)
			_expect(paused and hud.commands_open,"F1 中 Tab 打开指令表")
			_tap(KEY_ESCAPE)
		if reason=="opposite":
			_tap(KEY_A)
		_tap(KEY_D)
		_tap(KEY_Z)
		await _frames(4)
		_expect(hero.action==&"rise" and not hero.using_command,"不完整指令保留普通上挑 "+reason)
		await _frames(65)
	for steer in [false,true]:
		await _chase_scout(steer)
	for command in [false,true]:
		for hit in [false,true]:
			await _cancel_into_rush(command,hit)
	unload_current_scene()
	await process_frame
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[COMMANDS] failures=",failures)
	quit(1 if failures else 0)
