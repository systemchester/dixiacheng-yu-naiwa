extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _win(index: int,tier := 0) -> void:
	route.start(index,tier)
	await _scene(route.DUNGEONS[index].scene)
	route.finish(true)
	await _scene(route.RESULT)
	await _frames(36)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_weapons_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	_expect(route.equipped_weapon == 0 and route.weapon_rank(1) == 0,"旧存档使用初始短剑")
	for i in 4:
		await _win(i)
		var before: int = route.gold
		var card_gold: int = route.clear_cards[0]
		_tap(KEY_J)
		await _frames(46)
		_expect(route.weapon_rank(i+1) == 1 and route.gold == before+card_gold and route.weapon_reward_rank == 1,"翻牌同时领取本副本武器和原金币")
		_expect(not route.claim_card(0) and route.gold == before+card_gold,"重复领取无效")
		_tap(KEY_ESCAPE)
		await _scene(route.expedition_origin)
		_tap(KEY_B)
		var bag = current_scene.get_node("Interface/WeaponBag")
		_expect(paused and bag.visible,"城镇 B 打开背包")
		_click(bag._slot(i+1).get_center())
		_tap(KEY_J)
		_expect(route.equipped_weapon == i+1,"鼠标选武器、J 装备")
		_tap(KEY_B)
		_expect(not paused and not bag.visible,"关闭背包恢复游戏")
		var player = current_scene.player
		var skills: Array = [[&"basic"],[&"rise",&"slam"],[&"soul_hand",&"soul_grasp"],[&"cross",&"earth_crush"]][i]
		for skill in skills:
			_expect(player._damage(20,skill) == 23,"一阶武器加成生效 "+String(skill))
		_expect(player._damage(20,&"awaken_slash") == 20,"觉醒不继承无关武器加成")
		change_scene_to_file(route.TRAINING)
		await scene_changed
		var dummy = current_scene.dummy
		dummy.attack_clock = INF
		current_scene.player.position = dummy.position-Vector2(65,0)
		var hits: Array[int] = []
		dummy.struck.connect(func(amount: int): hits.append(amount))
		_tap([KEY_J,KEY_Z,KEY_F,KEY_L][i])
		for frame in 100:
			if not hits.is_empty(): break
			await physics_frame
		_expect(not hits.is_empty() and hits[0] == [14,24,28,18][i],"装备后对应招式实打木桩 "+String(skills[0]))
	route.records = ConfigFile.new()
	_expect(route.records.load(route.records_path) == OK and route.equipped_weapon == 4 and route.weapon_rank(1) == 1,"重开存档保留藏品与装备")
	route.records.set_value("difficulty",route.DUNGEONS[0].scene,1)
	await _win(0,1)
	_tap(KEY_ESCAPE)
	await _scene(route.expedition_origin)
	_expect(route.weapon_rank(1) == 2 and route.weapon_reward_rank == 2,"Esc 领取冒险阶升级")
	await _win(0)
	_tap(KEY_J)
	_expect(route.weapon_rank(1) == 2 and route.weapon_reward_rank == 0,"低难度翻牌不覆盖高阶武器")
	await _frames(45)
	_tap(KEY_ESCAPE)
	await _scene(route.expedition_origin)
	_tap(KEY_B)
	_tap(KEY_D)
	_tap(KEY_D)
	_tap(KEY_ENTER)
	_expect(route.equipped_weapon == 1,"A/D 选择也能切换到已获得的武器")
	_tap(KEY_ESCAPE)
	route.start(0)
	await _scene(route.DUNGEONS[0].scene)
	var field = current_scene
	var mobs := get_nodes_in_group("fighter_targets")
	for mob in mobs:
		mob.set_physics_process(false)
		mob.position = Vector2(865,328)
	var target = mobs[0]
	target.position = Vector2(490,399)
	target.face = -1
	field.player.position = target.position-Vector2(68,0)
	field.player.facing = 1
	_tap(KEY_J)
	await _frames(24)
	_expect(field.hud.damage_total == 14 and target.hp == target.max_hp-14-target.BLEED_DAMAGE,"二阶普攻武器经真实 J 命中生效")
	_expect(field.player._damage(21,&"rise") == 21,"未匹配的技能保持原伤害")
	route.finish(false)
	await _scene(route.RESULT)
	_expect(not route.claim_card(0),"失败结算不能领取战利品")
	var path: String = route.records_path
	await _win(1)
	route.records_path = path.path_join("unwritable.cfg")
	var prior_gold: int = route.gold
	_tap(KEY_J)
	_expect(current_scene.claim_failed and route.claimed_card == -1 and route.gold == prior_gold,"存档失败保留选牌和钱包")
	route.records_path = path
	_tap(KEY_J)
	_expect(not current_scene.claim_failed and route.claimed_card == 0,"恢复可写后可重试")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("[WEAPON] failures=",failures)
	quit(1 if failures else 0)
