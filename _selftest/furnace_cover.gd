extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")
var field
var hero
var boss
var fence
var stone

func frames(n: int) -> void:
	for i in n: await physics_frame

func room() -> void:
	route.room = route.DUNGEONS[1].boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	var covers := get_nodes_in_group("dungeon_cover")
	fence = covers[0]
	stone = covers[1]
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.boss: boss = mob
		else:
			mob.set_physics_process(false)
			mob.position = mob.bounds.position+Vector2(40,18)

func ready_cast(center: Vector2, direction: int, depth := 0.0, distance := 80.0) -> void:
	boss.position = center-Vector2(direction*distance,0)
	hero.position = center+Vector2(direction*55,depth)
	hero.facing = -direction
	boss.face = direction
	boss.next_heavy = true
	boss.pace = 0
	boss.recovery_left = 0
	boss.opening_left = 0
	field.grace = 0
	await frames(2)
	_expect(boss.signature.visible and boss.telegraph>0,"巨像从实际追击状态锁定喷火方向")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_furnace_cover_%d.cfg"%OS.get_process_id())
	await room()
	await ready_cast(stone.position,1,22)
	var safe: Vector2 = stone.position+Vector2(55,0)
	_expect(boss.signature.contains_point(hero.position) and not boss.signature.contains_point(safe),"石柱只挡自身宽度，左右两侧仍在火带内")
	_key(KEY_W,true)
	await frames(11)
	_key(KEY_W,false)
	await frames(23)
	_expect(route.hp == route.MAX_HP and boss.opening_left>0 and boss.flank_pillar == stone,"W 躲入柱影避开真实伤害，巨像记住掩体")
	var moved := false
	var clipped := false
	var previous: Vector2 = boss.position
	for i in 330:
		await physics_frame
		moved = moved or boss.tell_text() == "绕柱逼近"
		clipped = clipped or stone.blocks_segment(previous,boss.position)
		previous = boss.position
		if route.hp < route.MAX_HP: break
	_expect(moved and not clipped and boss.position.x>stone.position.x and route.hp<route.MAX_HP,"玩家继续蹲在柱后时，巨像绕到同侧再攻击")
	await room()
	var at: Vector2 = fence.position
	await ready_cast(at,-1)
	await frames(33)
	_expect(fence.hp == 12 and route.hp == route.MAX_HP and boss.opening_left > 0,"反向喷火时木栅承受一次 18 点伤害，玩家获得反击窗口")
	await ready_cast(at,-1)
	await frames(33)
	_expect(field.broken_cover.has(Vector2i(route.room,0)) and route.hp==route.MAX_HP,"烧穿木栅的这一击仍由木栅挡下")
	await ready_cast(at,-1)
	_expect(boss.signature.contains_point(hero.position),"木栅损毁后下一道预警覆盖原来藏身的位置")
	await frames(33)
	_expect(route.hp == route.MAX_HP-2*route.DUNGEONS[1].damage,"站在失去掩护的旧位置会被击倒")
	await room()
	fence.hp = 7
	await ready_cast(fence.position,1)
	_tap(KEY_J)
	await frames(19)
	_expect(boss.telegraph>0 and boss.signature.contains_point(hero.position),"在蓄力中实按 J 拆掉木栅，地面危险区及时更新")
	await frames(18)
	_expect(route.hp < route.MAX_HP,"蓄力中拆栅后结算与更新的预警一致")
	await room()
	stone.position = fence.position-Vector2(61,0)
	boss.receive_vent_hit(boss.max_hp/2)
	await ready_cast(fence.position,1,0,112)
	await frames(33)
	_expect(fence.hp==30 and route.hp==route.MAX_HP,"石柱挡住相同火路时，后排木栅不承受隔墙伤害")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[FURNACE COVER] failures=",failures)
	quit(1 if failures else 0)
