extends "res://_selftest/panorama_rooms.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dusk_route_%d.cfg" % OS.get_process_id())
	route.travel_town(route.ARTISAN,route.MARKET)
	await _scene(route.MARKET)
	var market = current_scene
	var north_gate = market.exits.filter(func(gate): return gate.destination == route.WAYSTATION)[0]
	market.player.position = north_gate.position
	market._physics_process(0)
	if not _expect(await _scene(route.WAYSTATION),"灯市北门进入黑石营地"): quit(1); return
	var crews := [
		["mourn_digger","mourn_bones","mourn_lamp","mourn_rider","apophis"],
		["relic_wind","relic_guard","relic_frost","relic_ember","relic_light"]
	]
	for site in [7,8]:
		if not await _walk(KEY_D,route.DUSK_SELECT): quit(1); return
		var menu = current_scene
		_expect(menu.cards.size() == 2 and menu.dungeon_ids == [7,8],"王陵外围两座地下城")
		_click(menu.cards[site-7].get_center())
		_tap(KEY_J)
		if not _expect(await _scene(route.DUNGEONS[site].scene),"进入 "+route.DUNGEONS[site].title): quit(1); return
		var field = current_scene
		var seen := {}
		for room in ([0,1,2,1,3] if site == 7 else [0,1,2,3,4]):
			if route.room != room: _cross(field,room)
			_expect(field.camera_range.y-field.camera_range.x > 0,"可横向滚动")
			if site == 8:
				_expect(field.living == 1 and field.abyss_room == -1,"一殿一骑")
			for mob in get_nodes_in_group("fighter_targets"):
				if site == 8: _expect(mob.boss and mob.species == crews[1][room],"骑士顺序")
				if mob.species == "apophis": _expect(mob.boss and room == 3 and field.living == 1,"魔剑独守终室")
				_expect(mob.species in crews[site-7],"本地区怪物 "+mob.title)
				if seen.has(mob.species): continue
				seen[mob.species] = true
				for clip in [&"idle",&"walk",&"attack",&"hurt",&"death"]:
					_expect(mob.motion.has_clip(clip) and mob.motion.clips.get_frame_count(clip)>3,mob.species+" / "+clip)
				if mob.boss:
					_expect(mob.motion.has_clip(&"heavy"),"专属秘技动作")
					_test_rite(field,mob)
			_clear(field)
		_expect(seen.size()==5 and route.bounty_met,"五种怪物均可遇到，区域悬赏达成")
		var exit_gate = field.exits.filter(func(gate): return gate.room_target == -1)[0]
		field.player.position = exit_gate.position
		field._physics_process(0)
		if not _expect(await _scene(route.RESULT),"进入通关翻牌"): quit(1); return
		for frame in 45: await process_frame
		_tap(KEY_J)
		_expect(route.claimed_card == 0,"可领取通关奖励")
		for frame in 52: await process_frame
		_click(current_scene.ENTER.get_center())
		if not _expect(await _scene(route.DUSK_SELECT),"结算返回王陵外围"): quit(1); return
		_tap(KEY_ESCAPE)
		if not _expect(await _scene(route.WAYSTATION),"选图退出回到驿镇"): quit(1); return
	if not await _walk(KEY_A,route.MARKET): quit(1); return
	unload_current_scene()
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[DUSK REGION] failures=",failures)
	quit(1 if failures else 0)

func _test_rite(field, mob) -> void:
	var hero = field.player
	hero.position = mob.position+Vector2(-36,0)
	hero.facing = 1
	mob.face = -1
	mob.next_heavy = true
	mob.counter()
	_expect(mob.signature.visible and not mob.signature.zones.is_empty(),"蓄力与预警 "+mob.species)
	match mob.species:
		"relic_wind":
			mob.release_rite()
			_expect(mob.rush_left > 0 and mob.aim == Vector2.LEFT,"疾风定向冲刺")
		"relic_guard":
			var before: int = mob.hp
			_expect(not mob.receive_weapon_hit(8,1,0,mob.position.x-36) and mob.hp == before,"盾阵挡住正面")
			_expect(mob.receive_weapon_hit(8,-1,0,mob.position.x+36) and mob.hp < before,"绕背命中")
		"relic_frost","relic_ember","relic_light":
			_expect(is_instance_valid(mob.chamber),"骑士房间机制已挂载")
			mob.release_rite()
			_expect(mob.opening_left == 0,"释放重击后不自动进入破绽")
		"apophis":
			var first = mob.signature.zones[0].duplicate()
			mob.release_rite()
			mob._mark_cut(true)
			_expect(mob.followups == 1 and mob.signature.zones[0] != first,"血瞳两段剑痕异向")
