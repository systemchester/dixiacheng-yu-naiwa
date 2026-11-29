extends "res://_selftest/boss_breakfall.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _ring(tier: int,offset: Vector2) -> void:
	for k in held.keys(): _key(k,false)
	route.difficulty = tier
	await _room(2)
	hero.position = boss.position+offset
	boss.pace = 0
	boss.next_heavy = true
	for i in 16:
		await physics_frame
		if boss.telegraph > 0: break
	_expect(boss.telegraph>0.4 and boss.signature.visible and not boss.signature.inner_echo,"第一击从完整的环形预警开始")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_echo_%d.cfg"%OS.get_process_id())
	for mode in ["normal","outside","stay","move","jump","counter","gap","pause","nightmare","crowd"]:
		var tier := 4 if mode=="nightmare" else (0 if mode=="normal" else 1)
		await _ring(tier,Vector2(-145,-40) if mode=="outside" else Vector2(-38,0))
		var center: Vector2 = boss.signature.global_position
		await _frames(30)
		if mode in ["normal","outside"]:
			_expect(boss.echo_stage==boss.Echo.NONE and boss.opening_left>0 and route.hp==route.MAX_HP,"正常取得躲避破绽："+mode)
			continue
		_expect(boss.echo_stage==boss.Echo.WAIT and route.hp==route.MAX_HP and boss.opening_left==0,"站进钟心躲过第一击，守卫开始收钟")
		if mode=="gap":
			_tap(KEY_J)
			await _frames(56)
			_expect(boss.echo_stage==boss.Echo.NONE and boss.hp<boss.max_hp and route.hp==route.MAX_HP,"两段之间抢攻可阻止余震")
			continue
		if mode=="crowd":
			var allies := get_nodes_in_group("fighter_targets").filter(func(m): return m != boss)
			allies[0].telegraph=0.45
			allies[1].telegraph=0.45
			await _frames(32)
			_expect(boss.echo_stage==boss.Echo.NONE and boss.opening_left>0 and route.hp==route.MAX_HP,"已有两只小怪准备出手时守卫收招，留下破绽")
			continue
		for i in 32:
			await physics_frame
			if boss.echo_stage==boss.Echo.CAST: break
		_expect(boss.echo_stage==boss.Echo.CAST and boss.telegraph>0.43 and boss.signature.inner_echo and boss.signature.contains_point(hero.position),"第二击独立预警，原钟心变为危险区")
		match mode:
			"move": _key(KEY_W,true)
			"jump": _tap(KEY_SPACE)
			"counter": _tap(KEY_J)
			"pause":
				_tap(KEY_M)
				var left: float=boss.telegraph
				await _frames(22)
				_expect(paused and boss.telegraph==left and route.hp==route.MAX_HP,"小地图冻结余震倒计时")
				_tap(KEY_ESCAPE)
		await _frames(35)
		_expect(boss.echo_stage==boss.Echo.NONE and center.is_equal_approx(boss.signature.global_position),"余震没有追踪换线后的玩家")
		if mode in ["stay","pause","nightmare"]:
			_expect(route.hp==route.MAX_HP-roundi(route.DUNGEONS[2].damage*2*route.TIERS[tier].damage),"留在内圈只受到所属难度的第二击伤害")
		else:
			_expect(route.hp==route.MAX_HP and boss.opening_left>0,"走位、跳跃或抢招能获得反击破绽："+mode)
		if mode=="counter": _expect(boss.hp<boss.max_hp and route.counter_hits>0,"近身 J 打断第二段计入破招")
		if mode=="move":
			_key(KEY_W,false)
			hero.position = boss.position+Vector2(-38,0)
			boss.opening_left=0
			boss.pace=0
			boss.recovery_left=0
			boss.next_heavy=true
			await _frames(32)
			_expect(boss.echo_stage==boss.Echo.NONE and boss.opening_left>0,"冷却期间再躲入钟心不会连发余震")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BELL ECHO] failures=",failures)
	quit(1 if failures else 0)
