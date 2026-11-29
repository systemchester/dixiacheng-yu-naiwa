extends "res://_selftest/soul_throw.gd"

func _cross_route(mode: String) -> void:
	await _setup()
	hero.position = hero.floor_bounds.get_center()
	var side := -1 if mode=="command" else 1
	hero.facing = side
	grabbed.position = hero.position+Vector2(78*side,0)
	grabbed.face = -side
	grabbed.max_hp = 500
	grabbed.hp = 500
	for prop in get_nodes_in_group("dungeon_cover"):
		prop.position = hero.floor_bounds.position+Vector2(12,12)
	match mode:
		"miss": grabbed.position.y+=68
		"wall":
			fence.position = hero.position+Vector2(40,0)
			fence.hp = 100
		"shield":
			shield.position = hero.position+Vector2(43,0)
			shield.guard_left = 1
		"cooldown": hero.cooldowns[&"soul_hand"] = 2.0
		"vanquished": grabbed.hp=7
		"escort","fast","blind": shield.position = grabbed.position+Vector2(-36,35)
	var cuts: Array[int] = []
	grabbed.struck.connect(func(amount): cuts.append(amount))
	_tap(KEY_L)
	for i in 30:
		await physics_frame
		if hero.last_frame>=2: break
	var trail: AnimatedSprite2D = hero.cross_trail
	if mode in ["miss","wall","shield","vanquished","cooldown"]:
		_key(KEY_F,true)
		await _frames(4)
		_expect(not hero.can_cross_grab() and hero.action==&"cross" and not grabbed.pull_active,"首刀未触及存活目标或抓取冷却，十字斩继续 "+mode)
		return
	_expect(hero.can_cross_grab() and grabbed.bleed_left>0,"首刀实际命中后开放汲血抓取 "+mode)
	if mode=="wave":
		_tap(KEY_L)
		_key(KEY_F,true)
		for i in 95:
			await physics_frame
			if get_first_node_in_group("dodgeable_waves"): break
		_expect(get_first_node_in_group("dodgeable_waves")!=null and cuts.size()==2 and not grabbed.pull_active,"已选血十字会正常发射，随后按 F 不截掉飞刃")
		return
	if mode=="blind":
		fence.position = shield.position.lerp(grabbed.position,0.5)
		_expect(shield._rescue_target()==null,"盾卫看不见柱后的受击同伴时不提前补位")
		return
	if mode=="fast":
		shield.position.y+=17
		shield.set_physics_process(true)
	if mode=="escort":
		shield.set_physics_process(true)
		for i in 25:
			await physics_frame
			if shield.is_covering_escort(): break
		_expect(shield.escort==grabbed and shield.is_covering_escort() and hero.can_cross_grab(),"附近盾卫看到同伴挨斩后赶到前排")
		var blocks: Array[bool] = []
		shield.shield_contact.connect(func(broken): blocks.append(broken))
		_key(KEY_F,true)
		for i in 25:
			await physics_frame
			if not blocks.is_empty(): break
		_expect(hero.action==&"soul_hand" and not is_instance_valid(hero.absorb_target) and not grabbed.pull_active and blocks==[false],"补位盾面拦抓：动作 %s，格挡 %s，被抓 %s" % [hero.action,blocks,grabbed.pull_active])
		return
	var key := KEY_F
	if mode=="command":
		_tap(KEY_A)
		_tap(KEY_S)
		_tap(KEY_A)
		key=KEY_Z
	_key(key,true)
	for i in 25:
		await physics_frame
		if hero.absorb_target==grabbed: break
	_expect(hero.absorb_target==grabbed and grabbed.bleeding_at_grip and cuts.size()==2 and not is_instance_valid(trail),"取消后收掉横斩刀光，同一目标只吃首刀和抓取 "+mode)
	await _frames(26)
	_expect(hero.blood_charges>0 and grabbed.pull_active,"已出血的目标可持按汲血 "+mode)
	_key(key,false)
	await _frames(4)
	_expect(grabbed.thrown_body and not grabbed.pull_active,"松键喷出后解除抓取 "+mode)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("blood_grip_%d.cfg" % OS.get_process_id())
	for mode in ["catch","command","miss","wall","shield","vanquished","cooldown","wave","escort","fast","blind"]:
		await _cross_route(mode)
	for sample in ["clean","early","first","full","command","sidestep","lost","covered","shield"]:
		await _setup()
		var field = current_scene
		var side := -1 if sample=="command" else 1
		hero.ha_enabled = true
		hero.position = hero.floor_bounds.get_center()
		hero.facing = side
		grabbed.position = hero.position+Vector2(side*63,0)
		grabbed.face = -side
		grabbed.max_hp = 500
		grabbed.hp = 500
		for obstacle in get_nodes_in_group("dungeon_cover"):
			obstacle.position = hero.floor_bounds.position+Vector2(12,12)
		if sample!="clean":
			_tap(KEY_J)
			for i in 25:
				await physics_frame
				if hero.cut_connected: break
			_expect(hero.cut_connected and grabbed.bleed_left>0,"普通斩击使指定目标先出血 "+sample)
		var grab_key := KEY_F
		if sample=="command":
			_tap(KEY_A)
			_tap(KEY_S)
			_tap(KEY_A)
			grab_key=KEY_Z
		_key(grab_key,true)
		for i in 30:
			await physics_frame
			if hero.absorb_target==grabbed: break
		if not _expect(hero.absorb_target==grabbed and grabbed.bleeding_at_grip==(sample!="clean"),"按抓住前的状态判断汲血 "+sample): continue
		var fx = hero.soul_hand_fx
		var behind = field._spawn(hero.position+Vector2(139*side,0),8,false) if sample=="sidestep" else party[0]
		behind.set_physics_process(false)
		var distant = party[2]
		behind.position = hero.position+Vector2(139*side,0)
		distant.position = hero.position+Vector2(200*side,0)
		behind.face = -side
		distant.face = -side
		var spray: Array[int] = []
		var far_spray: Array[int] = []
		behind.struck.connect(func(n: int): spray.append(n))
		distant.struck.connect(func(n: int): far_spray.append(n))
		var wanted := 0 if sample in ["clean","early"] else (1 if sample=="first" else 2)
		if sample=="clean": await _frames(46)
		elif sample=="early": await _frames(4)
		else:
			for i in 48:
				await physics_frame
				if hero.blood_charges>=1: break
			if sample=="sidestep": behind.set_physics_process(true)
			if sample=="first":
				_tap(KEY_M)
				await _frames(35)
				_expect(paused and hero.blood_charges==1,"地图暂停不会继续攒第二层")
				_tap(KEY_M)
			for i in 45:
				if hero.blood_charges>=wanted: break
				await physics_frame
		_expect(hero.blood_charges==wanted and hero.soul_hand_absorb_left>0,"持按时间决定档位 "+sample)
		if wanted>0: _expect(is_instance_valid(fx._pulse_sound),"汲血播放提示音")
		if sample=="lost": grabbed.receive_vent_hit(grabbed.hp)
		if sample=="covered": fence.position=hero.position+Vector2(36,0)
		if sample=="shield":
			shield.position=hero.position+Vector2(119,0)
			shield.face=-side
			shield.guard_left=shield.HOLD
		if sample=="command":
			await _frames(35)
			_expect(hero.soul_hand_absorb_left==0,"指令持续按住 Z 到时自动喷出")
		_key(grab_key,false)
		await _frames(5)
		match sample:
			"shield": _expect(spray.is_empty() and far_spray.is_empty() and shield.block_flash>0,"满蓄喷流仍受盾面和队友掩护范围限制")
			"lost","covered": _expect(spray.is_empty() and far_spray.is_empty() and not is_instance_valid(hero.absorb_target),"目标死亡或掩体切入取消已蓄的喷流 "+sample)
			"sidestep": _expect(spray.is_empty() and far_spray.size()==1 and absf(behind.position.y-hero.position.y)>27,"后排避让 %s 距离 %s 命中 %s / %s" % [behind.get_script().resource_path,behind.position-hero.position,spray,far_spray])
			_:
				var damage: int = hero._damage(12+8*wanted,&"soul_hand")
				_expect(spray==[damage] and far_spray.size()==int(wanted==2),"喷击伤害与后排射程 "+sample)
				_expect(grabbed.thrown_body,"正常抛出抓住的目标")
		await _frames(70)
		_expect(hero.blood_charges==0,"收招后清空汲血")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BLOOD GRIP] failures=",failures)
	quit(1 if failures else 0)
