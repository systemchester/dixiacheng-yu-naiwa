extends "res://_selftest/earth_wave.gd"

func _ready_room(boss_room := false) -> void:
	for key in held.keys(): _key(key,false)
	await _room(boss_room)
	hero.position = hero.floor_bounds.get_center()
	for cover in get_nodes_in_group("dungeon_cover"):
		cover.position = hero.floor_bounds.position+Vector2(25,10)

func _rush(side: int) -> void:
	var key := KEY_D if side==1 else KEY_A
	_key(KEY_SHIFT,true)
	_key(key,true)
	await _frames(3)
	_tap(KEY_4)
	await _frames(2)
	_key(key,false)
	_key(KEY_SHIFT,false)
	_expect(hero.action==&"ghost_flash" and hero.cooldown_left(&"ghost_flash")>6 and hero.cooldown_left(&"ghost_slash")==0,"疾跑 4 进入独立冷却，保留普通鬼斩")

func _contact() -> void:
	for i in 50:
		await physics_frame
		if hero.last_frame>=2: break

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("ghost_flash_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	for side in [-1,1]:
		await _ready_room()
		var near = party[0]
		var far = party[1]
		near.position = hero.position+Vector2(side*66,0)
		far.position = hero.position+Vector2(side*182,0)
		party[2].position = near.position+Vector2(0,54)
		party[3].position = near.position
		party[3].air_elevation = 145
		var cuts: Array[int] = []
		near.struck.connect(func(amount): cuts.append(amount))
		far.struck.connect(func(amount): cuts.append(amount))
		await _rush(side)
		var start: Vector2 = hero.position
		_expect(cuts.is_empty(),"收刀前摇不结算伤害")
		await _contact()
		_expect(cuts.size()==2 and hero.cut_connected and is_equal_approx((hero.position.x-start.x)*side,hero.GHOST_FLASH_REACH),"一次穿过两名同线敌人，每人只挨一刀")
		var echoes: Array = hero.get_children().filter(func(n): return n is Sprite2D and n.top_level)
		_expect(echoes.size()==3 and is_equal_approx(echoes[0].global_position.x,start.x),"三道残影沿真实位移展开，第一道留在起点")
		_expect(party[2].hp==500 and party[3].hp==500,"错线与高空目标避开刀路")
		_key(KEY_A if side==1 else KEY_D,true)
		_key(KEY_F,true)
		await _frames(17)
		_expect(hero.facing==-side and hero.absorb_target==far and far.pull_active,"穿身后可回头抓住末端目标")

	for mode in ["wall","shield","interrupt","empty","edge","boss"]:
		await _ready_room(mode=="boss")
		var front = party[0]
		front.position = hero.position+Vector2(150,0)
		var wall = get_nodes_in_group("dungeon_cover")[0]
		var guard = party[4]
		var blocked: Array[bool] = []
		var boss
		match mode:
			"wall":
				wall.position = hero.position+Vector2(95,0)
				wall.hp = 1
			"shield":
				guard.position = hero.position+Vector2(157,0)
				front.position = guard.position+Vector2(36,0)
				guard.face = -1
				guard.set_physics_process(true)
				guard.shield_contact.connect(func(broken): blocked.append(broken))
			"empty": front.position.y+=52
			"edge":
				hero.position.x = hero.floor_bounds.end.x-58
			"boss":
				boss = party.filter(func(m): return m.boss).front()
				boss.position = hero.position+Vector2(103,0)
		await _rush(1)
		var before: Vector2 = hero.position
		if mode=="interrupt": hero.take_hit(before.x+50,false)
		await _frames(21)
		match mode:
			"wall": _expect(hero.position.x<wall.position.x and front.hp==500 and wall.hp<=0,"木栅截停并承受这一刀，栅后敌人安全")
			"shield": _expect(blocked==[false] and hero.position.x<guard.position.x and guard.hp==500 and front.hp==500 and not hero.cut_connected,"盾卫看到收刀后架盾，拦住冲刺并保护队友")
			"interrupt": _expect(hero.action!=&"ghost_flash" and absf(hero.position.x-before.x)<45 and front.hp==500,"前摇被打断就不再穿身出刀")
			"empty":
				_tap(KEY_F)
				await _frames(2)
				_expect(hero.action==&"ghost_flash" and not hero.cut_connected,"空挥无法提前接抓")
			"edge": _expect(is_equal_approx(hero.position.x,hero.floor_bounds.end.x),"穿身停在房间边界")
			"boss": _expect(boss.hp<500 and boss.has_super_armor() and not boss.airborne and boss.hurt_left==0,"霸体首领承伤并保持行动")
	await _ready_room()
	party[0].position = hero.position+Vector2(92,0)
	_key(KEY_D,true)
	_key(KEY_SHIFT,true)
	await _frames(2)
	_tap(KEY_J)
	for i in 30:
		await physics_frame
		if hero.cut_connected: break
	_key(KEY_D,false)
	_key(KEY_SHIFT,false)
	_tap(KEY_4)
	await _frames(2)
	_expect(hero.action==&"ghost_flash","疾跑二连命中后松开方向仍可接 4")
	await _frames(72)
	_tap(KEY_A)
	_key(KEY_A,true)
	await _frames(3)
	_tap(KEY_4)
	await _frames(3)
	_expect(hero.sprinting and hero.cooldown_left(&"ghost_flash")>0 and hero.cooldown_left(&"ghost_slash")==0,"双击疾跑同样读鬼影闪冷却，不消耗站定鬼斩")
	_key(KEY_A,false)
	await _frames(2)
	_tap(KEY_4)
	await _frames(3)
	_expect(hero.action==&"ghost_slash","站定仍能在鬼影闪冷却时出鬼斩")
	await _ready_room()
	_key(KEY_D,true)
	_key(KEY_SHIFT,true)
	await _frames(2)
	_tap(KEY_J)
	await _frames(2)
	_key(KEY_D,false)
	_key(KEY_SHIFT,false)
	for i in 85:
		await physics_frame
		if hero.last_frame==hero.sprite.sprite_frames.get_frame_count(&"quick_pair")-1: break
	_tap(KEY_4)
	await _frames(48)
	_expect(hero.action==&"idle" and hero.cooldown_left(&"ghost_flash")==0,"跑攻最后一帧挥空时按 4，收招后不会误放")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[GHOST FLASH] failures=",failures)
	quit(1 if failures else 0)
