extends "res://_selftest/journey_route.gd"

var field
var hero
var boss

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _room() -> void:
	var data: Dictionary = route.DUNGEONS[0]
	route.room = data.element_room
	route.hp = route.MAX_HP
	change_scene_to_file(data.scene)
	await scene_changed
	field = current_scene
	hero = field.player
	boss = field.hud.boss_actor

func _cast(side: int) -> Array:
	hero.position = hero.floor_bounds.get_center()-Vector2(side*86,0)
	boss.position = hero.position+Vector2(side*172,0)
	hero.facing = side
	boss.face = -side
	boss.pace = 0
	for i in 140:
		await physics_frame
		if not boss.pending.is_empty(): break
	boss.pace = 20
	return boss.pending.duplicate()

func _ordinary(side: int, hit_last: bool, double: bool) -> void:
	var shots: Array = await _cast(side)
	if not _expect(shots.size()==(2 if double else 1) and not shots[0].has_signal("aim_locked"),"正常施法仍为定点落雷"): return
	var hp_before: int = route.hp
	if hit_last:
		hero.position = shots.back().global_position
	else:
		_key(KEY_W,true)
		await _frames(26)
		_key(KEY_W,false)
	for i in 170:
		await physics_frame
		if not is_instance_valid(shots.back()): break
	_expect((route.hp<hp_before)==hit_last,"按整轮实际命中统计，不把双雷算作两轮")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_storm_%d.cfg" % OS.get_process_id())
	route.dungeon=0
	for sample in ["bait","stay","half","cancel","room"]:
		await _room()
		var side := -1 if sample=="half" else 1
		if sample=="half": boss.receive_vent_hit(ceili(boss.max_hp*0.52))
		await _ordinary(side,false,sample=="half")
		_expect(boss.missed_volleys==1,"躲开整轮后累计一次")
		if sample=="half":
			await _ordinary(side,true,true)
			_expect(boss.missed_volleys==0,"第二道雷命中也会清空落空记录")
			await _ordinary(side,false,true)
		await _ordinary(side,false,sample=="half")
		_expect(boss.missed_volleys==2,"连续躲开两轮")
		var marks: Array = await _cast(side)
		if not _expect(marks.size()==1 and marks[0].has_signal("aim_locked") and boss.cast_tell=="追踪引雷","哥布林自行改变瞄准策略 "+sample): continue
		var mark: Node2D = marks[0]
		var hp_before: int = route.hp
		var boss_before: int = boss.hp
		if sample=="cancel" or sample=="room":
			if sample=="cancel": boss.receive_vent_hit(boss.hp)
			else: field._room()
			await _frames(95)
			_expect(not is_instance_valid(mark) and route.hp==hp_before,"施法者死亡或房间重建会移除追踪雷 "+sample)
			continue
		var start := mark.global_position
		var run_key := KEY_D if side==1 else KEY_A
		_key(KEY_SHIFT,true)
		_key(run_key,true)
		for i in 60:
			await physics_frame
			if absf(hero.position.x-boss.position.x)<13: break
		_key(KEY_SHIFT,false)
		_key(run_key,false)
		if sample=="bait":
			_tap(KEY_M)
			var here := mark.global_position
			var remaining: float = mark.wait_left
			await _frames(36)
			_expect(paused and not mark.locked and mark.global_position==here and mark.wait_left==remaining,"地图暂停冻结追踪与锁定时钟")
			_tap(KEY_M)
		for i in 90:
			await physics_frame
			if mark.locked: break
		var lock_at := mark.global_position
		_expect(mark.locked and start.distance_to(lock_at)>120 and lock_at.distance_to(boss.global_position)<30,"按方向跑动把雷圈带到施法者脚下 "+sample)
		var prey = field._spawn(lock_at+Vector2(0,7),8,false)
		prey.set_physics_process(false)
		var outsider = field._spawn(lock_at+Vector2(0,40),8,false)
		outsider.set_physics_process(false)
		var high = field._spawn(lock_at,8,false)
		high.set_physics_process(false)
		high.air_elevation=200
		var damage: int = roundi(2*route.DUNGEONS[0].damage*route.TIERS[route.difficulty].damage)
		if sample!="stay": _tap(KEY_K)
		await _frames(12)
		_expect(mark.global_position==lock_at and not mark.spent,"锁定后有时间后跳，雷圈不再追人")
		for i in 50:
			await physics_frame
			if boss.hp<boss_before: break
		_expect(boss.hp==boss_before-damage and boss.opening_left>0 and not boss.has_super_armor(),"引雷命中施法者并形成破绽")
		_expect(prey.hp==maxi(0,prey.max_hp-damage) and outsider.hp==outsider.max_hp and high.hp==high.max_hp,"仅伤害雷圈内且高度相交的地面目标")
		_expect((route.hp<hp_before)==(sample=="stay"),"带离落点免伤，留在圈内自己也中雷 "+sample)
		if sample=="bait":
			# Clear the two test bodies in front of the boss so the grab can reach him.
			for other in [prey,outsider,high]: other.position = hero.floor_bounds.end-Vector2(6,6)
			_key(KEY_SHIFT,true)
			_key(run_key,true)
			for i in 75:
				await physics_frame
				if absf(hero.position.x-boss.position.x)<54: break
			_key(run_key,false)
			_key(KEY_SHIFT,false)
			_key(KEY_F,true)
			for i in 22:
				await physics_frame
				if hero.absorb_target==boss: break
			_expect(hero.absorb_target==boss and boss.pull_active,"后跳引雷后实跑近身抓住哥布林")
			_key(KEY_F,false)
		await _frames(70)
		_expect(prey.hp==maxi(0,prey.max_hp-damage) and boss.missed_volleys==0,"一次雷击只结算一次，追踪后恢复普通模式")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[STORM MARK] failures=",failures)
	quit(1 if failures else 0)
