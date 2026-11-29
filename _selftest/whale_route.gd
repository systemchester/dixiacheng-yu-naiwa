extends "res://_selftest/panorama_rooms.gd"

func _capture(name_: String) -> void:
	if "--whale-preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("dnf_whale_"+name_+".png"))

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_whale_%d.cfg" % OS.get_process_id())
	route.travel_town(route.MARKET,route.PORT)
	await _scene(route.PORT)
	var artwork := {}
	var crews := [["hook_acolyte","red_octopus","wind_anchor","sail_gull"],["coral_acolyte","ink_octopus","heart_oracle","coral_hippo"]]
	for site in [4,5]:
		var seen := {}
		var crew: Array = crews[site-4]
		if not await _walk(KEY_D,route.TIDE_SELECT): quit(1); return
		var menu = current_scene
		_expect(menu.tide_route and menu.cards.size() == 3 and menu.dungeon_ids == [4,5,6],"码头东门列出鲸背风港、潮心圣殿和人偶玄关")
		if site == 4:
			await _capture("chart")
			_click(menu.cards[0].get_center())
		else:
			_tap(KEY_D)
		_expect(menu.selected == site,"鼠标与键盘都能选到对应封面")
		_tap(KEY_J)
		if not _expect(await _scene(route.DUNGEONS[site].scene),"进入选中的鲸背副本"): quit(1); return
		var field = current_scene
		for room_id in [0,1,2,1,3]:
			if route.room != room_id: _cross(field,room_id)
			var art: Texture2D = field.get_node("Backdrop").texture
			artwork[art.resource_path] = true
			for mob in get_nodes_in_group("fighter_targets"):
				_expect(mob.species in crew and (mob.species == crew[2]) == mob.boss,"敌人使用本航线的怪物与首领美术")
				if seen.has(mob.species): continue
				seen[mob.species] = true
				for clip in [&"idle",&"walk",&"attack",&"hurt",&"death"]:
					_expect(mob.motion.has_clip(clip) and mob.motion.clips.get_frame_count(clip)>2,"独立动作序列 "+mob.species+" / "+str(clip))
			_expect(art.get_size() == Vector2(1920,540) and field.camera_range.y-field.camera_range.x == 960,"全景覆盖两屏且可以滚动")
			if room_id == 0: await _capture("room_%d" % site)
			if room_id == 1 and site == 5:
				for mob in get_nodes_in_group("fighter_targets"):
					if mob.has_signal("heal_interrupted") and mob.title == "符铃祭司": mob.heal_interrupted.emit()
			if room_id == 3: _expect(field.hud.boss_name == route.DUNGEONS[site].boss,"首领在指定地图出现")
			_clear(field)
		_expect(seen.size() == crew.size(),"三个小怪种类和专属首领都在副本实际出场")
		_expect(route.bounty_met,"新航线悬赏可以达成")
		var exit_gate = field.exits.filter(func(gate): return gate.room_target == -1)[0]
		field.player.position = exit_gate.position
		field._physics_process(0)
		if not _expect(await _scene(route.RESULT) and route.won,"清场后从东门进入翻牌结算"): quit(1); return
		for frame in 45: await process_frame
		_tap(KEY_J)
		_expect(route.claimed_card == 0 and route.weapon_rank(site+1) == 1,"奖励写入本次副本对应的武器")
		for frame in 52: await process_frame
		_click(current_scene.ENTER.get_center())
		if not _expect(await _scene(route.TIDE_SELECT),"点击结算按钮回到云鲸航线选图"): quit(1); return
		_expect(current_scene.selected == site and current_scene.selected_tier == route.difficulty,"选中刚通关的鲸背副本及难度")
		_tap(KEY_ESCAPE)
		if not _expect(await _scene(route.PORT),"从航线选图返回潮汐码头"): quit(1); return
	_expect(artwork.size() == 8,"八间房各有独立地图")
	route.travel_town(route.STREET,route.SELECT)
	await _scene(route.SELECT)
	_expect(current_scene.selected == 0 and current_scene.cards.size() == 4 and current_scene.dungeon_ids == [0,1,2,3],"街区入口列出四个内陆副本")
	unload_current_scene()
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[WHALE ROUTE] failures=",failures)
	quit(1 if failures else 0)
