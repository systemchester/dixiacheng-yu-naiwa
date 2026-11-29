extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_hook_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	for sample in ["catch","left","depth","jump","guard","pillar","interrupt","release","obstruct"]:
		route.dungeon = 2
		route.room = 1
		route.hp = route.MAX_HP
		change_scene_to_file(route.DUNGEONS[2].scene)
		await scene_changed
		var field = current_scene
		var player = field.player
		var mob
		for enemy in get_nodes_in_group("fighter_targets"):
			if enemy.has_signal("hook_contact"): mob = enemy
			else: enemy.set_physics_process(false)
		if not _expect(mob != null,"石闸泵房有锈链钩手"):
			quit(1)
			return
		var origin := Vector2(field.ROOM_SPAN,0)
		mob.position = origin+(Vector2(590,346) if sample == "pillar" else Vector2(164,365))
		if sample == "left": mob.position.x += 215
		mob.pace = 0
		player.position = mob.position+Vector2(93 if sample == "pillar" else 165,0)
		player.facing = -1
		if sample == "interrupt": player.position.x = mob.position.x+80
		if sample == "left":
			player.position.x = mob.position.x-165
			player.facing = 1
		var start: Vector2 = player.position
		await _frames(2)
		_expect(mob.telegraph > 0 and mob.swing_clip == &"cast" and mob.face == (-1 if sample == "left" else 1),"中距离进入可见的锁线前摇")
		var guards := []
		player.defended.connect(func(): guards.append(true))
		match sample:
			"depth": _key(KEY_S,true)
			"guard": _key(KEY_H,true)
			"pillar": player.position = origin+Vector2(777,346)
			"interrupt": _tap(KEY_J)
		await _frames(27)
		if sample == "interrupt":
			_expect(mob.hp < mob.max_hp and mob.telegraph == 0 and mob.chain_audio.stream == null,"J 在蓄力时命中，钩索没有出手")
		if sample == "jump": _tap(KEY_SPACE)
		if sample == "depth": _key(KEY_S,false)
		if sample in ["release","obstruct"]:
			for i in 32:
				await physics_frame
				if mob.chain == mob.Chain.REELING: break
			_expect(mob.chain == mob.Chain.REELING,"命中后开始收链")
			start = player.position
			if sample == "release":
				mob.receive_hit(1,1,0,false)
			else:
				var pillar = get_nodes_in_group("dungeon_cover")[1]
				pillar.position = start-Vector2(62,0)
		await _frames(62)
		if sample == "guard": _key(KEY_H,false)
		if sample in ["catch","left","jump"]:
			_expect(route.hp == route.MAX_HP-route.DUNGEONS[2].damage and absf(absf(start.x-player.position.x)-mob.PULL_LIMIT)<0.02,"左右钩中都只扣一次血并牵引限定距离")
			_expect(mob.chain_audio.stream == mob.CATCH_SOUND,"钩索命中使用收紧链条的音效")
		elif sample == "obstruct":
			_expect(start.x-player.position.x > 0 and start.x-player.position.x < 38,"收链途中玩家身体碰到石柱即停")
		elif sample == "release":
			_expect(player.position.is_equal_approx(start),"反击钩手立即停止牵引")
		else:
			_expect(route.hp == route.MAX_HP and mob.chain == mob.Chain.STOWED,sample+" 成功躲避、拦截或打断钩索")
			if sample == "guard": _expect(guards.size() == 1 and player.position == start,"正面 H 格挡挡钩且不会被拖动")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[HOOK] failures=",failures)
	quit(1 if failures else 0)
