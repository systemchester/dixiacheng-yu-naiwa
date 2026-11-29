extends "res://_selftest/soul_throw.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("throw_recovery_%d.cfg" % OS.get_process_id())
	for mode: String in ["hold","whiff","lost","backstep","wave","cooldown","runner","runner_dodge","blocked"]:
		await _setup()
		var field = current_scene
		hero.position = hero.floor_bounds.get_center()
		var side := -1 if mode in ["backstep","blocked"] else 1
		hero.facing = side
		var hand := mode!="wave"
		for obstacle in get_nodes_in_group("dungeon_cover"):
			obstacle.position = hero.floor_bounds.position+Vector2(12,12)
		grabbed.position = hero.position+Vector2(side*56,60 if mode=="whiff" else 0)
		grabbed.hp = 500
		if hand: _key(KEY_F,true)
		else:
			_key(KEY_H,true)
			_tap(KEY_Z)
			_key(KEY_H,false)
		for i in 35:
			await physics_frame
			if hero.has_grab_protection() or hero.last_frame>=hero.SOUL_HAND_SPIT_FRAME: break
		if mode=="whiff":
			_tap(KEY_K)
			_expect(not hero.has_grab_protection() and hero.action==&"soul_hand" and hero.cooldown_left(&"dodge")==0,"抓空不能提前后跳")
			_expect(field._hurt(hero.position.x-32,true,true) and hero.action==&"down","抓空收手可被击倒")
			continue
		if not _expect(hero.has_grab_protection() and grabbed.pull_active,"成功抓住目标 "+mode): continue
		var health: int = route.hp
		var hits: int = route.hits_taken
		_tap(KEY_K)
		_expect(hero.cooldown_left(&"dodge")==0 and grabbed.pull_active,"持握中按 K 不浪费闪避 "+mode)
		_expect(not field._hurt(hero.position.x-40,true,true) and not field._hurt(hero.position.x+80,false,false,Callable(),false),"抓稳挡住背击和不可格挡伤害 "+mode)
		_expect(route.hp==health and route.hits_taken==hits and field.grace<=0,"抓取无敌不扣血也不消耗挨打保护 "+mode)
		if mode=="lost":
			grabbed.receive_vent_hit(grabbed.hp)
			_expect(not hero.has_grab_protection() and field._hurt(hero.position.x+90,true,true) and hero.action==&"down","抓取目标死亡当帧可被击倒")
			continue
		var runner
		if mode in ["runner","runner_dodge","blocked"]:
			await _frames(10)
			runner = field._spawn(hero.position-Vector2(side*126,0),11,false)
			runner.pace = 0
			if mode=="blocked": fence.position = hero.position-Vector2(side*67,0)
			await _frames(9)
			if mode=="blocked":
				_expect(not runner.watched_feet.is_finite(),"隔着木栅不能看见抓取并锁定截击")
				continue
			_expect(runner.watched_feet==hero.position and runner.tell_text()=="守候抛投" and runner.telegraph<=0,"冲锋怪见玩家抓稳后守线")
		if mode=="cooldown": hero.cooldowns[&"dodge"] = 1.0
		if hand: _key(KEY_F,false)
		for i in 70:
			await physics_frame
			if hero.throw_released: break
		_expect(hero.throw_released and grabbed.thrown_body and not hero.has_grab_protection(),"真正抛出后解除保护 "+mode)
		match mode:
			"hold":
				_expect(field._hurt(hero.position.x-32,true,true) and hero.action==&"down" and route.hp<health,"抛出后的重攻击能扣血并击倒")
			"backstep","wave","cooldown":
				var at: Vector2 = hero.position
				_tap(KEY_K)
				await _frames(9)
				if mode=="cooldown":
					_expect(hero.action!=&"dodge" and hero.position==at,"成功投出仍遵守 K 的冷却")
				else:
					_expect(hero.action==&"dodge" and (hero.position.x-at.x)*side < -3 and not hero.throw_released,"两种投技均可在收招时实际后跳 "+mode)
			"runner","runner_dodge":
				await _frames(2)
				_expect(runner.wake_rush and runner.telegraph>0.35 and runner.aim.x>0.9,"松手后才预警，截击方向锁定")
				if mode=="runner_dodge": _tap(KEY_K)
				await _frames(65)
				if mode=="runner_dodge":
					_expect(route.hp==health and runner.opening_left>0,"收招后跳穿过起跑位置，冲锋落空露出破绽")
				else:
					_expect(route.hp<health,"站在原线上会被守候的冲锋怪击中")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[THROW RECOVERY] failures=",failures)
	quit(1 if failures else 0)
