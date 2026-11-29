extends "res://_selftest/anvil_smith.gd"

var cart
var hopper
var bystander

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _fixture(room: int) -> void:
	for code in held.keys(): _key(code,false)
	await _setup(room)
	cart=current_scene.cart
	hopper=current_scene.hopper
	bystander=get_nodes_in_group("fighter_targets")[3]
	hero.position=hopper.position
	smith.position=cart.position-Vector2(66,0)
	smith.pace=0

func _wait_drop() -> bool:
	for i in 240:
		await physics_frame
		if hopper.state==hopper.State.FALLING: return true
	return false

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("ore_hopper_%d.cfg"%OS.get_process_id())
	for mode in ["stay","bait","blade","west","interrupt","friend","blocked","clear"]:
		await _fixture(1 if mode in ["west","blade"] else 0)
		var foe_hp: int=bystander.hp
		var damage: int=route.DUNGEONS[1].damage
		if mode=="blade":
			smith.set_physics_process(false)
			smith.position=smith.bounds.end-Vector2(16,17)
			bystander.position=hopper.position
			hero.position=cart.position-Vector2(67,0)
			hero.facing=1
			_tap(KEY_J)
		elif mode=="west":
			cart.position.x=hopper.trip.x+66
			smith.position=cart.position+Vector2(66,0)
		elif mode=="bait":
			smith.position=cart.position+Vector2(-72,-44)
			await _frames(4)
			_expect(smith.seeking_cart,"锤匠发现站在矿斗下面的玩家会换线推车")
		elif mode in ["friend","blocked"]:
			bystander.position=hopper.position if mode=="friend" else Vector2(hopper.trip.x,cart.position.y)
			await _frames(21)
			_expect(not smith.aiming_at_cart and not smith.seeking_cart and hopper.state==hopper.State.LOADED,"同伴在落点或车道时放弃卸矿 "+mode)
			continue
		if mode!="blade":
			for i in 160:
				await physics_frame
				if smith.aiming_at_cart: break
			if not _expect(smith.aiming_at_cart and smith.tell_text()=="推车卸矿","锁定矿车并显示卸矿预警 "+mode): continue
		if mode=="interrupt":
			hero.position=smith.position+Vector2(36,0)
			hero.facing=-1
			_tap(KEY_J)
			await _frames(75)
			_expect(smith.hp<smith.max_hp and cart.speed==0 and hopper.state==hopper.State.LOADED,"举锤时被 J 打断，矿车和矿斗都保留")
			continue
		if not _expect(await _wait_drop(),"矿车实际越过轨道扳机才开始落矿 "+mode): continue
		_expect(route.hp==route.MAX_HP,"落矿预警阶段不会提前扣血")
		if mode=="bait":
			_key(KEY_D,true)
			await _frames(23)
			_key(KEY_D,false)
			bystander.position=hopper.position
		elif mode=="clear":
			for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
			await _frames(65)
			_expect(current_scene.living==0 and route.hp==route.MAX_HP,"清场解除尚未落地的矿石")
			route.room=1
			current_scene._room()
			_expect(current_scene.hopper.state==hopper.State.LOADED,"邻室矿斗独立")
			for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
			route.room=0
			current_scene._room()
			_expect(not current_scene.hopper.enabled and current_scene.hopper.state==hopper.State.EMPTY,"折返时用过的矿斗保持排空")
			continue
		elif mode=="stay":
			_tap(KEY_M)
			await process_frame
			var age: float=hopper.elapsed
			await _frames(15)
			_expect(paused and hopper.elapsed==age,"大地图暂停落矿倒计时")
			_tap(KEY_ESCAPE)
			await process_frame
		await _frames(65)
		if mode in ["bait","blade"]:
			_expect(bystander.hp==foe_hp-hopper.DAMAGE and route.hp==route.MAX_HP,"圈内追兵承受一次落矿，圈外玩家安全 "+mode)
		else:
			_expect(route.hp==route.MAX_HP-damage,"停在落点只受到一次副本伤害 "+mode)
		hopper.on_axle_moved(hopper.trip.x-1,hopper.trip.x+1)
		_expect(hopper.state==hopper.State.EMPTY,"空斗不会再次触发")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ORE HOPPER] failures=",failures)
	quit(1 if failures else 0)
