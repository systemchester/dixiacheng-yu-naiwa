extends "res://_selftest/journey_route.gd"

var hero
var mage
var fence
var ally

func _setup() -> void:
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(14,16)
	mage = party[2]
	ally = party[1]
	hero = current_scene.player
	fence = get_nodes_in_group("dungeon_cover")[0]
	hero.position = fence.position+Vector2(46,0)
	hero.facing = -1
	mage.position = fence.position-Vector2(98,0)
	mage.pace = 0

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _cast() -> void:
	mage.set_physics_process(true)
	await _frames(2)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_fencebolt_%d.cfg"%OS.get_process_id())
	await _setup()
	_tap(KEY_Z)
	await _frames(35)
	_expect(fence.hp > 0 and fence.hp <= fence.CHARGE_DAMAGE,"玩家上挑能把普通木栅打出缺口")
	await _cast()
	_expect(mage.tell_text() == "瞄准残栅" and mage.breach_id == fence.get_instance_id(),"咒师认出挡路的残栅并提前标出落点")
	var locked: Vector2 = mage.aim
	_key(KEY_S,true)
	await _frames(10)
	_key(KEY_S,false)
	_expect(mage.aim == locked and mage.breach_point == fence.position,"玩家换线后不追踪，落点与提示一致")
	_key(KEY_W,true)
	await _frames(10)
	_key(KEY_W,false)
	for i in 80:
		if current_scene.broken_cover.has(Vector2i(0,0)): break
		await physics_frame
	_expect(current_scene.broken_cover.has(Vector2i(0,0)) and route.hp == route.MAX_HP and mage.opening_left > 0,"木栅截停并消耗飞弹，成功破栅后暴露反击窗口")
	var exploited: Array[bool] = []
	mage.opening_exploited.connect(func(): exploited.append(true))
	_key(KEY_A,true)
	for i in 40:
		if hero.position.x < mage.position.x+60: break
		await physics_frame
	_key(KEY_A,false)
	_tap(KEY_J)
	await _frames(22)
	_expect(exploited == [true] and mage.hp < mage.max_hp,"穿过缺口实按 J 命中破绽")

	await _setup()
	await _cast()
	_expect(mage.breach_id == 0,"完整栅栏不触发破栅技")
	await _setup()
	fence.hp = 9
	ally.position = mage.position+Vector2(45,0)
	await _cast()
	_expect(mage.breach_id == 0,"友军挡在飞弹与木栅之间时不出手")
	await _setup()
	fence.hp = 9
	await _cast()
	await _frames(32)
	ally.position = mage.position+Vector2(54,0)
	await _frames(38)
	_expect(ally.hp < ally.max_hp and fence.hp == 9 and route.hp == route.MAX_HP,"飞弹离手后横穿射线的敌人会误伤，身后的木栅完好")

	await _setup()
	fence.hp = 9
	await _cast()
	hero.position = mage.position+Vector2(49,0)
	hero.facing = -1
	_tap(KEY_J)
	await _frames(78)
	_expect(mage.breach_id == 0 and mage.hp < mage.max_hp and fence.hp == 9 and route.hp == route.MAX_HP,"打断蓄力不会留下幽灵飞弹")

	route.dungeon = 1
	route.room = 5
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	var field = current_scene
	var hopper = field.hopper
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(12,12)
	mage = party[2]
	ally = party[3]
	fence = get_nodes_in_group("dungeon_cover")[0]
	hero = field.player
	hero.position = hopper.position
	mage.position = fence.position+Vector2(118,-4)
	mage.pace = 0
	ally.position = hopper.position+Vector2(36,12)
	await _cast()
	_expect(mage.breach_id == 0 and hopper.state == hopper.State.LOADED,"悬矿仓有同伴站在落点时不拆承重栅")
	ally.position = mage.bounds.end-Vector2(12,12)
	await _frames(3)
	_expect(mage.tell_text() == "瞄准残栅","同伴让开后咒师才瞄准木栅")
	for i in 110:
		await physics_frame
		if hopper.state == hopper.State.FALLING: break
	_expect(hopper.state == hopper.State.FALLING and hopper.tied_to_fence,"真实飞弹拆除承重栅后矿斗开始落矿")
	ally.position = hopper.position
	var hp_before: int = ally.hp
	_key(KEY_A,true)
	await _frames(31)
	_key(KEY_A,false)
	await _frames(30)
	_expect(ally.hp == hp_before-hopper.DAMAGE and route.hp == route.MAX_HP,"玩家撤出落点，留下的追兵承受一次落矿")
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
	route.room = 3
	field._room()
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
	route.room = 5
	field._room()
	_expect(field.hopper.state == hopper.State.EMPTY and not field.hopper.enabled and not route.bounty_met,"折返不重置木栅或矿斗，铸铁长廊的悬赏仍独立")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[FENCE BOLT] failures=",failures)
	quit(1 if failures else 0)
