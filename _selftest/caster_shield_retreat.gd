extends "res://_selftest/caster_blink.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("caster_shield_retreat_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	for mode in ["front","mirror","flank","turned","tired","fire","occupied","break","pair"]:
		await _encounter()
		var side := -1 if mode=="mirror" else 1
		hero.position = hero.floor_bounds.get_center()
		hero.facing = side
		mage.position = hero.position+Vector2(side*55,0)
		for cover in get_nodes_in_group("dungeon_cover"): cover.position = hero.floor_bounds.position+Vector2(8,8)
		var guard = get_first_node_in_group("shield_bearers")
		for i in 25:
			await physics_frame
			if mage.telegraph>0: break
		if mode=="fire":
			var patch := preload("res://world/brambles.gd").new()
			current_scene.add_child(patch)
			patch.global_position = mage.global_position+Vector2(side*95,0)
			patch.ignite()
		_tap(KEY_J)
		for i in 100:
			await physics_frame
			if mage.escape_memory>0 and mage.hit_grace<0.12: break
		_expect(mage.escape_memory>0 and mage.telegraph<=0,"真刀打断初次施法 "+mode)
		guard.position = mage.position+Vector2(side*27,0)
		var site: Vector2 = guard.position+Vector2(side*42,0)
		guard.face = -side
		guard.pace = 4
		if mode in ["turned","tired"]:
			guard.guard_left = 0.2 if mode=="tired" else guard.HOLD
			if mode=="turned": guard.face = side
		else:
			guard.set_physics_process(true)
		var peer
		if mode=="pair":
			peer = current_scene._spawn(mage.position+Vector2(0,27),10,false)
			peer.escape_memory = 2
		for i in 50:
			await physics_frame
			if mage.blink_destination.is_finite(): break
		var shielded: bool = mode not in ["turned","tired","fire","pair"]
		_expect(mage.blink_destination.is_finite() and mage.echo.visible,"提前显示锁定的落点 "+mode)
		_expect(mage.blink_destination.is_equal_approx(site)==shielded and (mage.tell_text()=="移形至盾后")==shielded,"选择能实际掩护的落点 "+mode)
		if mode=="pair":
			_expect(peer.blink_destination.is_equal_approx(site) and mage.blink_destination.distance_to(site)>32,"同时读条的两个法师不会预告同一个落点")
		if not shielded: continue
		if mode=="occupied": get_nodes_in_group("fighter_targets")[0].position = site
		if mode=="flank":
			_key(KEY_A,true)
			await _frames(2)
			_key(KEY_A,false)
			_tap(KEY_K)
		var start: Vector2 = mage.global_position
		for i in 50:
			await physics_frame
			if not mage.blink_destination.is_finite(): break
		if mode=="occupied":
			_expect(mage.global_position==start and mage.opening_left>0,"落点被占时移形失败并露出破绽")
			continue
		_expect(mage.global_position.distance_to(site)<1,"移形落在最初的虚影位置 "+mode)
		var hp: int = mage.hp
		if mode=="flank":
			for i in 22:
				await physics_frame
				if hero.action==&"idle": break
			_key(KEY_F,true)
			await _frames(17)
			_expect(hero.absorb_target==mage and mage.pull_active,"穿过盾线，背后抓住刚落地的法师")
			_key(KEY_F,false)
		elif mode=="break":
			_tap(KEY_Z)
			await _frames(23)
			_expect(guard.airborne and mage.airborne and mage.hp<hp,"上挑从正面破盾，同时挑起盾后的法师")
		else:
			var contacts: Array[bool] = []
			guard.shield_contact.connect(func(broken:bool): contacts.append(broken))
			_tap(KEY_J)
			await _frames(15)
			_expect(contacts==[false] and mage.hp==hp,"正面普通追刀被盾面挡下 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CASTER SHIELD RETREAT] failures=",failures)
	quit(1 if failures else 0)
