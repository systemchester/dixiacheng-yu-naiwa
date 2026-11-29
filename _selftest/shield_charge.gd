extends "res://_selftest/charge_clash.gd"

var guard
var runner
var hero
var events: Array = []

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _line(front: bool) -> void:
	for k in held.keys(): _key(k,false)
	route.hp = route.MAX_HP
	var party := await _forest()
	guard = party[4]
	runner = party[3]
	hero = current_scene.player
	runner.position = Vector2(209,388)
	guard.position = Vector2(334,388)
	hero.position = guard.position+Vector2(-57 if front else 37,0)
	hero.facing = 1 if front else -1
	guard.set_physics_process(true)
	await _frames(2)
	_expect(guard.guard_left>0.8 and guard.face==(-1 if front else 1),"玩家站位使盾卫向预期一侧举盾")
	events.clear()
	runner.rush_clash.connect(func(mob,damage,impact): events.append([mob,damage,impact]))
	runner.pace=0
	runner.set_physics_process(true)
	for i in 10:
		await physics_frame
		if runner.telegraph > 0: break
	_expect(runner.telegraph>0 and runner.aim.x>0.98,"实际冲锋兵锁定玩家方向")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_shieldcharge_%d.cfg"%OS.get_process_id())
	for mode in ["front","back","stay","lowered"]:
		await _line(mode in ["front","stay"])
		var hp: int = guard.hp
		if mode=="lowered":
			guard.guard_left=0
			guard.guard_rest=3
			guard.set_physics_process(false)
		if mode!="stay":
			_key(KEY_W,true)
			await _frames(12)
			_key(KEY_W,false)
		for i in 75:
			await physics_frame
			if not events.is_empty(): break
		if not _expect(events.size()==1 and events[0][0]==guard,"冲锋只撞到一名盾卫并停下："+mode): continue
		if mode in ["front","stay"]:
			_expect(guard.hp==hp and guard.guard_left>0 and guard.block_flash>0 and events[0][2]==runner.ChargeImpact.BRACED and events[0][1]==0,"盾面正接冲锋，盾卫保持架势且无伤")
			_expect(runner.opening_left>1.2 and runner.rush_left==0 and current_scene.contact_audio.stream==current_scene.GUARD,"冲锋兵长时间失衡并响起盾牌格挡音")
			_expect((route.hp < route.MAX_HP)==(mode=="stay"),"躲开才不会先被冲锋擦中")
			if mode=="front":
				# Re-form the same approach after the collision, keeping the front shield up.
				guard.set_physics_process(false)
				hero.position=Vector2(277,388)
				runner.position=Vector2(209,388)
				runner.pace=0
				runner.opening_left=0
				var sidestepped := false
				for i in 120:
					await physics_frame
					if runner.checking_shield: sidestepped = true
					if runner.telegraph>0: break
				_expect(sidestepped and absf(runner.position.y-388)>10 and runner.telegraph>0,"同一名冲锋兵记住挡住自己的盾卫，换角度再起跑")
				await _frames(65)
				_expect(route.hp<route.MAX_HP and events.size()==1 and guard.hp==hp,"第二次斜冲命中玩家并避开盾牌")
		elif mode=="back":
			_expect(guard.hp==hp-events[0][1] and events[0][1]>0 and events[0][2]==runner.ChargeImpact.SHIELD_BROKEN,"冲锋撞盾背造成伤害并破盾")
			_expect(guard.guard_left==0 and guard.guard_rest>0 and guard.opening_left>1 and runner.opening_left>0 and route.hp==route.MAX_HP,"盾卫和冲锋兵同时露出破绽")
			var exploits: Array = []
			guard.opening_exploited.connect(func(): exploits.append(true))
			_key(KEY_S,true)
			await _frames(11)
			_key(KEY_S,false)
			_tap(KEY_J)
			await _frames(23)
			_expect(exploits.size()==1 and guard.opening_left==0,"折返 J 抓住破盾后的增伤窗口一次")
		else:
			_expect(events[0][2]==runner.ChargeImpact.BODY and guard.hp<hp and guard.opening_left==0,"收盾的普通身体碰撞只造成原冲撞效果")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SHIELD CHARGE] failures=",failures)
	quit(1 if failures else 0)
