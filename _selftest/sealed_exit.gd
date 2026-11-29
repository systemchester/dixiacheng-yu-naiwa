extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _check_crown(texture: Texture2D) -> void:
	var image := Image.new()
	if not _expect(image.load_webp_from_buffer(FileAccess.get_file_as_bytes(texture.resource_path))==OK,"可读取门图原始像素"): return
	var silhouette := image.get_used_rect()
	_expect(silhouette.position.y>=6 and silhouette.end.y<image.get_height(),"门图上下均有透明余量："+texture.resource_path.get_file())
	# The keystone (or crystal tip) should be narrower than the arch below.
	var tip_width := 0
	for x in range(silhouette.position.x,silhouette.end.x):
		if image.get_pixel(x,silhouette.position.y+2).a>0.4: tip_width+=1
	_expect(tip_width>0 and tip_width<silhouette.size.x*0.27,"拱心石或尖饰轮廓完整："+texture.resource_path.get_file())

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_seal_%d.cfg" % OS.get_process_id())
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var field = current_scene
	var hero = field.player
	var north
	var main
	for gate in field.exits:
		if gate.guided: main = gate
		if gate.way == Vector2i.UP: north = gate
		_expect(gate.dungeon_exit and gate.locked and gate.get_parent()==hero.get_parent() and gate.y_sort_enabled and gate.z_index==hero.z_index,"门体按脚底与角色共同排序")
		_expect(gate.threshold_shadow.z_index<hero.z_index and not gate.sealed_surfaces.is_empty(),"只有门槛投影固定在地面")
		var far_pier = gate.sealed_surfaces[1].get_parent()
		var near_pier = gate.sealed_surfaces.back().get_parent()
		var span: Vector2 = gate.to_global(gate._foot(1))-gate.to_global(gate._foot(0))
		if gate.way.x != 0:
			_expect(near_pier.global_position.y > far_pier.global_position.y and span.is_equal_approx(Vector2(96*gate.way.x,67)*0.7),"侧门缩到七成，两柱保留透视")
		else:
			var size := Vector2(164,162) if gate.way.y < 0 else Vector2(184,186)
			for sealed: bool in [true,false]:
				var height: float = gate.to_global(gate._project(0.5,1,sealed)).y-gate.to_global(gate._project(0.5,0,sealed)).y
				_expect(Vector2(span.x,height).is_equal_approx(size*0.7),"正面门封印和解封的宽高均为原来的七成")
	var party := get_nodes_in_group("fighter_targets")
	_check_crown(north.SEALED_GATE)
	_check_crown(north.OPEN_GATE)
	var target = party[0]
	for mob in party:
		mob.set_physics_process(false)
		if mob != target: mob.receive_hit(1000,1,0,false)
	hero.position = north.position
	hero.facing = 1
	target.position = north.position+Vector2(68,-2)
	target.hp = 5
	_key(KEY_W,true)
	await _frames(8)
	_expect(route.room == 0 and north.locked and not field.get_node("SealOpen").playing,"按住出口方向无法穿过封印")
	_tap(KEY_J)
	for i in 40:
		await physics_frame
		if target.dead: break
	_expect(target.dead and field.living == 0 and not north.locked and north.release_left > 0 and field.get_node("SealOpen").playing,"最后一次 J 命中触发解封动画和单独的开门声音")
	_expect(field.hud.objective.contains(main.route_label) and main.guided and not north.guided,"清场后主线门名与目标栏一致")
	await _frames(65)
	_expect(route.room == 0 and north.waiting_at_seal and north.release_left == 0 and "W" in field.hud.exit_hint,"战斗中已按住 W 的玩家可停在门口，底栏提示再次按键")
	_key(KEY_W,false)
	await _frames(3)
	_expect(route.room == 0,"松开方向键留在当前房间")
	_key(KEY_W,true)
	await _frames(3)
	_key(KEY_W,false)
	_expect(route.room == 3,"重新按 W 可以从原地进入北边补给室")
	var ready_exit = field.exits[0]
	_expect(not ready_exit.locked and ready_exit.release_left == 0 and not ready_exit.waiting_at_seal,"补给房无需重复解封")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SEALED EXIT] failures=",failures)
	quit(1 if failures else 0)
