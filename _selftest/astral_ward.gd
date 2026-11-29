extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_ward_%d.cfg" % OS.get_process_id())
	route.room = 0
	change_scene_to_file(route.DUNGEONS[3].scene)
	await scene_changed
	var field = current_scene
	var crystal = field.ward
	var player = field.player
	var defender
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.set_physics_process(false)
		if enemy.caster: defender = enemy
	var center: Vector2 = crystal.position
	var hp_before: int = defender.hp
	defender.position = center+Vector2(80,0)
	defender.face = 1
	player.position = defender.position+Vector2(58,0)
	player.facing = -1
	_tap(KEY_J)
	for frame in 35:
		if defender.hp < hp_before: break
		await physics_frame
	var cut: int = roundi(player._damage(12)*0.5)
	_expect(defender.hp == hp_before-cut-defender.BLEED_DAMAGE and field.hud.damage_total == cut,"阵内 J 刀伤减半，出血照常生效")
	_expect(field.ward_hint_shown and defender.ward_flash > 0,"首次吸收伤害时点亮护盾并提示拆晶")
	_expect(not crystal.protects(defender.position,43) and not crystal.protects(center+Vector2(0,50),0),"浮空高度和纵深均计入阵界判定")
	defender.pull_x = 80
	_expect(not defender._is_warded(),"被拉出阵界后立即失去保护")
	defender.pull_x = 0
	hp_before = defender.hp
	defender.receive_vent_hit(4)
	_expect(defender.hp == hp_before-4,"阵内地形伤害仍然全额结算")

	player.position = Vector2(140,325)
	defender.position = center+Vector2(-205,-38)
	defender.hp = defender.max_hp/2
	defender.bleed_left = 0
	defender.hit_grace = 0
	defender.pace = 4
	defender.set_physics_process(true)
	for frame in 140:
		if defender._is_warded(): break
		await physics_frame
	_expect(defender.tried_ward and defender._is_warded(),"半血施法怪绕开掩体自行退回法阵")
	for frame in 180:
		await physics_frame
		if not defender._is_warded() and defender.ward_retreat_left <= 0: break
	_expect(not defender._is_warded() and defender.ward_retreat_left <= 0,"玩家拉远后怪物离阵追击，同一只怪不会反复逃跑")
	defender.set_physics_process(false)
	player.position = center+Vector2(51,0)
	player.facing = -1
	for swing in 4:
		_tap(KEY_J)
		for frame in 50: await physics_frame
		if not is_instance_valid(crystal) or crystal.hp <= 0: break
	_expect(field.broken_cover.has(Vector2i(0,3)) and field.living == 4,"普通攻击可以拆掉星晶，拆晶不会开门")
	defender.position = center
	hp_before = defender.hp
	defender.receive_hit(8,1,0,false)
	_expect(defender.hp == hp_before-8,"击碎星晶后阵内原位置恢复完整伤害")
	for enemy in get_nodes_in_group("fighter_targets"): enemy.receive_vent_hit(enemy.hp)
	route.room = 2
	field._room()
	for frame in 2: await physics_frame
	var intact = field.ward
	for enemy in get_nodes_in_group("fighter_targets"): enemy.receive_vent_hit(enemy.hp)
	_expect(field.living == 0 and intact.hp == intact.DURABILITY and not intact.powered and not intact.circle.visible,"可以留着星晶清场，清场后自动熄灭")
	route.room = 0
	field._room()
	_expect(not is_instance_valid(field.ward),"原房间已击碎的星晶不会在回访时重生")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[WARD] failures=",failures)
	quit(1 if failures else 0)
