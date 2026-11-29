extends "res://_selftest/journey_route.gd"

func _last_line(kiri) -> void:
	_tap(KEY_J)
	for i in range(1,kiri.dialogue.size()): _tap(KEY_J)

func _reload_save() -> bool:
	route.records = ConfigFile.new()
	return route.records.load(route.records_path) == OK

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_kiri_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	change_scene_to_file(route.ARTISAN)
	await scene_changed
	var kiri = current_scene.get_node("Actors/Kiri")
	_expect(route.forge_quest == route.ForgeQuest.AVAILABLE,"旧存档默认可接委托")
	await _walk_right_to(kiri.position.x-36)
	_last_line(kiri)
	_tap(KEY_J)
	_expect(not kiri.talking and route.forge_quest == route.ForgeQuest.AVAILABLE,"J 可暂缓接取")
	_last_line(kiri)
	_tap(KEY_ENTER)
	_expect(_reload_save() and route.forge_quest == route.ForgeQuest.ACTIVE,"回车接取并存档")
	_tap(KEY_J)
	_tap(KEY_M)
	_expect(paused and current_scene.hud.map_open,"已接取时可打开导览查看目标")
	_tap(KEY_M)
	# A different boss has the same enemy base script.
	route.room = route.DUNGEONS[0].boss_room
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.boss: mob.receive_hit(99999,1,0,false)
	_expect(route.forge_quest == route.ForgeQuest.ACTIVE,"其他首领不会掉落委托炉芯")
	change_scene_to_file(route.SELECT)
	await scene_changed
	if not await _arena(1):
		quit(1)
		return
	_expect(_reload_save() and route.forge_quest == route.ForgeQuest.READY,"实战击败机械牛来后炉芯已保存")
	_tap(KEY_ESCAPE)
	await _scene(route.expedition_origin)
	var toward_gate: Key = KEY_A if current_scene.player.position.x > 520 else KEY_D
	_key(toward_gate,true)
	for i in 350:
		if absf(current_scene.player.position.x-520) < 6: break
		await physics_frame
	_key(toward_gate,false)
	if not await _walk(KEY_W,route.ARTISAN):
		quit(1)
		return
	kiri = current_scene.get_node("Actors/Kiri")
	await _walk_right_to(kiri.position.x-36)
	_last_line(kiri)
	var before := Vector2i(route.gold,route.potions)
	_tap(KEY_J)
	_expect(route.forge_quest == route.ForgeQuest.READY and not kiri.talking,"稍后交付不会丢失炉芯")
	_last_line(kiri)
	var path: String = route.records_path
	route.records_path = path.path_join("unwritable.cfg")
	_tap(KEY_ENTER)
	_expect(route.forge_quest == route.ForgeQuest.READY and Vector2i(route.gold,route.potions) == before,"保存失败时交付可重试且无部分到账")
	route.records_path = path
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_expect(_reload_save() and route.forge_quest == route.ForgeQuest.DONE,"交付结果持久化")
	_expect(Vector2i(route.gold,route.potions) == before+Vector2i(route.COMMISSION_GOLD,route.COMMISSION_POTIONS),"金币和药剂只发放一次")
	_tap(KEY_J)
	_tap(KEY_J)
	_expect(kiri.dialogue == kiri.greetings,"委托完成后恢复凯莉的日常对白")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	DirAccess.remove_absolute(path)
	print("[KIRI] failures=",failures)
	quit(1 if failures else 0)
