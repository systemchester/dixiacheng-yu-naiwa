extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_coverroute_%d.cfg" % OS.get_process_id())
	route.room = 2
	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	var field = current_scene
	var mob = field.sentry
	var hero = field.player
	var base := Vector2(route.room*field.ROOM_SPAN,0)
	for ally in get_nodes_in_group("fighter_targets"):
		if ally != mob:
			ally.set_physics_process(false)
			ally.position = base+Vector2(820,417)
	var covers := get_nodes_in_group("dungeon_cover")
	var fence = covers[0]
	var pillar = covers[1]
	_expect(fence.position == base+Vector2(423,317) and pillar.position == base+Vector2(472,337),"回声拱廊的实际房间配置生成错位的木栅和石柱")
	mob.position = base+Vector2(345,317)
	hero.position = base+Vector2(575,317)
	mob.pace = 0
	var last: Vector2 = mob.position
	var travelled := 0.0
	var clipped := false
	for i in 360:
		await physics_frame
		clipped = clipped or Combat.blocked(covers,last,mob.position)
		travelled += last.distance_to(mob.position)
		last = mob.position
		if mob.telegraph > 0: break
	_expect(mob.telegraph > 0 and not clipped and travelled < 270,"怪物从贴墙的交错掩体绕到玩家身前出招，全程不穿墙或来回折返")
	mob.set_physics_process(false)
	mob.position = base+Vector2(356,318)
	var goal := base+Vector2(540,318)
	mob._walk(goal,0.1)
	_expect(mob.position.y > base.y+318,"完整木栅迫使怪物离开直线")
	hero.position = fence.position-Vector2(72,0)
	hero.facing = 1
	for i in 3:
		_tap(KEY_J)
		for frame in 42: await physics_frame
	var at: Vector2 = mob.position
	mob._walk(goal,0.1)
	var heading := at.direction_to(mob.position)
	_expect(not is_instance_valid(fence) and heading.dot(at.direction_to(goal))>0.999,"玩家拆栅后下一步立即改走直线")
	route.room = 0
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	var cart = field.cart
	var cart_start: Vector2 = cart.position
	mob = get_nodes_in_group("fighter_targets")[0]
	for ally in get_nodes_in_group("fighter_targets"):
		ally.set_physics_process(false)
		ally.position = Vector2(790,350)
	mob.position = cart_start-Vector2(73,3)
	goal = cart_start+Vector2(46,-3)
	mob._walk(goal,0.1)
	_expect(absf(mob.position.y-goal.y)>0.2,"矿车占道时选择绕行")
	hero.position = cart_start-Vector2(70,0)
	hero.facing = 1
	_tap(KEY_J)
	for i in 75: await physics_frame
	at = mob.position
	mob._walk(goal,0.1)
	_expect(cart.position.x > goal.x+32 and at.direction_to(mob.position).dot(at.direction_to(goal))>0.999,"实按 J 推开矿车后怪物立即使用腾出的路面")
	mob.position = cart.position+Vector2(0,2)
	at = mob.position
	var largest_step := 0.0
	for i in 30:
		last = mob.position
		mob._walk(at-Vector2(0,60),1.0/60.0)
		largest_step = maxf(largest_step,last.distance_to(mob.position))
	_expect(not cart.blocks_segment(mob.position,mob.position) and largest_step <= mob.speed/60.0+0.01,"被移动矿车挤入障碍边缘后能逐步脱身")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[COVER ROUTE] failures=",failures)
	quit(1 if failures else 0)
