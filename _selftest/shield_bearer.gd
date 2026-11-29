extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _room_with_shield(index: int):
	var data: Dictionary = route.DUNGEONS[index]
	route.room = data.count.find(5)
	if route.room < 0 or route.room == data.boss_room:
		route.room = data.count.find(6)
	change_scene_to_file(data.scene)
	await scene_changed
	var sentinel
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.has_signal("shield_contact"): sentinel = mob
		else:
			mob.set_physics_process(false)
			mob.position = mob.bounds.end - Vector2(15,10)
	if not _expect(sentinel != null,"副本配置生成盾卫"): return null
	sentinel.position = sentinel.bounds.get_center()+Vector2(0,15)
	if is_instance_valid(current_scene.ward):
		sentinel.position.x -= 120  # Isolate the shield from the room's damage reduction.
	current_scene.player.position = sentinel.position-Vector2(64,0)
	current_scene.player.facing = 1
	await _frames(2)
	_expect(sentinel.guard_left > 0 and sentinel.face == -1,"进入正面距离后自主举盾")
	return sentinel

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_shield_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	for index in 4:
		var guard = await _room_with_shield(index)
		if guard == null: continue
		var field = current_scene
		var player = field.player
		var before: int = guard.hp
		var events: Array[bool] = []
		guard.shield_contact.connect(func(broken: bool): events.append(broken))
		match index:
			0:
				player.awaken_ready_left = 8.0
				_tap(KEY_J)
				for frame in 30:
					if not events.is_empty(): break
					await physics_frame
				_expect(events == [false] and guard.hp == before and guard.bleed_left == 0,"举盾挡住 J 的刀伤与出血")
				_expect(field.hud.combo == 0 and field.shield_hint_shown and field.contact_audio.stream == field.GUARD,"盾挡走金属音与提示，不刷连击")
				_expect(not guard.get_children().any(func(node): return node is AwakenMarkFx),"刀刃只碰到盾牌时不挂觉醒标记")
				for frame in 45:
					if guard.telegraph > 0: break
					await physics_frame
				_expect(guard.telegraph > 0 and guard.guard_left == 0,"近距离挡刀后收盾、预警反击")
				var hp_before: int = route.hp
				await _frames(33)
				_expect(route.hp < hp_before,"玩家留在原地会被反击命中")
			1:
				_tap(KEY_Z)
				for frame in 55:
					if not events.is_empty(): break
					await physics_frame
				_expect(events == [true] and guard.hp < before and guard.airborne and guard.guard_left == 0,"Z 正面破盾并浮空")
			2:
				player.position = guard.position+Vector2(55,0)
				player.facing = -1
				_tap(KEY_J)
				await _frames(18)
				_expect(events.is_empty() and guard.hp < before and route.back_hits == 1,"举盾期间朝向锁定，绕背可打出背击")
			3:
				Combat.strike_area(self,player.position,120,0,8)
				_expect(guard.hp == before-8 and guard.guard_left == 0,"地面范围技可绕过盾面")
				guard.receive_hit(guard.max_hp,1,0,false)
				_expect(guard.dead and not guard.plate.visible,"死亡时盾牌随持有者退出战斗")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path):
		DirAccess.remove_absolute(route.records_path)
	print("[SHIELD] failures=",failures)
	quit(1 if failures else 0)
