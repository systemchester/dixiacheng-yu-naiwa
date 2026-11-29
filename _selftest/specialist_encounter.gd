extends "res://_selftest/journey_route.gd"

const Blast := preload("res://world/powder_blast.gd")
const Keg := preload("res://world/powder_keg.gd")
const Combat := preload("res://actors/combat.gd")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_specialists_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	route.room = 1
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var field = current_scene
	var mobs := get_nodes_in_group("fighter_targets")
	var bomber
	var mender
	for mob in mobs:
		mob.set_physics_process(false)
		if mob.has_signal("bomb_thrown"):
			if mob.role == mob.Role.BOMBER: bomber = mob
			else: mender = mob
	var base := Vector2(field.ROOM_SPAN,0)
	var ally = mobs[0]
	var keg: Keg
	for cover in get_nodes_in_group("dungeon_cover"):
		if cover is Keg: keg = cover
	if not _expect(bomber != null and mender != null and keg != null,"断桥哨所生成投手、祭司与火药桶"):
		quit(1)
		return
	var player = field.player
	var actors: Node = field.get_node("Actors")
	var thorns: Node2D = get_nodes_in_group("brambles")[0]
	player.position = thorns.position
	_key(KEY_D,true)
	for i in 3: await physics_frame
	_expect(player.velocity.x > 0 and player.velocity.x < player.walk_speed*0.55,"步行进入荆棘后减速")
	_tap(KEY_SPACE)
	for i in 4: await physics_frame
	_expect(player.elevation > 0 and player.velocity.x > player.walk_speed*0.7,"跳跃可以越过荆棘")
	_key(KEY_D,false)
	for i in 60: await physics_frame
	ally.position = thorns.position
	var start: Vector2 = ally.position
	ally._walk(start+Vector2(70,0),0.1)
	_expect(ally.position.x > start.x and ally.position.x-start.x < ally.speed*0.06,"怪物也会被荆棘拖慢")
	player.position = base+Vector2(221,390)
	ally.position = player.position+Vector2(64,0)
	ally.face = -1
	ally.counter_swing.emit(false)
	ally.pace = 1.25
	ally._pursue(player.position-ally.position,0.1)
	_expect(ally.regroup_side != 0 and ally.position.x > player.position.x+64 and ally.position.y < player.position.y,"近战在收招后后撤并主动换线")
	player.position = keg.position+Vector2(0,18)
	bomber.position = base+Vector2(730,392)
	bomber.pace = 0
	bomber._physics_process(0.01)
	var locked: Vector2 = bomber.landing
	_expect(bomber.special_cast and locked == player.position,"投手在出手前锁定地面落点")
	bomber.receive_hit(1,1,0,false)
	_expect(not bomber.special_cast and bomber.telegraph == 0,"击中蓄力投手会取消投弹")
	bomber.spell_rest = 0
	bomber.hit_grace = 0
	bomber.pace = 0
	bomber._physics_process(0.01)
	player.position += Vector2(0,68)
	var player_hp: int = route.hp
	bomber._physics_process(0.6)
	var bomb: Blast = actors.get_child(-1) as Blast
	if not _expect(bomb != null and bomb.position == locked,"抛出的油弹不会追随躲开的玩家"):
		quit(1)
		return
	bomb._physics_process(bomb.fuse)
	_expect(keg.burning and route.hp == player_hp,"诱导投弹点燃火药桶，离开预警圈可免伤")
	var keg_blast: Blast = actors.get_child(-1) as Blast
	ally.position = keg.position+Vector2(45,5)
	var old_hp: int = ally.hp
	keg_blast._physics_process(keg_blast.fuse)
	_expect(ally.hp < old_hp and not keg.is_in_group("dungeon_cover"),"火药桶炸伤附近敌人并打开通路")
	var after: int = ally.hp
	keg_blast._physics_process(0.01)
	_expect(ally.hp == after and field.broken_cover.has(Vector2i(1,2)),"同一次爆炸只结算一次且记住房间状态")
	mender.position = ally.position-Vector2(80,0)
	mender.pace = 0
	mender._physics_process(0.01)
	_expect(mender.special_cast and mender.patient == ally,"祭司优先救助血量低的同伴")
	mender.receive_hit(1,1,0,false)
	_expect(not mender.special_cast and ally.hp == after,"引导治疗可以打断")
	mender.hit_grace = 0
	mender.spell_rest = 0
	mender.pace = 0
	mender._physics_process(0.01)
	mender._physics_process(0.6)
	_expect(ally.hp == after,"治疗结束引导后先发出可拦截的灵光")
	for frame in 70:
		if ally.hp > after: break
		await physics_frame
	_expect(ally.hp > after and ally.hp <= ally.max_hp and mender.spell_rest > 0,"治疗完成后只回复一次并进入冷却")
	# Use a normal weapon sweep on an unlit keg in a different encounter.
	for mob in mobs: mob.receive_hit(mob.max_hp,1,0,false)
	route.room = 0
	field._room()
	for cover in get_nodes_in_group("dungeon_cover"):
		if cover is Keg: keg = cover
	Combat.strike(self,keg.position-Vector2(60,0),1,82,0,8)
	_expect(keg.burning,"普通刀击能点燃火药桶")
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_hit(mob.max_hp,1,0,false)
	route.room = 1
	field._room()
	_expect(not get_nodes_in_group("dungeon_cover").any(func(c): return c is Keg),"返回已清房间不会刷新火药桶")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[SPECIALISTS] failures=",failures)
	quit(1 if failures else 0)
