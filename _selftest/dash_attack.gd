extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dash_attack_%d.cfg"%OS.get_process_id())
	change_scene_to_file(route.TRAINING)
	if not await _scene(route.TRAINING):
		quit(1)
		return
	var player = current_scene.player
	var dummy = current_scene.dummy
	dummy.attack_clock = INF
	player.position = dummy.position - Vector2(115,0)
	var hits: Array[int] = []
	dummy.struck.connect(func(damage: int): hits.append(damage))
	_key(KEY_D,true)
	await _frames(2)
	_expect(not player.sprinting and is_equal_approx(player.velocity.x,player.walk_speed),"一次方向输入正常走")
	_key(KEY_D,false)
	await _frames(3)
	_key(KEY_D,true)
	await _frames(3)
	_expect(player.sprinting and player.get_node("RunDust").emitting and is_equal_approx(player.velocity.x,player.sprint_speed),"右双击起跑")
	_tap(KEY_J)
	await _frames(2)
	_expect(player.action == &"quick_pair" and player.facing == 1,"横向疾跑接 J 起手")
	_key(KEY_D,false)
	await _frames(75)
	_expect(hits == [12,15],"一次跑攻在对应动画帧造成两次命中")
	_tap(KEY_A)
	await _frames(2)
	_key(KEY_A,true)
	await _frames(3)
	_expect(player.sprinting and player.velocity.x < -player.walk_speed,"向左双击起跑")
	_key(KEY_D,true)
	_key(KEY_A,false)
	await _frames(3)
	_expect(not player.sprinting and is_equal_approx(player.velocity.x,player.walk_speed),"转向恢复步行")
	_key(KEY_D,false)
	await _frames(20)
	_key(KEY_D,true)
	await _frames(3)
	_expect(not player.sprinting,"超过双击间隔不会起跑")
	_key(KEY_SHIFT,true)
	await _frames(2)
	_expect(player.sprinting,"Shift 加速保持兼容")
	_key(KEY_D,false)
	_tap(KEY_J)
	await _frames(2)
	_expect(player.action == &"slash_1","原地 Shift 与 J 仍接普通攻击")
	_key(KEY_SHIFT,false)
	await _frames(60)
	_tap(KEY_D)
	_tap(KEY_F1)
	await _frames(3)
	_tap(KEY_F1)
	_key(KEY_D,true)
	await _frames(3)
	_expect(not player.sprinting,"暂停前的轻点不与恢复后的方向键组成双击")
	_key(KEY_D,false)
	await _dungeon_thrusts()
	unload_current_scene()
	root.get_node("Music").stop()
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[DASH] failures=",failures)
	quit(1 if failures else 0)

func _dungeon_thrusts() -> void:
	route.room = 0
	route.difficulty = 3
	route.records.set_value("weapons","briar",1)
	for mode in ["left","right","late","bonus","armored","tip","grab","cooldown","lane","shield","cover","pause","interrupt"]:
		for key in held.keys(): _key(key,false)
		route.equip_weapon(1 if mode=="bonus" else 0)
		change_scene_to_file(route.DUNGEONS[0].scene)
		await scene_changed
		var hero = current_scene.player
		var side := -1 if mode=="left" else 1
		hero.position = hero.floor_bounds.position+Vector2(226,90)
		var party := get_nodes_in_group("fighter_targets")
		for mob in party:
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(12,9)
			mob.hp = 500
			mob.face = -side
		var first = party[0]
		if mode in ["left","right","grab"]:
			first = current_scene._spawn(hero.position,8,false)
			first.hp = 500
			first.pace = 7
			first.face = -side
			first.set_physics_process(false)
		var shield = party[4]
		var fence = get_nodes_in_group("dungeon_cover")[0]
		for obstacle in get_nodes_in_group("dungeon_cover"):
			obstacle.position = hero.floor_bounds.end-Vector2(10,10)
		first.position = hero.position+Vector2(side*(195 if mode=="tip" else 104),48 if mode=="lane" else 0)
		if mode=="cover":
			fence.position = hero.position+Vector2(68,0)
			fence.hp = 200
		if mode=="shield":
			shield.position = hero.position+Vector2(185,0)
			first.position = shield.position+Vector2(18,0)
		var hits: Array[int] = []
		first.struck.connect(func(power: int): hits.append(power))
		if mode == "armored":
			for k in first.ground_escape_hits - 3:
				first.receive_hit(1, side, 0, false)
			hits.clear()
			first.hp = 500
		var blocks: Array[bool] = []
		shield.shield_contact.connect(func(broken: bool): blocks.append(broken))
		var key := KEY_A if side<0 else KEY_D
		_key(KEY_SHIFT,true)
		_key(key,true)
		await _frames(2)
		_tap(KEY_J)
		await _frames(2)
		_key(key,false)
		_key(KEY_SHIFT,false)
		if mode=="late":
			for i in 68:
				await physics_frame
				if hits.size()==2: break
			_expect(hero.action==&"quick_pair" and hits==[12,15],"两刀都可以在追加 J 之前实际命中")
		_tap(KEY_J)
		if mode=="pause":
			_tap(KEY_M)
			await _frames(2)
			_expect(paused and hero.pending==&"","跑攻读入的追加键在暂停时清除")
			_tap(KEY_ESCAPE)
			await _frames(90)
			_expect(hits.size()==2,"恢复后照常收完二连斩")
			continue
		for i in 34:
			await physics_frame
			if hero.action==&"dash_thrust": break
		_expect(hero.action==&"dash_thrust" and hero.facing==side,"跑攻后再次点 J 接入同方向突刺 "+mode)
		var start: Vector2 = hero.position
		if mode=="interrupt":
			_expect(current_scene._hurt(start.x+side*32,true,true) and hero.action==&"down","突刺起手可被抢断")
			await _frames(35)
			_expect(hits.size()==1,"受击取消后不会补发突刺")
			continue
		if mode=="shield":
			shield.set_physics_process(true)
			shield.pace = 5
		for i in 30:
			await physics_frame
			if hero.last_frame>=4: break
		if mode=="cover":
			_expect(fence.hp<188 and hits.is_empty() and hero.position.x<fence.position.x-fence.HALF.x,"刺向木栅只伤掩体，冲步停在木栅前")
		elif mode=="shield":
			_expect(blocks==[false] and hits.is_empty() and not hero.cut_connected,"正面盾卫读取送剑动作架盾，护住身后的目标")
		elif mode=="lane":
			_expect(hits.is_empty() and not hero.cut_connected,"纵向错线不会授予命中取消")
		else:
			var expected := [hero._damage(12,&"basic"),hero._damage(17,&"basic")]
			if mode=="tip": expected = [17]
			if mode=="late": expected = [12,15,17]
			_expect(hero.cut_connected and hits==expected and (hero.position.x-start.x)*side>12,"冲步向前，刀尖单次结算普攻武器伤害 "+mode)
		if mode=="cooldown":
			hero.cooldowns[&"soul_hand"] = 2
			_key(KEY_F,true)
			await _frames(4)
			_expect(hero.action==&"dash_thrust" and not first.pull_active,"突刺命中也不能提前使用冷却中的抓取")
			_key(KEY_F,false)
		if mode=="grab":
			_key(KEY_F,true)
			await _frames(19)
			_expect(hero.absorb_target==first and first.pull_active,"近身连突刺命中接 F 抓稳同一敌人")
			_key(KEY_F,false)
		elif mode in ["right","left","armored","shield","cover","lane"]:
			_tap(KEY_Z)
			await _frames(3)
			_expect((hero.action==&"rise")== (mode in ["right","left","armored"]),"只有实际命中才能立刻接上挑 "+mode)
			if hero.action==&"rise":
				first.set_physics_process(true)
				await _frames(20)
				if mode=="armored":
					_expect(first.has_super_armor() and not first.airborne and not hero.air_contact,"连续三击触发哨兵保护后，上挑只能造成伤害")
				else:
					_expect(first.airborne and hero.air_contact,"上挑触及原来的目标并浮空 "+mode)
