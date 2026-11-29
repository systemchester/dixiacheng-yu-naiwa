extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")
var hero
var guard
var ally
var outside

func _formation(casting := false) -> void:
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var party := get_nodes_in_group("fighter_targets")
	hero = current_scene.player
	guard = party[4]
	ally = party[2]
	outside = party[1]
	for mob in party:
		mob.set_physics_process(false)
		mob.position = Vector2(820,325)
	hero.position = Vector2(188,389)
	hero.facing = 1
	ally.position = hero.position+Vector2(124,0)
	ally.max_hp = 120
	ally.hp = 58
	if casting:
		ally.hp = ally.max_hp
		ally.swing_clip = &"cast"
		ally.telegraph = 0.6
	guard.position = ally.position+Vector2(25,30)
	var start: Vector2 = guard.position
	guard.set_physics_process(true)
	for frame in 100:
		await physics_frame
		if guard.guard_left > 0: break
	_expect(guard.escort == ally and guard.tell_text() == "掩护" and guard.position.distance_to(start)>35,"盾卫主动赶到施法者身前" if casting else "盾卫主动从旁侧赶到伤员身前并举盾掩护")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_escort_%d.cfg" % OS.get_process_id())
	for mode in ["front","back","rise","area","lifted","stun"]:
		await _formation(mode == "rise")
		var prior: int = ally.hp
		var blocked: Array[bool] = []
		guard.shield_contact.connect(func(broken: bool): blocked.append(broken))
		match mode:
			"front":
				outside.position = ally.position+Vector2(0,26)
				hero.awaken_ready_left = 8
				_tap(KEY_J)
				for frame in 24:
					await physics_frame
					if not blocked.is_empty(): break
				_expect(blocked == [false] and ally.hp == prior and ally.bleed_left == 0 and guard.hp == guard.max_hp,"正面 J 被前排挡住一次，后排没有刀伤或出血")
				_expect(not ally.get_children().any(func(n): return n is AwakenMarkFx) and outside.hp < outside.max_hp and current_scene.hud.combo == 1,"偏出盾面的同伴照常中刀，受掩护者不挂觉醒标记或刷连击")
			"back":
				hero.position = ally.position+Vector2(49,0)
				hero.facing = -1
				_tap(KEY_J)
				for frame in 18: await physics_frame
				_expect(blocked.is_empty() and ally.hp < prior and guard.hp < guard.max_hp,"绕到伤员后面能同时切中两只怪物")
			"rise":
				_tap(KEY_Z)
				for frame in 34: await physics_frame
				_expect(blocked == [true] and guard.airborne and ally.airborne and ally.hp < prior,"正面 Z 破盾，后排在上挑范围内也被挑起")
			"area":
				Combat.strike_area(self,hero.position,164,0,10)
				_expect(ally.hp == prior-10 and guard.guard_left == 0,"范围攻击可同时打断盾卫和后排")
			"lifted":
				ally.air_elevation = 70
				Combat.strike(self,hero.position,1,153,0,9)
				_expect(ally.hp < prior,"已浮空到盾牌以上的伤员无法获得掩护")
			"stun":
				guard.receive_cart_hit(8,1)
				Combat.strike(self,hero.position,1,153,0,9)
				_expect(guard.guard_left == 0 and ally.hp < prior,"撞击打断举盾后，后排立即暴露")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ESCORT] failures=",failures)
	quit(1 if failures else 0)
