extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")
const Bolt := preload("res://world/spell_bolt.gd")

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_cart_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	route.room = 0
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	var field = current_scene
	var cart = field.cart
	var player = field.player
	var mobs := get_nodes_in_group("fighter_targets")
	for mob in mobs:
		mob.set_physics_process(false)
		mob.position = Vector2(822,324)
	var start: Vector2 = cart.position
	player.position = start-Vector2(63,0)
	player.facing = 1
	var target = mobs[0]
	target.position = start+Vector2(97,0)
	target.counter()
	var hp: int = target.hp
	_tap(KEY_J)
	await _frames(50)
	_expect(cart.position.x > start.x+40 and cart.speed == 0 and target.hp < hp and cart.position.x < target.position.x-37,"J 推车撞伤敌人，车头停在目标前")
	_expect(target.telegraph == 0 and target.hit_grace > 0 and target.bleed_left == 0,"车头能打断蓄力，环境撞击不施加刀伤出血")
	var after: int = target.hp
	cart.strike(12,1)
	await _frames(5)
	_expect(target.hp == after,"紧贴目标反复敲车不会重复结算撞击")
	player.position = cart.position-Vector2(74,0)
	var bolt := Bolt.new()
	bolt.target = player
	bolt.position = cart.position+Vector2(43,0)
	bolt.direction = Vector2.LEFT
	field.get_node("Actors").add_child(bolt)
	bolt._physics_process(0.15)
	_expect(bolt.is_queued_for_deletion() and cart.speed == 0,"停下的矿车挡住飞弹")
	var charger = mobs[3]
	target.position = Vector2(812,339)
	charger.position = cart.position+Vector2(48,0)
	charger.rush_left = charger.RUSH_TIME
	charger.aim = Vector2.LEFT
	charger._rush(0.1)
	_expect(charger.rush_left == 0 and cart.speed < 0,"冲锋从右撞上矿车会把车向左推出")
	var player_hp: int = route.hp
	await _frames(40)
	_expect(route.hp < player_hp and cart.speed == 0 and cart.position.x-player.position.x >= 40,"车身碰到玩家只结算一次，停车后不穿身")
	player.position = start+Vector2(100,-75)
	charger.position = Vector2(833,340)
	for i in 4:
		cart.strike(28,-1)
		await _frames(74)
	_expect(is_equal_approx(cart.position.x,cart.rail_start.x),"西端挡块能截停车轮")
	cart.strike(20,-1)
	_expect(cart.speed == 0,"向挡块方向继续攻击不会穿出轨道")
	# Test the moving cover against a solid object instead of only its rail limits.
	var pillar = get_nodes_in_group("dungeon_cover")[1]
	var old: Vector2 = pillar.position
	pillar.position = cart.position+Vector2(111,0)
	await _frames(2)
	cart.strike(30,1)
	await _frames(56)
	_expect(cart.speed == 0 and absf(pillar.position.x-cart.position.x-50) < 2,"车身和石柱碰撞，车停在石柱表面")
	pillar.position = old
	cart.strike(30,1)
	for mob in mobs: mob.receive_vent_hit(mob.hp)
	await _frames(8)
	var parked := float(cart.global_position.x-cart.rail_start.x)
	route.room = 1
	field._room()
	await _frames(2)
	_expect(field.cart.position.x > field.ROOM_SPAN and is_equal_approx(field.cart.position.x-field.cart.rail_start.x,72),"新房间使用自己的矿轨和初始位置")
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
	route.room = 0
	field._room()
	await _frames(2)
	_expect(is_equal_approx(field.cart.position.x-field.cart.rail_start.x,parked) and field.cart.speed == 0,"返回时停在离开前的位置，不会继续无主撞击")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[CART] failures=",failures)
	quit(1 if failures else 0)
