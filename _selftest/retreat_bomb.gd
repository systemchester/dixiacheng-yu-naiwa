extends "res://_selftest/furnace_cover.gd"

var bomber
var guard

func setup() -> void:
	for key in held.keys(): _key(key,false)
	await room()
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.has_signal("bomb_thrown"): bomber=mob
		if mob.charger: guard=mob
	var center: Vector2 = hero.floor_bounds.position+Vector2(249,81)
	boss.position=center
	hero.position=center+Vector2(80,0)
	hero.facing=-1
	boss.pace=0
	for i in 65:
		await physics_frame
		if hero.action==&"down": break
	_expect(hero.action==&"down","巨像喷火实际造成倒地")
	boss.set_physics_process(false)
	boss.position=hero.floor_bounds.end-Vector2(40,10)
	_key(KEY_V,true)
	for i in 25:
		await physics_frame
		if hero.action==&"rebound": break
	bomber.position=hero.position+Vector2(170,0)
	bomber.pace=0

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_retreat_%d.cfg"%OS.get_process_id())
	for mode in ["hold","marked","other_side","bat","ally","wall","hidden","interrupt","pause"]:
		await setup()
		var feet: Vector2=hero.position
		var first := feet-Vector2(88,0)
		var before: int=route.hp
		if mode=="ally": guard.position=first
		if mode=="wall": stone.position=first+Vector2(36,0)
		if mode=="hidden": stone.position=feet+Vector2(69,0)
		bomber.set_physics_process(true)
		await frames(2)
		if mode=="hidden":
			_expect(bomber.telegraph==0 and not bomber.cutting_retreat,"看不见起身点时放弃预判")
			continue
		var mark: Vector2=bomber.landing
		_expect(bomber.tell_text()=="封住退路" and bomber.telegraph>0.4 and hero.action==&"rebound","实际受身触发投手锁定出口 "+mode)
		if mode in ["wall","ally"]:
			_expect(is_equal_approx(mark.x,feet.x) and absf(mark.y-feet.y)>40,"有石柱或同伴占位就选择另一条可走路线 "+mode)
			continue
		_expect(mark.is_equal_approx(first),"先封远离投手的一侧")
		if mode=="interrupt":
			bomber.receive_weapon_hit(12,-1,0,feet.x)
			await frames(70)
			_expect(not bomber.cutting_retreat and get_nodes_in_group("incoming_oil_bombs").is_empty(),"受击中断封路")
			continue
		if mode=="pause":
			_tap(KEY_M)
			await frames(2)
			var left: float=bomber.telegraph
			await frames(18)
			_expect(paused and is_equal_approx(bomber.telegraph,left) and bomber.landing==mark,"暂停保留落点与蓄力")
			_tap(KEY_ESCAPE)
		var bomb
		for i in 40:
			await physics_frame
			var incoming:=get_nodes_in_group("incoming_oil_bombs")
			if not incoming.is_empty():
				bomb=incoming[0]
				break
		if not _expect(is_instance_valid(bomb) and bomb.position==mark,"油弹实际飞往标记"): continue
		if mode=="bat":
			_key(KEY_V,false)
			_key(KEY_A,true)
			await frames(10)
			_key(KEY_A,false)
			_key(KEY_D,true)
			await frames(3)
			_key(KEY_D,false)
			while bomb.elapsed<bomb.fuse*0.50: await physics_frame
			_tap(KEY_J)
			await frames(13)
			_expect(bomb.return_direction==1 and bomber.lead_next_throw and bomb.position.x>feet.x+100,"起身后面朝来弹，真实 J 击回投手方向")
			continue
		if mode in ["marked","other_side"]:
			_key(KEY_V,false)
			var key := KEY_A if mode=="marked" else KEY_D
			_key(key,true)
			for i in 40:
				await physics_frame
				if absf(hero.position.x-feet.x)>=84: break
			_key(key,false)
		for i in 65:
			if bomb.fired: break
			await physics_frame
		_expect(route.hp==before-(route.DUNGEONS[1].damage if mode=="marked" else 0),"起身进入圈只受一击，留在原地或换边安全 "+mode)
		_expect(not bomber.lead_next_throw,"封路未伤人不误判为投掷失准")
	for key in held.keys(): _key(key,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[RETREAT BOMB] failures=",failures)
	quit(1 if failures else 0)
