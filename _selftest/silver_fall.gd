extends "res://_selftest/journey_route.gd"

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_silver_%d.cfg" % OS.get_process_id())
	route.difficulty = 3
	route.room = 1
	for mode in ["high","low","mirror","cover","high_enemy","interrupt","scout","chase","grip","wave_grip","armor"]:
		change_scene_to_file(route.DUNGEONS[0].scene)
		await scene_changed
		var hero = current_scene.player
		var mobs := get_nodes_in_group("fighter_targets")
		var side := -1 if mode=="mirror" else 1
		var target = mobs[0]
		var scout
		var at: Vector2 = hero.floor_bounds.position+Vector2(265,65)
		for mob in mobs:
			if mob.flanker: scout = mob
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(12,10)
		hero.position = at
		hero.facing = side
		var wave_hits := []
		var blade_hits := []
		var rings := []
		target.position = at-Vector2(side*88,0)
		target.struck.connect(func(amount: int): wave_hits.append(amount))
		var direct = mobs.back()
		if mode in ["grip","wave_grip","armor"]:
			direct = current_scene._spawn(at,8,false)
			direct.face = -side
			direct.pace = 5
			if mode=="armor": direct.armor_left = 2.0
			target.position = at-Vector2(side*200,0)
		direct.position = at+Vector2(side*38,0)
		direct.struck.connect(func(amount: int): blade_hits.append(amount))
		hero.silver_landed.connect(func(_at:Vector2,r:Vector2): rings.append(r))
		if mode == "cover":
			get_nodes_in_group("dungeon_cover")[0].position = at-Vector2(side*45,0)
		if mode == "high_enemy": target.air_elevation = 90
		if mode == "chase":
			_tap(KEY_Z)
			await _frames(8)
		_tap(KEY_SPACE)
		await _frames(3 if mode=="low" else 16)
		if mode=="chase":
			_tap(KEY_J)
			direct.airborne = true
			direct.air_elevation = 36
			for frame in 20:
				await physics_frame
				if hero.air_contact and hero.action==&"air_cut": break
			_expect(hero.action==&"air_cut" and hero.air_contact,"上挑追跳后空斩实际命中")
		if mode=="scout":
			scout.position = at-Vector2(side*58,13)
			scout.pace = 5
			scout.set_physics_process(true)
		var landing := at + Vector2(side * float(hero.SILVER_ADVANCE), 0)
		if mode in ["high","mirror","low","cover","high_enemy"]:
			target.position = landing - Vector2(side*88,0)
			direct.position = landing - Vector2(side*8,0)
		if mode in ["low","cover","high_enemy"]: target.position = landing + Vector2(side*42,32)
		if mode == "cover": get_nodes_in_group("dungeon_cover")[0].position = (target.position + landing) * 0.5
		if mode in ["grip","wave_grip","armor"]: direct.position = landing + Vector2(side*28,0)
		_tap(KEY_Z)
		await _frames(3)
		_expect(hero.action==&"silver_fall" and hero.elevation>0 and hero.cooldown_left(&"silver_fall")>2,"空中 Z 切入下刺 "+mode)
		if mode=="interrupt":
			_expect(current_scene._hurt(at.x+40,false,false),"下刺前摇能被打断")
		if mode=="high":
			_tap(KEY_M)
			var height: float = hero.elevation
			await _frames(25)
			_expect(paused and hero.elevation==height and rings.is_empty(),"地图暂停期间不触发落地")
			_tap(KEY_M)
		if mode=="scout":
			_expect(scout.dodge_left>0,"落点后侧的游击怪读到收剑后纵向撤离")
			for frame in 45:
				if not rings.is_empty(): break
				await physics_frame
			_expect(scout.hp==scout.max_hp and absf(scout.position.y-at.y)>30,"成功逃离震波的游击怪没有掉血")
		if mode in ["grip","wave_grip","armor"]:
			for frame in 60:
				if not rings.is_empty(): break
				await physics_frame
			_expect(rings.size()==1 and hero.action==&"silver_fall","追抓从真实着地震波开始 "+mode)
			if mode=="wave_grip":
				_key(KEY_H,true)
				_tap(KEY_Z)
				_key(KEY_H,false)
			else:
				_key(KEY_F,true)
			await _frames(2)
			if mode=="armor":
				_expect(hero.action==&"silver_fall" and not hero.air_contact and not direct.airborne,"霸体承受地波不能提前取消收招")
			else:
				var follow := &"wave_grab" if mode=="wave_grip" else &"soul_hand"
				_expect(hero.action==follow,"冲击波挑空可立即取消落地收招 "+mode)
				for frame in 32:
					if direct.pull_active: break
					await physics_frame
				_expect(direct.pull_active,"接住前方被震起的怪物 "+mode)
			_key(KEY_F,false)
			continue
		await _frames(70)
		if mode=="interrupt":
			_expect(rings.is_empty() and blade_hits.is_empty() and wave_hits.is_empty(),"被打断后无残留判定")
			continue
		_expect(rings.size()==1 and hero.action==&"idle" and is_zero_approx(hero.elevation),"触地只结算一次并收招 "+mode)
		if mode in ["high","mirror"]:
			_expect(blade_hits.size()==2 and wave_hits.size()==1,"刀尖与地波独立命中，背后目标只吃地波 "+mode)
		if mode in ["low","cover","high_enemy"]:
			_expect(wave_hits.is_empty(),"低跳距离、实体掩体和离地高度限制 "+mode)
		if mode=="high":
			_tap(KEY_SPACE)
			await _frames(5)
			_tap(KEY_Z)
			await _frames(7)
			_expect(hero.action==&"jump" and rings.size()==1,"冷却中再次空中按 Z 不触发落刃")
	unload_current_scene()
	await process_frame
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SILVER FALL] failures=",failures)
	quit(1 if failures else 0)
