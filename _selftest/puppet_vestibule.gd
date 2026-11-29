extends "res://_selftest/panorama_rooms.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_puppet_%d.cfg" % OS.get_process_id())
	route.travel_town(route.MARKET,route.PORT)
	await _scene(route.PORT)
	if not await _walk(KEY_D,route.TIDE_SELECT): quit(1); return
	var menu = current_scene
	_click(menu.cards.back().get_center())
	_expect(menu.selected == 6,"点击人偶玄关封面")
	_tap(KEY_A)
	_expect(menu.selected == 5,"从玄关返回潮心圣殿")
	_tap(KEY_D)
	_tap(KEY_J)
	if not _expect(await _scene(route.PUPPET_SCENE),"从码头云鲸航线进入人偶玄关"): quit(1); return
	var field = current_scene
	var music = root.get_node("Music")
	for i in 40: await physics_frame
	var song: AudioStreamOggVorbis = load("res://art/bgm/puppet_vestibule.ogg")
	_expect(song.loop and song.get_length()>5 and music.stream == song and music.playing,"指定曲目已播放并开启循环")
	var artwork := {}
	for room_id in [0,1,2,1,3]:
		if route.room != room_id: _cross(field,room_id)
		var bg: Texture2D = field.get_node("Backdrop").texture
		artwork[bg.resource_path] = true
		_expect(bg.get_size() == Vector2(1920,540) and field.camera_range.y-field.camera_range.x == 960,"房间有两屏滚动范围")
		_expect(music.playing and music.stream == song,"换房沿用同一首音乐")
		if room_id == 1 and field.living > 0:
			var mobs := get_nodes_in_group("fighter_targets")
			for mob in mobs:
				if not mob.has_signal("wire_set"): continue
				mob.target_site = field.player.position + Vector2(80,0)
				mob.placing = true
				mob._cast(false)
				if _expect(is_instance_valid(mob.wire),"牵线偶师布索"):
					mobs[0].position = mob.wire.position
					mob.wire._physics_process(0.51)
			_expect(route.bounty_met,"工坊绊索击中敌人完成悬赏")
			route.hp = 105
		if room_id == 2: _expect(route.hp == 150,"静偶藏室恢复45生命")
		if room_id == 3:
			_expect(field.hud.boss_name == "悬丝铁偶王","剧场首领登场")
			if "--puppet-preview" in OS.get_cmdline_user_args():
				field.player.position.x = field.hud.boss_actor.position.x - 260
				field._physics_process(0)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("dnf_puppet_stage.png"))
		_clear(field)
	_expect(artwork.size() == 4,"四个房间使用各自场景")
	for gate in field.exits:
		if gate.room_target == -1:
			field.player.position = gate.position
			field._physics_process(0)
			break
	if not _expect(await _scene(route.RESULT) and route.won,"击败首领后进入通关翻牌"): quit(1); return
	for i in 45: await process_frame
	_tap(KEY_J)
	_expect(route.claimed_card == 0 and route.weapon_rank(7) == 1,"翻牌取得日冕圣剑")
	for i in 52: await process_frame
	_tap(KEY_ESCAPE)
	_expect(await _scene(route.PORT),"结算返回潮汐码头")
	unload_current_scene()
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[PUPPET] failures=",failures)
	quit(1 if failures else 0)
