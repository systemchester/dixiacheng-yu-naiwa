extends "res://_selftest/caster_crossfire.gd"

var catches := 0

func _ready_return(mode: String):
	_key(KEY_H,false)
	await _encounter()
	catches = 0
	ally.position = hero.position+Vector2(280,-55) if mode=="natural" else hero.position+Vector2(239,47)
	if mode=="natural": ally.set_physics_process(true)
	var bolt = await _launch()
	if not _expect(is_instance_valid(bolt),"咒师正常发射 "+mode): return null
	bolt.shielded.connect(func(_guard,_returned): catches+=1)
	if mode.begins_with("stray"):
		ally.position = mage.position+Vector2(-63,0)
		ally.face = 1 if mode=="stray_front" else -1
		ally.guard_left = 0.8
		return bolt
	hero.facing=1
	for i in 100:
		await physics_frame
		if not is_instance_valid(bolt): return null
		if bolt.position.x-hero.position.x<46: break
	if mode=="already_braced":
		# 去程飞弹已通过，设好举盾前排，单独验证返程的盾面碰撞。
		ally.position=hero.position+Vector2(145,0)
		ally.face=-1
		ally.guard_left=ally.HOLD
		ally.set_physics_process(true)
	_key(KEY_H,true)
	for i in 15:
		await physics_frame
		if not is_instance_valid(bolt): return null
		if bolt.reflected: break
	_key(KEY_H,false)
	if not _expect(bolt.reflected,"H 实际弹回飞弹 "+mode): return null
	if mode not in ["natural","already_braced"]:
		ally.position=hero.position+Vector2(158,32)
		ally.guard_rest=0
		ally.pace=2
		ally.set_physics_process(true)
	if mode=="wall": get_nodes_in_group("dungeon_cover")[0].position=hero.position+Vector2(107,0)
	if mode=="late": ally.position=bolt.position+Vector2(25,48)
	if mode=="busy":
		ally.counter()
		ally.telegraph=0.9
	return bolt

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_bolt_escort_%d.cfg"%OS.get_process_id())
	for mode in ["rescue","natural","already_braced","wall","late","busy","stray_front","stray_back"]:
		var bolt = await _ready_return(mode)
		if not _expect(is_instance_valid(bolt),"有可追踪的飞弹 "+mode): continue
		var seen:=false
		var opening:=false
		var start: Vector2=ally.position
		for i in 120:
			await physics_frame
			if ally.tell_text()=="截弹护卫": seen=true
			if ally.opening_left>0: opening=true
			if not is_instance_valid(bolt): break
		match mode:
			"already_braced": _expect(catches==1 and opening and mage.hp==mage.max_hp,"已经举盾的前排也能替后排挡住回弹")
			"natural","rescue":
				_expect(seen and catches==1 and ally.hp==ally.max_hp and mage.hp==mage.max_hp and opening,"盾卫侧步截弹掩护咒师，盾势出现破绽 "+mode)
				if mode=="rescue":
					_expect(absf(ally.position.y-start.y)>12,"盾卫实际移动到射线上")
					_key(KEY_D,true)
					await _frames(23)
					_key(KEY_D,false)
					_tap(KEY_J)
					await _frames(13)
					_expect(ally.hp<ally.max_hp and ally.opening_left<=0,"按 D 追近后 J 能打中破绽")
			"late","busy": _expect(not seen and catches==0 and mage.hp<mage.max_hp,"来不及或正举刀时无法救援 "+mode)
			"wall": _expect(not seen and catches==0 and mage.hp==mage.max_hp,"木栅先挡回弹时无需救援")
			"stray_front": _expect(catches==1 and ally.hp==ally.max_hp and not opening,"盾面能挡住普通误射")
			"stray_back": _expect(catches==0 and ally.hp<ally.max_hp,"盾背仍可被误伤")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BOLT ESCORT] failures=",failures)
	quit(1 if failures else 0)
