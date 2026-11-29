extends "res://_selftest/anvil_smith.gd"

var cart
var scout
var brute

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _track() -> void:
	for code in held.keys(): _key(code,false)
	await _setup(0)
	cart=current_scene.cart
	var party:=get_nodes_in_group("fighter_targets")
	scout=party[1]
	brute=party[3]
	smith.position=cart.position-Vector2(81,0)
	hero.position=cart.position+Vector2(69,0)
	brute.position=cart.position+Vector2(126,0)
	hero.facing=-1
	await _frames(2)

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_cart_lane_%d.cfg"%OS.get_process_id())
	for mode in ["jump","west","ground","ally","out_of_reach","dodge","busy","rail_end","parked"]:
		await _track()
		var side := -1 if mode=="west" else 1
		if mode=="west":
			smith._cancel_telegraph()
			cart.position.x+=64
			smith.position=cart.position+Vector2(81,0)
			hero.position=cart.position-Vector2(69,0)
			brute.position=cart.position-Vector2(126,0)
			smith.pace=0
			await _frames(2)
		var start: Vector2=cart.position
		if mode in ["ally","out_of_reach"]:
			smith._cancel_telegraph()
			smith.pace=0
			if mode=="ally": scout.position=start+Vector2(49,0)
			else: hero.position=start+Vector2(149,0)
			smith._physics_process(0.01)
			_expect(not smith.ramming_cart and smith.telegraph<=0,"车道有同伴或超出惯性滑程时另找角度 "+mode)
			continue
		if mode=="parked":
			smith._cancel_telegraph()
			smith.set_physics_process(false)
			_key(KEY_A,true)
			await _frames(28)
			_expect(hero.position.x-start.x>40,"落地时静止车身阻挡行走")
			_tap(KEY_SPACE)
			await _frames(46)
			_key(KEY_A,false)
			_expect(hero.position.x<start.x-38 and not cart.player_above and hero.elevation==0,"C可越过静止矿车，落地恢复正常碰撞")
			continue
		if mode in ["jump","west","ground"]:
			_expect(smith.tell_text()=="震锤推车 · C跳","锤匠确认车道后瞄准同轴玩家")
			while smith.telegraph>0: await physics_frame
			if mode!="ground":
				brute.position=start+Vector2(side*126,0)
				_tap(KEY_SPACE)
			for i in 130:
				await physics_frame
				if cart.speed!=0: break
			_expect(cart.speed*side>0,"锤匠震动矿车")
			var across := KEY_A if side>0 else KEY_D
			if mode!="ground":
				_key(across,true)
			await _frames(68)
			_key(across,false)
			if mode!="ground":
				_expect(route.hp==route.MAX_HP and (cart.position.x-hero.position.x)*side>0 and brute.hp<brute.max_hp,"实按空格穿过来车，车从身下滑过再撞后方怪物 "+mode)
			else:
				_expect(route.hp==route.MAX_HP-route.DUNGEONS[1].damage and cart.speed==0,"留在原地只挨一次正常撞击")
			continue
		smith._cancel_telegraph()
		smith.set_physics_process(false)
		smith.position=smith.bounds.end-Vector2(20,20)
		hero.position=start-Vector2(65,0)
		hero.facing=1
		scout.position=start+Vector2(108,0)
		scout.pace=5
		_tap(KEY_J)
		for i in 38:
			await physics_frame
			if cart.speed>0: break
		if mode=="rail_end":
			cart.position.x=cart.rail_start.x+cart.LENGTH-10
			scout.position=cart.position+Vector2(74,0)
			_expect(cart.escape_point(scout.position,scout.bounds,0)==Vector2.INF,"铁轨尽头以外的怪物无须让轨")
			continue
		if mode=="busy": scout.counter()
		scout.set_physics_process(true)
		var dodged:=false
		for i in 80:
			await physics_frame
			if scout.avoiding_cart: dodged=true
		if mode=="dodge":
			_expect(dodged and scout.hp==scout.max_hp and cart.position.x>start.x+70,"轻装怪看见来车能从轨旁让开")
		else:
			_expect(scout.hp<scout.max_hp and not dodged,"已经举刀的轻装怪会被车头撞断")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CART LANE] failures=",failures)
	quit(1 if failures else 0)
