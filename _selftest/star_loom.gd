extends "res://_selftest/journey_route.gd"

var boss
var hero
var field

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _encounter(enraged := true, gap := 250.0, y := 378.0) -> void:
	for key in held.keys(): _key(key,false)
	route.room=route.DUNGEONS[3].boss_room
	route.hp=route.MAX_HP
	change_scene_to_file(route.DUNGEONS[3].scene)
	await scene_changed
	field=current_scene
	hero=field.player
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.boss: boss=mob
		else:
			mob.set_physics_process(false)
			mob.position=mob.bounds.end-Vector2(10,10)
	hero.position=Vector2(hero.floor_bounds.position.x+486,y)
	hero.facing=-1
	boss.position=hero.position-Vector2(gap,0)
	if enraged: boss.receive_vent_hit(ceili(boss.max_hp*0.5))
	boss.pace=0

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("star_loom_%d.cfg"%OS.get_process_id())
	for mode in ["stay","jump","cut","right","cover","late","area","run","boss_falls","healthy","close"]:
		await _encounter(mode!="healthy",87 if mode=="close" else 250,330 if mode=="jump" else 378)
		await _frames(3)
		if mode in ["healthy","close"]:
			_expect(boss.loom==null,"高血量或近距离时保留原有攻击 "+mode)
			continue
		var loom=boss.loom
		if not _expect(is_instance_valid(loom) and boss.telegraph>0 and not loom.sweeping,"首领低血量时以星核封远处玩家 "+mode): continue
		var hits: Array[bool]=[]
		boss.star_crossed.connect(func(_from: float): hits.append(true))
		var cut_at: Array[Vector2]=[]
		boss.stars_shattered.connect(func(at: Vector2): cut_at.append(at))
		if mode=="area":
			_tap(KEY_U)
			await _frames(65)
			_expect(cut_at.size()==1 and boss.loom==null,"怒气爆发命中星核一次即可破阵")
			continue
		if mode=="run":
			var center: Vector2=loom.global_position
			_key(KEY_D,true)
			await _frames(43)
			_key(KEY_D,false)
			_expect(loom.global_position==center and absf(hero.position.x-center.x)>loom.SPAN,"玩家横向跑出阵地，星核留在原位")
			await _frames(45)
			_expect(hits.is_empty() and boss.opening_left>0,"走出光束两端也能避开完整横扫")
			continue
		if mode=="boss_falls":
			boss.receive_vent_hit(boss.hp)
			await _frames(85)
			_expect(get_nodes_in_group("star_looms").is_empty() and hits.is_empty(),"首领倒下清除两枚星核")
			continue
		if mode in ["cut","right","cover"]:
			var side := 1 if mode=="right" else -1
			hero.facing=side
			var expected: Vector2=loom.global_position+Vector2(side*loom.SPAN,0)
			if mode=="cover":
				var pillar=get_nodes_in_group("dungeon_cover")[1]
				pillar.position=hero.position+Vector2(-48,0)
			_tap(KEY_J)
			await _frames(18)
			if mode=="cover":
				_expect(is_instance_valid(boss.loom) and cut_at.is_empty(),"刀被实心掩体挡住时不会隔墙碎核")
				continue
			_expect(cut_at==[expected] and boss.loom==null and boss.telegraph<=0 and boss.opening_left>0,"任意一侧的星核都能被 J 击碎 "+mode)
			if mode=="cut":
				_key(KEY_A,true)
				await _frames(42)
				_key(KEY_A,false)
				var exploited: Array[bool]=[]
				boss.opening_exploited.connect(func(): exploited.append(true))
				_tap(KEY_J)
				await _frames(23)
				_expect(exploited==[true],"破阵后靠近首领可以用普通攻击抓到破绽")
			continue
		for i in 40:
			await physics_frame
			if loom.sweeping: break
		_expect(loom.sweeping and hits.is_empty(),"横扫从预先标出的边缘出发")
		_tap(KEY_M)
		await process_frame
		var t: float=loom.progress
		await _frames(10)
		_expect(paused and loom.progress==t,"查看地图暂停光束")
		_tap(KEY_ESCAPE)
		await process_frame
		if mode=="jump":
			while absf(lerpf(loom.from_y,loom.to_y,loom.progress))>24: await physics_frame
			_tap(KEY_SPACE)
		if mode=="late": _tap(KEY_J)
		await _frames(70)
		if mode=="stay":
			_expect(hits==[true] and route.hp==route.MAX_HP-2*route.DUNGEONS[3].damage and boss.opening_left<=0,"横扫实际经过时只造成一次首领伤害")
		else:
			_expect(hits.is_empty() and route.hp==route.MAX_HP and boss.opening_left>0,"越过光束或途中破阵均能避免伤害并反击 "+mode)
		_expect(get_nodes_in_group("star_looms").is_empty(),"结束后清除阵地判定")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[STAR LOOM] failures=",failures)
	quit(1 if failures else 0)
