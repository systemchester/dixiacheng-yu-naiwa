extends "res://_selftest/earth_wave.gd"

func _sample(mode: String) -> void:
	await _room()
	var start: Vector2 = hero.floor_bounds.get_center()
	hero.position = start
	var side := -1 if mode=="left" else 1
	hero.facing = side
	route.equip_weapon(2 if mode=="grab" else 0)
	var body = party[0]
	var scout = party[1]
	for obstacle in get_nodes_in_group("dungeon_cover"):
		obstacle.position = hero.floor_bounds.position+Vector2(12,12)
	var ai := mode in ["punish","sidestep","pillar","respect"]
	var hit := mode in ["left","grab","cooldown","pause","respect","late"]
	if hit: body.position = start+Vector2(25*side,0)
	if mode=="defeated":
		body.position=start+Vector2(25*side,0)
		body.hp=1
	if mode=="shield":
		var shield = party[4]
		shield.position = start+Vector2(25*side,0)
		shield.face = -side
		shield.guard_left = shield.HOLD
	if mode=="cooldown": hero.cooldowns[&"silver_fall"]=2.5
	var rings: Array[Vector2] = []
	hero.silver_landed.connect(func(at,_radius): rings.append(at))
	_tap(KEY_K)
	await _frames(4)
	_tap(KEY_J)
	if mode=="grab": _expect(hero.cinder_landing,"重剑后跳斩起手已准备落地震波")
	if mode=="pause":
		_tap(KEY_Z)
		_tap(KEY_M)
		await _frames(3)
		_expect(paused and hero.pending==&"","打开地图清空已缓冲的后跳落刃")
		_tap(KEY_ESCAPE)
	for i in 14:
		await physics_frame
		if hero.last_frame>=1: break
	_expect(hero.cut_connected==hit,"刀身命中与挥空或盾挡分别结算 "+mode)
	if ai:
		scout.position = hero.position-Vector2(178,18 if mode=="sidestep" else 0)
		scout.pace = 0
		if mode=="pillar": get_nodes_in_group("dungeon_cover")[0].position = (hero.position+scout.position)*0.5
		scout.set_physics_process(true)
		await _frames(2)
		if mode in ["respect","pillar"]:
			_expect(scout.tell_text()!="截击后跳","见到刀身命中或有柱子隔开时不追截 "+mode)
			return
		_expect(scout.tell_text()=="截击后跳","斥候在挥空以后才亮出截击方向（%s，距离 %.1f，速度 %.1f，节拍 %.2f，出手 %.2f）"%[scout.tell_text(),hero.position.x-scout.position.x,hero.get_real_velocity().x,scout.pace,scout.telegraph])
		var locked: Vector2 = scout.rescue_end
		if mode=="sidestep":
			_key(KEY_SHIFT,true)
			_key(KEY_S,true)
		for i in 70:
			await physics_frame
			if scout.telegraph<=0: break
		_key(KEY_S,false)
		_key(KEY_SHIFT,false)
		_expect(scout.rescue_end==locked and (route.hp<route.MAX_HP)==(mode=="punish"),"突刺按预警方向结算，留在原线会受伤，换线可避开 "+mode)
		return
	if mode=="late":
		for i in 35:
			await physics_frame
			if hero.elevation<14: break
	if mode!="pause": _tap(KEY_Z)
	await _frames(3)
	if mode not in ["left","grab"]:
		_expect(hero.action!=&"silver_fall" and rings.is_empty(),"未取得可用的空中取消 "+mode)
		await _frames(50)
		_expect(rings.is_empty() and absf((start.x-hero.position.x)*side-hero.DODGE_DISTANCE)<1,"保留完整后跳，落地后没有迟发 "+mode)
		return
	var landing := Vector2(hero.silver_start_x + side * float(hero.SILVER_ADVANCE),hero.position.y)
	_expect(hero.action==&"silver_fall" and hero.facing==side and hero.cooldown_left(&"silver_fall")>2,"命中后实按 Z 立即停止后退并出下刺 "+mode)
	if mode=="grab": _expect(not hero.cinder_landing,"改出银光落刃后只执行新招的落地效果")
	var pursuer = party[2]
	pursuer.position = landing+Vector2(side*28,0)
	pursuer.face = -side
	for i in 45:
		await physics_frame
		if not rings.is_empty(): break
	_expect(rings.size()==1 and rings[0].distance_to(landing)<1 and hero.air_contact,"低跳落刃前冲后在实际落点命中追兵")
	if mode=="grab":
		_key(KEY_F,true)
		await _frames(14)
		_expect(hero.absorb_target==pursuer and pursuer.pull_active,"震波挑起追兵后 F 抓住")
		_key(KEY_F,false)

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("backstep_dive_%d.cfg"%OS.get_process_id())
	route.records.set_value("weapons","cinder",1)
	route.difficulty=3
	for mode in ["left","grab","shield","miss","defeated","cooldown","pause","late","punish","sidestep","pillar","respect"]:
		route.hp=route.MAX_HP
		await _sample(mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BACKSTEP DIVE] failures=",failures)
	quit(1 if failures else 0)
