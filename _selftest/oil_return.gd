extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")
const Evasion := preload("res://world/trap_evasion.gd")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_oil_%d.cfg" % OS.get_process_id())
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var field = current_scene
	var hero = field.player
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = Vector2(853,331)
	var thrower = party[0]
	var victim = party[4]
	var rogue = party[1]
	hero.position = Vector2(420,400)
	hero.facing = 1
	thrower.position = Vector2(643,400)
	thrower.pace = 0
	thrower.set_physics_process(true)
	var bomb
	for i in 80:
		await physics_frame
		var thrown := get_nodes_in_group("incoming_oil_bombs")
		if not thrown.is_empty():
			bomb = thrown[0]
			break
	if not _expect(is_instance_valid(bomb),"投手从正常出招流程抛出火油弹"):
		quit(1)
		return
	var hp_before: int = route.hp
	var contacts: Array[Vector2] = []
	bomb.batted.connect(func(point: Vector2): contacts.append(point))
	for i in 50:
		if bomb.elapsed >= bomb.fuse*0.53: break
		await physics_frame
	_tap(KEY_J)
	for i in 22:
		await physics_frame
		if not contacts.is_empty(): break
	if not _expect(contacts.size() == 1 and bomb.return_direction == 1,"闪金后实际按 J 可把下落的油弹打向面前"):
		quit(1)
		return
	var goal: Vector2 = bomb.position
	_expect(goal.x > hero.position.x+145 and bomb.is_in_group(Evasion.WARNING_GROUP),"新落点朝出刀方向移动，敌人可识别危险")
	victim.position = goal
	rogue.position = goal+Vector2(-30,12)
	rogue.set_physics_process(true)
	var escaped := false
	for i in 48:
		await physics_frame
		if rogue.trap_evasion.refuge.is_finite(): escaped = true
		if bomb.fired: break
	_expect(escaped and rogue.hp == rogue.max_hp,"伏击手看到回弹落点后走出爆炸圈")
	_expect(bomb.fired and victim.hp < victim.max_hp and route.hp == hp_before,"回弹炸伤新落点的怪物，原落点玩家免伤")
	var remaining: int = victim.hp
	bomb._physics_process(0.01)
	_expect(victim.hp == remaining and contacts.size() == 1 and not bomb.is_in_group(Evasion.WARNING_GROUP),"单枚油弹只回击和爆炸一次")
	var learned: bool = thrower.lead_next_throw
	thrower.set_physics_process(false)
	_key(KEY_D,true)
	for frame in 9: await physics_frame
	thrower.position = hero.position+Vector2(198,-23)
	thrower.pace = 0
	thrower.spell_rest = 0
	thrower.recovery_left = 0
	thrower.hit_grace = 0
	# Aiming samples the live velocity only once, at the start of the next cast.
	thrower._pursue(hero.position-thrower.position,1.0/60.0)
	var predicted: Vector2 = thrower.landing
	_expect(learned and thrower.special_cast and predicted.x > hero.position.x+8 and not thrower.lead_next_throw,"投手下一抛根据玩家真实移速预判落点")
	_key(KEY_D,false)
	_key(KEY_W,true)
	for frame in 8: await physics_frame
	_key(KEY_W,false)
	_expect(predicted == thrower.landing,"改变走位后，已圈定的预判落点不会追踪")
	thrower.receive_hit(1,1,0,false)

	hero.position = Vector2(198,345)
	field._throw_bomb(Vector2(303,302),Vector2(219,345))
	bomb = get_nodes_in_group("incoming_oil_bombs")[0]
	bomb.set_physics_process(false)
	Combat.strike(self,hero.position,1,150,0,12)
	_expect(bomb.return_direction == 0,"刚离手时挥剑不能提前改向")
	bomb._physics_process(bomb.fuse*0.76)
	Combat.strike(self,hero.position,-1,150,0,12)
	Combat.strike(self,hero.position+Vector2(0,34),1,150,0,12)
	Combat.strike(self,hero.position,1,150,124,12)
	var fence = get_nodes_in_group("dungeon_cover")[0]
	fence.position = hero.position+Vector2(31,0)
	Combat.strike(self,hero.position,1,150,0,4)
	_expect(bomb.return_direction == 0,"背向、错线、过高和隔着栅栏的刀均无法回击")
	victim.position = bomb.position
	bomb._physics_process(bomb.fuse)
	_expect(victim.hp == remaining and route.hp < hp_before,"漏掉的原弹照常伤人，同伴不会被原弹炸伤")
	var keg
	for cover in get_nodes_in_group("dungeon_cover"):
		if cover.has_signal("ignited"): keg = cover
	var loft: Vector2 = keg.position-Vector2(155,0)
	field._throw_bomb(loft+Vector2.UP*43,loft)
	bomb = get_nodes_in_group("incoming_oil_bombs")[0]
	bomb._physics_process(bomb.fuse*0.75)
	Combat.strike(self,loft-Vector2(52,0),1,140,0,12)
	bomb._physics_process(bomb.fuse)
	_expect(bomb.position.is_equal_approx(keg.position) and keg.burning,"把油弹挑向火药桶会点燃引线")
	var edge: Vector2 = hero.floor_bounds.position+Vector2(18,12)
	field._throw_bomb(edge+Vector2.UP*43,edge)
	bomb = get_nodes_in_group("incoming_oil_bombs")[0]
	bomb._physics_process(bomb.fuse*0.75)
	Combat.strike(self,edge+Vector2(48,0),-1,140,0,12)
	_expect(bomb.return_direction == -1 and bomb.position.x == hero.floor_bounds.position.x,"朝左回击至场地边缘时新落点留在本房间")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[OIL] failures=",failures)
	quit(1 if failures else 0)
