extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_bar_%d.cfg" % OS.get_process_id())
	route.start(0)
	if not _expect(await _scene(route.DUNGEONS[0].scene),"进入有战斗底栏的副本"):
		quit(1)
		return
	var hud = current_scene.hud
	var hero = current_scene.player
	for mob in get_nodes_in_group("fighter_targets"): mob.set_physics_process(false)
	var keys: Array[String] = []
	for i in hud.SLOTS.size():
		var slot: Array = hud.SLOTS[i]
		var rect: Rect2 = hud._slot_rect(i)
		keys.append(slot[0])
		var mouse := InputEventMouseMotion.new()
		mouse.position = hud.get_global_transform_with_canvas()*rect.get_center()
		root.push_input(mouse,true)
		_expect(hud.hovered_slot==i and hud._slot_description(i).begins_with(slot[0]),"光标选中 "+slot[0]+" "+slot[1])
		var overlaps := false
		for prior in i:
			if rect.intersects(hud._slot_rect(prior)): overlaps=true
		_expect(not overlaps,"技能格独立可见 "+slot[0])
		var correct_key := false
		for event in InputMap.action_get_events(slot[2]):
			if event is InputEventKey and OS.get_keycode_string(event.physical_keycode)==slot[0]: correct_key=true
		_expect(correct_key,"实际绑定与键帽相符 "+slot[0])
	_expect(keys.size()==18 and keys.count("3")==0,"十八格与药剂键分开")
	_key(KEY_H,true)
	await _frames(2)
	_expect(hud._slot_skill(&"rise")==&"wave_grab" and hud._slot_description(keys.find("Z")).begins_with("H+Z  裂波斩"),"举剑格挡切换裂波斩")
	_tap(KEY_Z)
	await _frames(3)
	_key(KEY_H,false)
	_expect(hero.action==&"wave_grab" and hud._slot_description(keys.find("Z")).contains("剩"),"实际抓取起手才显示抓取冷却")
	await _frames(60)
	_tap(KEY_SPACE)
	await _frames(4)
	_expect(hud._slot_skill(&"rise")==&"silver_fall","跳起切换银光落刃")
	_tap(KEY_7)
	await _frames(60)
	var ready_hint: String = hud._slot_description(keys.find("7"))
	_expect(hero.cooldown_left(&"draw_slash")==0 and ready_hint.contains("冷却6秒"),"无效空中按键不进入拔刀冷却 "+ready_hint)
	_tap(KEY_7)
	await _frames(3)
	_expect(hero.action==&"draw_slash" and hud._slot_description(keys.find("7")).contains("剩6秒"),"拔刀起手后显示实际剩余秒数")
	await _frames(50)
	_key(KEY_SHIFT,true)
	_key(KEY_D,true)
	await _frames(4)
	_expect(hud._slot_skill(&"overhead")==&"triple_cut" and hud._slot_skill(&"scoop")==&"charge","疾跑时数字键切换突进技能")
	_tap(KEY_1)
	await _frames(3)
	_key(KEY_D,false)
	_key(KEY_SHIFT,false)
	_expect(hero.action==&"triple_cut" and hud._slot_description(keys.find("1")).contains("再点1续招"),"三段斩冷却中仍提示续段")
	await _frames(65)
	_tap(KEY_S)
	_tap(KEY_W)
	_tap(KEY_Z)
	await _frames(3)
	_expect(hero.using_command and hud._slot_description(keys.find("6")).contains("再点Z续招"),"指令起手提示 Z 续月光斩")
	_tap(KEY_Z)
	await _frames(2)
	_expect(hero.chain_queued and not hud._can_continue(&"moon_slash"),"已预约满月斩后停止重复提示")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SKILL BAR] failures=",failures)
	quit(1 if failures else 0)
