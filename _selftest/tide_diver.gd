extends "res://_selftest/journey_route.gd"

var hero
var diver
var grate

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _room(cross: bool, id := 6) -> void:
	for code in held.keys(): _key(code,false)
	route.room=id
	route.hp=route.MAX_HP
	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	hero=current_scene.player
	grate=current_scene.grate
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.has_signal("surfaced"):
			diver=mob
		else:
			mob.set_physics_process(false)
			mob.position=mob.bounds.end-Vector2(12,12)
	var y := 0 if cross else -42
	diver.position=grate.position+Vector2(-106,y)
	hero.position=grate.position+Vector2(106,y)
	hero.facing=-1
	diver.pace=0

func _until(phase: int, ticks: int) -> bool:
	for i in ticks:
		await physics_frame
		if diver.dive==phase: return true
	return false

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("tide_diver_%d.cfg"%OS.get_process_id())
	for mode in ["stay","move","jump","strike","learn","canal","death"]:
		await _room(mode in ["learn","canal"],4 if mode=="canal" else 6)
		var hits: Array[bool]=[]
		diver.surfaced.connect(func(_source: float): hits.append(true))
		if not _expect(await _until(diver.Dive.SINK,14),"进入攻击范围后锁定潜袭落点 "+mode): continue
		var target: Vector2=diver.landing
		if mode=="move": _key(KEY_S,true)
		if not _expect(await _until(diver.Dive.SWIM,48),"真实潜行阶段以水纹代替站姿 "+mode): continue
		_expect(not diver.art.visible and diver.landing==target,"落点在潜行期间固定")
		if mode=="death":
			diver.receive_vent_hit(diver.hp)
			_expect(diver.dead and diver.art.visible and hits.is_empty(),"潜行中死亡恢复死亡动画并取消突刺")
			continue
		if mode=="strike":
			for i in 48:
				if absf(hero.position.x-diver.position.x)<115: break
				await physics_frame
			_tap(KEY_J)
			await _frames(35)
			_expect(diver.hp<diver.max_hp and diver.dive==diver.Dive.READY and diver.art.visible and hits.is_empty(),"朝水纹挥刀可打断潜袭")
			continue
		if mode in ["learn","canal"]:
			await _frames(29)
			_expect(diver.knows_grate and diver.opening_left>0 and diver.art.visible and hits.is_empty(),"格栅截住潜袭并让刺客失衡 "+mode)
			if mode=="canal": continue
			var used: Array[bool]=[]
			diver.opening_exploited.connect(func(): used.append(true))
			_tap(KEY_J)
			await _frames(25)
			_expect(used==[true],"可用 J 抓格栅截停破绽")
			diver.position=grate.position-Vector2(106,0)
			for i in 340:
				await physics_frame
				if diver.hit_grace<=0: break
			# Recreate the same approach with the same creature after its first cooldown.
			diver.position=grate.position-Vector2(106,0)
			diver.dive_rest=0
			diver.pace=0
			await _until(diver.Dive.SINK,15)
			_expect(diver.detour.is_finite(),"同一刺客再次接近时会预告绕栅路线")
			_expect(await _until(diver.Dive.RISE,150),"绕开格栅后能抵达预定落点")
			continue
		if mode=="move": _key(KEY_S,false)
		if not _expect(await _until(diver.Dive.RISE,90),"水纹移动到固定落点后才破水"): continue
		if mode=="jump": _tap(KEY_SPACE)
		if mode=="stay":
			_tap(KEY_M)
			await process_frame
			var frozen: float=diver.rise_left
			await _frames(14)
			_expect(paused and diver.rise_left==frozen,"大地图暂停破水预警")
			_tap(KEY_ESCAPE)
			await process_frame
		await _frames(28)
		if mode in ["stay","jump"]:
			_expect(hits==[true] and route.hp==route.MAX_HP-route.DUNGEONS[2].damage,"落点内只受一次突刺伤害")
		else:
			_expect(hits.is_empty() and route.hp==route.MAX_HP and diver.opening_left>0,"换线避开突刺后可反击 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[TIDE DIVER] failures=",failures)
	quit(1 if failures else 0)
