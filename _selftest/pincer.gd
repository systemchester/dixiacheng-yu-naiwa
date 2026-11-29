extends "res://_selftest/journey_route.gd"

var hero
var shield
var scout

func _pair(center: Vector2, side := 1, gap := 115) -> void:
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	shield = party[4]
	scout = party[1]
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end - Vector2(18,18)
	hero.position = center
	hero.facing = side
	scout.position = center - Vector2(side*gap,0)
	scout.pace = 0
	shield.position = center - Vector2(side*69,0)
	shield.set_physics_process(true)
	await physics_frame
	await physics_frame
	scout.set_physics_process(true)
	await physics_frame
	await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_pincer_%d.cfg"%OS.get_process_id())
	await _pair(Vector2(245,371))
	_expect(shield.guard_left > 0 and scout.tell_text() == "侧翼包抄","真实盾卫举盾后伏击手开始绕空侧")
	var depth := 0.0
	for i in 210:
		await physics_frame
		if absf(scout.position.x-hero.position.x) < 14:
			depth = maxf(depth,absf(scout.position.y-hero.position.y))
		if scout.telegraph > 0: break
	_expect(depth > 36 and scout.position.x > hero.position.x+19 and scout.face == -1 and scout.parry_cue_active() == false and scout.telegraph > 0,"离开剑线横穿，落位后从另一侧正常预警出招")
	var hp_before: int = route.hp
	for i in 38: await physics_frame
	_expect(route.hp < hp_before,"侧翼刀击可实际命中")

	await _pair(Vector2(245,371))
	_key(KEY_D,true)
	for i in 23: await physics_frame
	_key(KEY_D,false)
	_expect(hero.position.x > 290 and scout.pincer_path.is_empty() and scout.pincer_rest > 0,"玩家走出包围，敌人放弃原定路线")

	await _pair(Vector2(245,371),1,49)
	_key(KEY_A,true)
	await physics_frame
	_key(KEY_A,false)
	_tap(KEY_J)
	for i in 14: await physics_frame
	_expect(scout.hp < scout.max_hp and scout.pincer_path.is_empty(),"转身普通攻击可以打断近身包抄者")

	await _pair(Vector2(64,372),-1)
	for i in 100:
		await physics_frame
		if scout.telegraph > 0: break
	_expect(scout.pincer_path.is_empty() and scout.position.x >= hero.position.x and scout.telegraph > 0,"贴墙封住背面，伏击手改为场内正面出手")

	await _pair(Vector2(341,389))
	_expect(not scout.pincer_path.is_empty() and scout.pincer_path[0].y > hero.position.y,"上侧路线被木栅封住时走下侧")

	# The boss room also fields a standard melee scout and a flanker.
	route.room = route.DUNGEONS[0].boss_room
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(15,15)
	var front = party[0]
	scout = party[1]
	hero.position = Vector2(hero.floor_bounds.position.x+245,hero.floor_bounds.end.y)
	hero.facing = -1
	front.position = hero.position+Vector2(62,0)
	scout.position = hero.position+Vector2(115,0)
	front.pace = 0
	front.set_physics_process(true)
	scout.set_physics_process(true)
	for i in 4: await physics_frame
	_expect(front.telegraph > 0 and scout.flank_side == -1 and scout.tell_text() == "侧翼包抄" and scout.pincer_path[0].y < hero.position.y,"普通近战举刀时也触发夹击，贴下边界时沿内侧通过")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[PINCER] failures=",failures)
	quit(1 if failures else 0)
