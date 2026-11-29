extends "res://_selftest/journey_route.gd"

func _clear(field: Node) -> void:
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.receive_vent_hit(enemy.hp)
	_expect(field.living == 0,"击败本房怪物后开门")

func _cross(field: Node, destination: int) -> void:
	for gate in field.exits:
		if gate.room_target == destination:
			field.player.position = gate.position
			field._physics_process(0)
			break
	_expect(route.room == destination,"从实际传送门抵达房间 %d" % destination)

func _check_scrolling_hits(field) -> void:
	var hud = field.hud
	var mob = get_nodes_in_group("fighter_targets")[0]
	mob.position = field.camera.position+Vector2(40,104)
	hud.popups.clear()
	mob.receive_hit(12,1,0,false)
	var hit: Dictionary = hud.popups.back()
	mob.bleed_tick.emit(3)
	var bleed: Dictionary = hud.popups.back()
	hud.show_number(Vector2(320,150),"委托达成")
	var notice: Dictionary = hud.popups.back()
	var camera: Camera2D = field.camera
	var start := camera.position
	var direction := -1 if start.x>=field.camera_range.y else 1
	var projection: Transform2D = hud._world_to_hud()
	var original: Vector2 = hud._popup_position(hit,projection)
	var original_bleed: Vector2 = hud._popup_position(bleed,projection)
	mob.position.x += 118
	var pan := Vector2(180*direction,0)
	camera.position += pan
	camera.force_update_scroll()
	projection = hud._world_to_hud()
	_expect(hud._popup_position(hit,projection).is_equal_approx(original-pan) and hud._popup_position(bleed,projection).is_equal_approx(original_bleed-pan),"镜头滚动时刀伤和出血数字留在各自的命中地点")
	_expect(hud._popup_position(notice,projection).is_equal_approx(notice.p),"委托提示固定在界面")
	var offscreen := Vector2(-250,240)
	var before_combo: int = hud.combo
	hud.record_hit(9,projection.affine_inverse()*offscreen,0,0)
	_expect(hud._popup_position(hud.popups.back(),projection).x < -200 and hud.combo==before_combo+1,"画外受击计入连击，数字不会挤到屏幕边缘")
	camera.position = start
	camera.force_update_scroll()

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_panorama_%d.cfg" % OS.get_process_id())
	for dungeon in [0,1]:
		route.dungeon = dungeon
		route.room = 5
		change_scene_to_file(route.DUNGEONS[dungeon].scene)
		await scene_changed
		var field = current_scene
		var backdrop: Sprite2D = field.get_node("Backdrop")
		var old_scale := backdrop.scale
		_clear(field)
		_cross(field,7)
		var left: float = 7*field.ROOM_SPAN
		var start_x: float = field.camera.position.x
		_expect(is_equal_approx(backdrop.texture.get_width()*backdrop.scale.x,1920),"一张全景覆盖两屏宽度")
		_expect(is_equal_approx(start_x-left,1440 if dungeon == 0 else 480),"进门镜头立即落在正确一端")
		_check_scrolling_hits(field)
		_clear(field)
		field.player.position.y = 375
		var key := KEY_A if dungeon == 0 else KEY_D
		_key(key,true)
		for frame in 700:
			await physics_frame
			if absf(field.camera.position.x-start_x) >= 959: break
		_key(key,false)
		_expect(absf(field.camera.position.x-start_x) >= 959,"步行横穿长廊时镜头滚动一整屏")
		_expect(field.camera.position.x >= left+480 and field.camera.position.x <= left+1440,"镜头停在全景边缘")
		_cross(field,6)
		_expect(backdrop.scale == old_scale and is_equal_approx(field.camera.position.x,6*field.ROOM_SPAN+480),"进入元素首领房时恢复单屏构图")
		_clear(field)
		_cross(field,7)
		_expect(is_equal_approx(field.camera.position.x-left,480 if dungeon == 0 else 1440),"反向返回长廊时对准另一端")
		_cross(field,5)
	unload_current_scene()
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[PANORAMA] failures=",failures)
	quit(1 if failures else 0)
