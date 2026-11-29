extends "res://_selftest/journey_route.gd"

func _layout_clear(plates) -> bool:
	var bounds := Rect2(Vector2.ZERO,plates.size)
	for i in plates.plates.size():
		var rect: Rect2 = plates.plates[i].rect
		if not bounds.encloses(rect): return false
		for j in i:
			if rect.intersects(plates.plates[j].rect): return false
	return true

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_plates_%d.cfg" % OS.get_process_id())
	route.room = 1
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	var field = current_scene
	var display = field.plates
	var player = field.player
	var mobs := get_nodes_in_group("fighter_targets")
	var center: Vector2 = mobs[0].bounds.get_center()
	player.position = center-Vector2(270,0)
	for i in mobs.size():
		mobs[i].set_physics_process(false)
		mobs[i].position = center+Vector2(i*2,0)
	display._process(0.016)
	_expect(display.plates.is_empty() and not is_instance_valid(display.focus),"远处满血待机怪物不堆名字")
	player.position = center-Vector2(68,0)
	display._process(0.016)
	_expect(display.focus == mobs[0] and display.plates.size() == 1,"走近怪群时面板显示最近目标")
	for mob in mobs: mob.hp -= 3
	mobs[0].counter()
	mobs[4].guard_left = 0.8
	mobs[5].special_cast = true
	display._process(0.016)
	var labels: Array = display.plates.map(func(p): return p.text)
	_expect(labels.has("震地锤") and labels.has("投弹") and labels.has("举盾"),"招式与举盾提示取自当前战斗状态")
	_expect(display.plates.size() == mobs.size() and _layout_clear(display),"七只怪物密集同线时所有提示和血条互不遮挡")
	field.hud.popups.clear()
	var hits: Array[Rect2] = []
	var separate := true
	for i in 7:
		field.hud.show_number(Vector2(455,270),"21")
		var popup: Dictionary = field.hud.popups.back()
		var rect := Rect2(popup.p,popup.extent)
		for previous in hits:
			if rect.intersects(previous): separate = false
		hits.append(rect)
	_expect(separate,"同一位置七个伤害数字分别排开")
	for mob in mobs:
		mob.art.position = Vector2(74,-254)
	display._process(0.016)
	_expect(_layout_clear(display) and display.plates[0].at.y < 108,"空中拉拽目标的位置被追踪，高处标签仍在画面内且互不重叠")
	for mob in mobs:
		mob.art.position = Vector2.ZERO
	mobs[5].receive_hit(4,1,0,false)
	_expect(display.focus == mobs[5],"命中较远的投手会切换当前目标")
	mobs[0].receive_hit(4,1,0,false)
	mobs[5].receive_hit(4,1,0,false)
	_expect(display.focus == mobs[0],"同帧范围伤害优先展示最近命中的存活目标")
	_tap(KEY_M)
	await process_frame
	display._process(0.016)
	_expect(field.hud.map_open and display.plates.is_empty(),"展开地图时收起战斗标签")
	_tap(KEY_ESCAPE)
	await process_frame
	var stale = display.focus
	stale.receive_vent_hit(stale.hp)
	display._process(0.016)
	_expect(display.focus != stale and display.plates.all(func(p): return p.mob != stale),"目标死亡后清除面板和关联标记")
	for mob in mobs:
		if not mob.dead: mob.receive_vent_hit(mob.hp)
	route.room = 0
	field._room()
	display._process(0.016)
	_expect(not is_instance_valid(display.focus) and display.plates.is_empty(),"切房后没有上个房间的目标或标签")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[PLATES] failures=",failures)
	quit(1 if failures else 0)
