extends "res://_selftest/journey_route.gd"

var hook
var gate
var hero
var catches: Array[Vector2] = []

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _room(room: int) -> void:
	for k in held.keys(): _key(k,false)
	route.hp=route.MAX_HP
	route.room=room
	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	hero=current_scene.player
	gate=current_scene.sluice
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		if mob.has_signal("wheel_caught"): hook=mob
		else: mob.position=hero.floor_bounds.end-Vector2(24,12)
	var side: int=-gate.direction
	hook.position=gate.wheel_feet()+Vector2(side*145,-6)
	hero.position=gate.wheel_feet()+Vector2(side*59,-6)
	hero.facing=side
	await _frames(42)
	catches.clear()
	hook.wheel_caught.connect(func(at: Vector2): catches.append(at))
	hook.pace=0
	hook.set_physics_process(true)
	await _frames(3)
	_expect(hook.telegraph>0 and hook.swing_clip==&"cast","钩手朝阀轮前的玩家甩链")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_hook_wheel_%d.cfg"%OS.get_process_id())
	for mode in ["counter","water","block","catch","pillar","closed","pause"]:
		await _room(4 if mode=="water" else 1)
		var start: Vector2=hero.position
		if mode=="block": _key(KEY_H,true)
		elif mode!="catch":
			_key(KEY_S,true)
			await _frames(12)
			_key(KEY_S,false)
		if mode=="pillar":
			var pillar=get_nodes_in_group("dungeon_cover")[1]
			pillar.position=gate.wheel_feet()+Vector2(32,-6)
		if mode=="closed": gate.disarm()
		for i in 95:
			await physics_frame
			if not catches.is_empty(): break
		if mode in ["block","catch","pillar","closed"]:
			_expect(catches.is_empty() and gate.phase in [gate.Phase.QUIET,gate.Phase.OFF],"先遇玩家、掩体或已停用的阀轮不会开闸："+mode)
			_expect((route.hp<route.MAX_HP)==(mode=="catch"),"命中与防御结算正确："+mode)
			if mode=="block": _expect(hero.position==start,"H 挡钩后玩家保持原位")
			continue
		_expect(catches==[gate.wheel_feet()] and hook.chain==hook.Chain.SNAGGED and gate.phase==gate.Phase.RISING and route.hp==route.MAX_HP,"钩中轮轴，玩家无伤，水闸完整预警")
		if mode=="counter":
			_key(KEY_W,true)
			await _frames(10)
			_key(KEY_W,false)
			var rewards: Array=[]
			hook.opening_exploited.connect(func(): rewards.append(true))
			_tap(KEY_J)
			await _frames(22)
			_expect(rewards==[true] and hook.chain==hook.Chain.STOWED and hook.hp<hook.max_hp,"折返 J 命中破绽并让钩手松链")
		elif mode=="pause":
			_tap(KEY_M)
			var window: float=hook.opening_left
			var clock: float=gate.remaining
			await _frames(20)
			_expect(paused and hook.opening_left==window and gate.remaining==clock,"暂停冻结水闸和脱钩倒计时")
			_tap(KEY_ESCAPE)
		else:
			var carried
			for ally in get_nodes_in_group("fighter_targets"):
				if ally!=hook and not ally.has_signal("shield_contact"): carried=ally; break
			carried.position=gate.global_position
			var initial_x: float=carried.position.x
			await _frames(75)
			_expect(gate.phase==gate.Phase.FLOWING and (carried.position.x-initial_x)*gate.direction>15,"真水流冲走水道上的怪物")
			hook.set_physics_process(false)
			for i in 240:
				await physics_frame
				if gate.ready_to_turn(): break
			hook.position=gate.wheel_feet()+Vector2(-145,-6)
			hero.position=gate.wheel_feet()+Vector2(-59,-6)
			hook.pace=0
			hook.set_physics_process(true)
			var initial: Vector2=hook.position
			for i in 52:
				await physics_frame
				if hook.avoiding_wheel or hook.telegraph>0: break
			_expect(hook.last_wheel==gate and hook.avoiding_wheel and hook.position.x>initial.x and hook.telegraph==0,"再遇同一只可用阀轮时收钩逼近")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[HOOK SLUICE] failures=",failures)
	quit(1 if failures else 0)
