extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_parry_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	for sample in ["timed","early","back","other","cover","pause"]:
		var guards_before: int = route.perfect_guards
		route.room = 0
		route.hp = route.MAX_HP
		change_scene_to_file(route.DUNGEONS[0].scene)
		await scene_changed
		var field = current_scene
		var player = field.player
		var caster
		var intercept
		for mob in get_nodes_in_group("fighter_targets"):
			if mob.caster: caster = mob
			else:
				mob.set_physics_process(false)
				mob.position = Vector2(842,325)
				intercept = mob
		player.position = Vector2(590,372)
		player.facing = -1 if sample == "back" else 1
		caster.position = Vector2(815,372)
		caster.pace = 0
		if sample == "early": _key(KEY_H,true)
		var bolt
		for i in 90:
			await physics_frame
			for child in field.get_node("Actors").get_children():
				if child.has_signal("returned_hit"): bolt = child
			if bolt != null: break
		if not _expect(bolt != null,"实际咒师施法生成飞弹"):
			quit(1)
			return
		for i in 100:
			if bolt.position.x-player.position.x < 41: break
			await physics_frame
		if sample != "early": _key(KEY_H,true)
		if sample == "pause":
			await physics_frame
			await physics_frame
			_tap(KEY_M)
			var time_left: float = player.parry_left
			var here: Vector2 = bolt.position
			for i in 18: await physics_frame
			_expect(paused and time_left > 0 and time_left == player.parry_left and here == bolt.position,"地图暂停冻结飞弹与弹反窗口")
			_tap(KEY_ESCAPE)
		var reflected := false
		for i in 20:
			await physics_frame
			if not is_instance_valid(bolt): break
			if bolt.reflected:
				_expect(not player.can_riposte(),"飞弹反射不会开启近战反刺")
				reflected = true
				break
		_key(KEY_H,false)
		_expect(route.perfect_guards == guards_before+int(reflected),"仅实际弹反记录一次精准招架")
		if sample == "early":
			_expect(not reflected and route.hp == route.MAX_HP,"提前举盾普通格挡，不反弹")
			continue
		if sample == "back":
			_expect(not reflected and route.hp < route.MAX_HP,"背对来弹无法格挡或反射")
			continue
		if not _expect(reflected and bolt.direction.x > 0 and player.parry_left == 0 and route.hp == route.MAX_HP,"正面及时按 H 只消耗一次弹反窗口"):
			continue
		_expect(field.contact_audio.stream == field.REFLECT_SOUND,"弹反时播放独立金属回响")
		if sample == "other":
			intercept.position = bolt.position+Vector2(68,0)
		elif sample == "cover":
			var fence = get_nodes_in_group("dungeon_cover")[0]
			fence.position = bolt.position+Vector2(58,0)
		for i in 100:
			await physics_frame
			if not is_instance_valid(bolt): break
		match sample:
			"other":
				_expect(intercept.hp < intercept.max_hp and caster.hp == caster.max_hp,"回弹只命中射线路径上的第一只怪物")
			"cover":
				_expect(get_nodes_in_group("dungeon_cover")[0].hp == 16 and caster.hp == caster.max_hp,"回弹先撞木栅，后方咒师免伤")
			_:
				_expect(caster.hp == caster.max_hp-2*route.DUNGEONS[0].damage and caster.bleed_left == 0 and caster.wary_of_reflection,"反弹命中咒师，造成双倍基础飞弹伤害且不附带出血")
				if sample == "timed":
					var stepped := false
					var second
					var launch_y := 0.0
					for i in 270:
						await physics_frame
						if caster.cast_sidestep_left > 0:
							launch_y = caster.position.y
							for child in field.get_node("Actors").get_children():
								if child.has_signal("returned_hit"): second = child
							break
					if is_instance_valid(second):
						for i in 180:
							await physics_frame
							if not is_instance_valid(second): break
							if not second.reflected and second.position.x-player.position.x < 41: _key(KEY_H,true)
							if second.reflected and absf(caster.position.y-launch_y) > 20: stepped = true
						_key(KEY_H,false)
					_expect(stepped,"吃到弹反的咒师在下一次出手后离开发射线")
					_expect(caster.hp == caster.max_hp-2*route.DUNGEONS[0].damage and route.hp == route.MAX_HP,"换线躲开第二次回弹，原飞弹也已被玩家格挡")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[PARRY] failures=",failures)
	quit(1 if failures else 0)
