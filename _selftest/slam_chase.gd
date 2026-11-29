extends "res://_selftest/earth_wave.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("slam_chase_%d.cfg" % OS.get_process_id())
	var distances := {}
	for mode: String in ["tap","hold","other_key","dive","mirror","chain","wave","armor","scout","pause","cover"]:
		await _room()
		var side := -1 if mode=="mirror" else 1
		hero.position = hero.floor_bounds.get_center()
		hero.facing = side
		for cover in get_nodes_in_group("dungeon_cover"):
			cover.position = hero.floor_bounds.position+Vector2(12,12)
		var mob = current_scene._spawn(hero.position+Vector2(side*91,0),8,false)
		mob.face = -side
		mob.hp = 500
		mob.pace = 8
		mob.set_physics_process(false)
		var combo := mode in ["chain","wave","armor"]
		if not combo: mob.position = mob.bounds.end-Vector2(10,10)
		var fence = get_first_node_in_group("dungeon_cover")
		if mode=="cover":
			fence.position = hero.position+Vector2(103,0)
			fence.hp = 500
			mob.position = fence.position+Vector2(58,0)
		if mode=="armor": mob.armor_left = 3
		var strikes: Array[StringName] = []
		mob.struck.connect(func(_n: int): strikes.append(hero.action))
		if combo:
			_tap(KEY_J)
			for i in 35:
				await physics_frame
				if hero.cut_connected: break
		var takeoff: Vector2 = hero.position
		if mode=="hold": _key(KEY_I,true)
		else: _tap(KEY_I)
		await _frames(4)
		_expect(hero.action==&"slam" and hero.elevation>0,"实按 I 起跳 "+mode)
		if mode=="other_key": _key(KEY_R,true)
		if mode not in ["tap","hold","other_key","scout","cover"]: _tap(KEY_I)
		var scout = party[1]
		if mode=="scout": scout.position = takeoff+Vector2(224,0)
		var sidestepped := false
		for i in 85:
			await physics_frame
			if mode=="pause" and i==5:
				var height: float = hero.elevation
				var at: Vector2 = hero.position
				_tap(KEY_M)
				await _frames(20)
				_expect(paused and height==hero.elevation and at==hero.position,"暂停保留空中落刀")
				_tap(KEY_ESCAPE)
			if mode=="scout" and hero.lift_speed<0:
				scout.set_physics_process(true)
				if scout.dodge_left>0: sidestepped = true
			if hero.slam_land_hold>0: break
		var landed: Vector2 = hero.position
		distances[mode] = (landed.x-takeoff.x)*side
		_expect(hero.slam_land_hold>0 and hero.elevation==0,"落地帧到达 "+mode)
		if mode=="scout":
			_expect(sidestepped and absf(scout.position.y-takeoff.y)>27 and scout.hp==500,"斥候在落刀阶段侧移避开剑锋")
		if mode=="cover":
			_expect(landed.x<fence.position.x-fence.HALF.x and fence.hp<500 and strikes.is_empty() and not hero.air_contact,"木栅挡住跳劈并承伤，栅后敌人不会开启追抓")
		if combo:
			_expect(strikes==[&"slash_1",&"slam"],"普攻取消接崩山击，落地打出一次伤害 "+mode)
			if mode=="wave":
				_key(KEY_H,true)
				_tap(KEY_Z)
				_key(KEY_H,false)
			else: _key(KEY_F,true)
			await _frames(2)
			if mode=="armor":
				_expect(hero.action==&"slam" and not hero.air_contact and not mob.airborne,"霸体承受落刀，不能提前取消收招")
			else:
				_expect(hero.action==(&"wave_grab" if mode=="wave" else &"soul_hand"),"挑空后立即切入抓取 "+mode)
				for i in 30:
					if mob.pull_active: break
					await physics_frame
				_expect(mob.pull_active,"追抓命中同一敌人 "+mode)
		else:
			await _frames(9)
			_expect(hero.position.distance_to(landed)<0.1,"落地后末帧不会继续滑行 %s（位移 %.3f）" % [mode,hero.position.distance_to(landed)])
		for key in held.keys(): _key(key,false)
	_expect(distances.hold>distances.tap+30 and absf(distances.other_key-distances.tap)<2,"长按 I 可跃远，按 R 不能替 I 蓄力")
	_expect(distances.dive<distances.tap*0.55 and absf(distances.dive-distances.mirror)<2,"提前落刀显著缩短跳距，左右对称")
	for side in [-1,1]: await _check_landing_edge(side,distances.tap)
	print("[SLAM CHASE] 跳距 ",distances.dive," / ",distances.tap," / ",distances.hold)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SLAM CHASE] failures=",failures)
	quit(1 if failures else 0)

func _check_landing_edge(side: int, jump_distance: float) -> void:
	await _room()
	hero.position = hero.floor_bounds.get_center()
	hero.facing = side
	for cover in get_nodes_in_group("dungeon_cover"):
		cover.position = hero.floor_bounds.position+Vector2(12,12)
	var landing: Vector2 = hero.position + Vector2(side*jump_distance,0)
	for i in 4:
		var mob = party[i]
		var width := float(mob.get_meta("hit_radius",22.0))
		var depth := float(mob.get_meta("hit_depth",27.0))
		var offsets := [Vector2(179+width,0), Vector2(181+width,0), Vector2(90,depth+5), Vector2(90,depth+7)]
		mob.position = landing + Vector2(side*offsets[i].x,side*offsets[i].y)
	_tap(KEY_I)
	for frame in 100:
		await physics_frame
		if hero.slam_land_hold>0: break
	_expect(hero.slam_land_hold>0 and hero.position.distance_to(landing)<0.5,"边缘测试落点准确")
	_expect(party[0].hp<500 and party[1].hp==500,"朝向 %d：前方范围内外各 1 像素" % side)
	_expect(party[2].hp<500 and party[3].hp==500,"朝向 %d：纵深范围内外各 1 像素" % side)
