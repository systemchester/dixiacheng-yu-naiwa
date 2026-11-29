extends "res://_selftest/panorama_rooms.gd"

func _visit(path: String, person: String) -> Node:
	change_scene_to_file(path)
	await scene_changed
	var npc := current_scene.get_node("Actors/"+person)
	current_scene.player.position = npc.position
	await process_frame
	return npc

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	var quests = root.get_node("TownQuests")
	route.records = ConfigFile.new()
	var path := OS.get_temp_dir().path_join("dnf_quests_%d.cfg" % OS.get_process_id())
	route.records_path = path
	var totals := {}
	for id: String in quests.JOBS:
		var job: Dictionary = quests.JOBS[id]
		totals[job.giver] = int(totals.get(job.giver,0))+1
		if job.previous:
			_expect(quests.JOBS[job.previous].giver == job.giver and not quests.unlocked(id),"后续任务由同一人交付并锁定")
	_expect(totals.size() == 16 and totals.values().count(2) == 16,"16 名居民共 32 个任务")
	await _visit(route.STREET,"Kanna")
	_tap(KEY_N)
	var journal = current_scene.get_node("Interface/QuestJournal")
	_expect(journal.visible and paused and journal.entries.size()==32,"按 N 查看所有委托")
	_tap(KEY_J)
	_expect(quests.progress(journal.entries[journal.selected]) == -1,"手册不能远程接取")
	_tap(KEY_D)
	_expect(journal.selected == 7,"翻页")
	_tap(KEY_ESCAPE)
	_tap(KEY_ENTER)
	_expect(journal.visible and journal.giver=="Kanna" and journal.entries.size()==2,"向最近居民打开委托")
	_tap(KEY_J)
	_expect(quests.progress("bread_order")==0,"按 J 接取第一段")
	if "--quest-preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("dnf_quest_journal_preview.png"))
	_tap(KEY_ESCAPE)
	var baker = await _visit(route.MARKET,"Baker")
	_tap(KEY_J)
	_expect(baker.talking and not baker.errand_reply.is_empty() and quests.progress("bread_order")==1,"当面捎话收到对应答复")
	_expect(baker.voice.playing and baker.voice.stream==baker.spoken_lines.get(baker.errand_reply),"烤饼婆婆播放捎话回复的配音")
	route.records = ConfigFile.new()
	_expect(route.records.load(path)==OK and quests.status("bread_order")=="可交付","从磁盘恢复待交付委托")
	await _visit(route.STREET,"Kanna")
	_tap(KEY_ENTER)
	var purse: int = route.gold
	var stock: int = route.potions
	route.records_path = path.path_join("unwritable.cfg")
	_tap(KEY_J)
	_expect(quests.status("bread_order")=="可交付" and route.gold==purse and route.potions==stock,"存档失败时保留交付资格和原余额")
	route.records_path = path
	_tap(KEY_J)
	_tap(KEY_J)
	_expect(route.gold==purse+45 and route.potions==stock+1 and quests.status("bread_order")=="已完成","交付一次，只发放一次金币和药水")
	_tap(KEY_S)
	_tap(KEY_J)
	_expect(quests.status("safe_road")=="进行中","交付后接下一段")
	_tap(KEY_ESCAPE)
	quests.transact("forest_practice","Pungjin")
	quests.transact("camp_rounds","Grandis")
	route.start(0)
	await _scene(route.DUNGEONS[0].scene)
	_clear(current_scene)
	_expect(quests.progress("forest_practice")>0,"通过实际击败怪物推进任务")
	_cross(current_scene,3)
	_expect(quests.status("camp_rounds")=="可交付","从普通传送门抵达支线营地")
	route.finish(true)
	await _scene(route.RESULT)
	_expect(quests.status("safe_road")=="可交付","通关结算推进任务")
	quests.transact("camp_rounds","Grandis")
	quests.transact("fiend_seal","Grandis")
	quests.transact("pump_survey","Norton")
	route.start(2)
	await _scene(route.DUNGEONS[2].scene)
	_clear(current_scene)
	_cross(current_scene,1)
	quests.transact("pump_survey","Norton")
	quests.transact("abyss_fiend","Norton")
	if route.room != current_scene.abyss_room:
		route.room = current_scene.abyss_room
		current_scene._room()
	var seal = current_scene.abyss_seal
	seal.try_hit(seal.global_position,1,50,50,0,999,[])
	_expect(quests.status("fiend_seal")=="可交付","打碎封印触发深渊委托")
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.get("species") == "abyss_fiend": mob.receive_vent_hit(mob.hp)
	_expect(quests.status("abyss_fiend")=="可交付","击败深渊裂爪推进研究委托")
	quests.transact("twine_order","Rigger")
	quests.record_event("talk:Leatherworker")
	quests.transact("twine_order","Rigger")
	quests.transact("snare_lesson","Rigger")
	route.start(0)
	await _scene(route.DUNGEONS[0].scene)
	route.room = route.BOUNTIES[0].room
	route.complete_bounty(0)
	_expect(quests.status("snare_lesson")=="可交付","酒馆悬赏完成同时推进绳结委托")
	_clear(current_scene)
	quests.transact("forest_practice","Pungjin")
	quests.transact("tower_trial","Pungjin")
	route.start_tower()
	await _scene(route.TOWER)
	_clear(current_scene)
	for gate in current_scene.exits:
		if gate.way==Vector2i.RIGHT:
			current_scene._enter_gate(gate)
			break
	await scene_changed
	_clear(current_scene)
	_expect(quests.status("tower_trial")=="可交付","实际清除塔二层守门人")
	# All other chains can be advanced and paid, and stay delivered on reloading.
	for id: String in quests.JOBS:
		var job: Dictionary = quests.JOBS[id]
		if quests.progress(id) < 0: quests.transact(id,job.giver)
		for i in job.count: quests.record_event(job.event)
		if quests.progress(id) == job.count:
			_expect(quests.transact(id,job.giver)==OK,"交付 "+job.title)
	_expect(route.records.load(path)==OK,"重读存档")
	for id: String in quests.JOBS:
		_expect(quests.status(id)=="已完成","保留完成记录 "+id)
	unload_current_scene()
	await process_frame
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	OS.delay_msec(300)
	await process_frame
	DirAccess.remove_absolute(path)
	print("[TOWN QUESTS] failures=",failures)
	quit(1 if failures else 0)
