extends "res://_selftest/journey_route.gd"

var healer
var patient
var hero
var cast_at: Vector2

func _encounter() -> void:
	route.room = 1
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var field = current_scene
	cast_at = Vector2(field.ROOM_SPAN+380,424)
	hero = field.player
	hero.position = cast_at+Vector2(95,0)
	hero.facing = -1
	var enemies := get_nodes_in_group("fighter_targets")
	for mob in enemies:
		mob.set_physics_process(false)
		mob.position = cast_at+Vector2(455,-75)
		if mob.has_signal("heal_released") and mob.role == mob.Role.MENDER: healer = mob
	patient = enemies[0]
	patient.position = cast_at+Vector2(190,0)
	patient.hp = 14
	healer.position = cast_at
	healer.pace = 0
	healer.set_physics_process(true)
	route.hp = 168
	field.hud.hp_value = route.hp

func _flight():
	for i in 160:
		for node in current_scene.get_node("Actors").get_children():
			if node.has_signal("delivered") and not node.is_queued_for_deletion(): return node
		await physics_frame
	_expect(false,"治疗引导结束后产生灵光")
	return null

func _arrival(wisp) -> void:
	for i in 125:
		if not is_instance_valid(wisp) or wisp.is_queued_for_deletion(): return
		await physics_frame
	_expect(false,"灵光在有限时间内结算")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_wisp_%d.cfg" % OS.get_process_id())
	for scenario in ["guard","back","walk","wall","lost","cap","caster_lost","interrupt"]:
		await _encounter()
		if scenario == "interrupt":
			hero.position = cast_at+Vector2(52,0)
			var breaks: Array[bool] = []
			healer.heal_interrupted.connect(func(): breaks.append(true))
			for i in 10:
				await physics_frame
				if healer.special_cast: break
			_tap(KEY_J)
			for i in 65: await physics_frame
			_expect(breaks.size() == 1 and not current_scene.mend_hint_shown and patient.hp == 14,"J 在读条时打断治疗，场上不会留下灵光")
			continue
		if scenario == "back": hero.facing = 1
		if scenario == "cap": route.hp = route.MAX_HP-2
		if scenario in ["guard","back","cap"]: _key(KEY_H,true)
		var wisp = await _flight()
		if not is_instance_valid(wisp): continue
		_expect(patient.hp == 14 and wisp.patient == patient,"灵光锁定受伤同伴，放出时尚未结算治疗")
		if scenario == "wall":
			get_nodes_in_group("dungeon_cover")[0].position = cast_at+Vector2(138,0)
		if scenario == "lost": patient.receive_vent_hit(patient.hp)
		if scenario == "caster_lost": healer.receive_vent_hit(healer.hp)
		await _arrival(wisp)
		match scenario:
			"guard":
				_expect(healer.last_heal_stolen and route.hp == 174 and current_scene.hud.hp_value == 174 and patient.hp == 14,"正面持续按 H 截取灵光，恢复 6 HP 并阻止敌方回血")
				healer.position = cast_at
				healer.spell_rest = 0
				healer.pace = 0
				healer.recovery_left = 0
				var shifted := false
				for i in 100:
					await physics_frame
					if healer.sidestep_left > 0: shifted = true
					if shifted and healer.special_cast: break
				_expect(shifted and absf(healer.position.y-cast_at.y) > 24 and healer.special_cast,"再次被挡线时祭司主动改换施法角度")
				var second = await _flight()
				if is_instance_valid(second): await _arrival(second)
				_expect(patient.hp > 14 and route.hp == 174,"守在原处无法截住改变路线的第二次治疗")
			"back","walk":
				_expect(patient.hp == 14+ceili(patient.max_hp*0.22) and route.hp == 168,"背对灵光或未格挡时，伤员收到一次完整治疗")
			"wall":
				_expect(patient.hp == 14 and route.hp == 168,"移动掩体进入飞行路径后阻断治疗")
			"cap":
				_expect(patient.hp == 14 and route.hp == route.MAX_HP and current_scene.hud.hp_value == route.MAX_HP,"截取回复不超过生命上限")
			"caster_lost":
				_expect(patient.hp > 14,"已经发出的灵光在祭司倒下后仍可抵达")
			"lost":
				_expect(route.hp == 168 and not is_instance_valid(wisp),"目标死亡时灵光消散")
		_key(KEY_H,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[WISP] failures=",failures)
	quit(1 if failures else 0)
