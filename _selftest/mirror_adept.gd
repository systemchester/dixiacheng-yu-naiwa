extends "res://_selftest/journey_route.gd"

var mage
var hero
var field

func _room(room: int) -> void:
	route.room = room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[3].scene)
	await scene_changed
	field = current_scene
	hero = field.player
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.has_signal("ray_hit"): mage = mob
		else:
			mob.position = hero.floor_bounds.end-Vector2(15,12)
			mob.set_physics_process(false)
	mage.pace = 0
	var origin := Vector2(room*field.ROOM_SPAN,0)
	hero.position = origin+Vector2(320,354)
	mage.position = origin+Vector2(405,324)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_mirror_%d.cfg" % OS.get_process_id())
	for mode in ["hit","step","hop","incoming","guard","back","shatter","direct","interrupt","cover"]:
		await _room(1 if mode in ["direct","interrupt","cover"] else 2)
		if mode == "shatter":
			mage.position = field.ward.position+Vector2(131,28)
			hero.position = field.ward.position-Vector2(52,0)
			field.ward.hp = 8
		if mode == "cover":
			var stone = get_nodes_in_group("dungeon_cover")[1]
			mage.position = stone.position-Vector2(90,0)
			hero.position = stone.position+Vector2(85,0)
		if mode == "interrupt": mage.position = hero.position+Vector2(85,0)
		if mode in ["guard","back"]:
			mage.position = field.ward.position+Vector2(-89,39)
			hero.position = field.ward.position+Vector2(-56,-16)
		hero.facing = -1 if mode == "back" else 1
		for i in 2: await physics_frame
		if mode == "cover":
			_expect(mage.telegraph <= 0,"无星晶时石柱可以挡住镜使的瞄准")
			continue
		var bounce: bool = field.ward != null
		_expect(mage.telegraph > 0 and mage.relaying == bounce and mage.ray.size() == (3 if bounce else 2),"两条预警线经星晶折射" if bounce else "没有星晶时仅预警一道直线")
		var locked: PackedVector2Array = mage.ray.duplicate()
		var before: int = mage.hp
		match mode:
			"step": _key(KEY_S,true)
			"hop": _tap(KEY_SPACE)
			"incoming": hero.position = locked[0].lerp(locked[1],0.5)
			"guard","back": _key(KEY_H,true)
			"interrupt","shatter": _tap(KEY_J)
		for i in 36: await physics_frame
		_key(KEY_S,false)
		_key(KEY_H,false)
		match mode:
			"hit","direct","hop":
				_expect(route.hp == route.MAX_HP-route.DUNGEONS[3].damage and mage.flare_left > 0,"实际光束只造成一次普通怪伤害")
				if bounce:
					_expect(get_nodes_in_group("dungeon_cover")[0].blocks_segment(mage.position,hero.position),"镜使和玩家被木栅隔开时仍可借星晶从另一方向命中")
			"step":
				_expect(route.hp == route.MAX_HP and mage.ray == locked and mage.flare_left > 0,"走出预警光路可免伤")
			"incoming":
				_expect(route.hp < route.MAX_HP,"站入镜使到星晶这一段同样受击")
			"guard","back":
				_expect((route.hp == route.MAX_HP) == (mode == "guard"),"折射后的防御方向以星晶为准")
			"interrupt":
				_expect(route.hp == route.MAX_HP and mage.hp < before and mage.ray.is_empty() and mage.flare_left <= 0,"正面抢招撤掉所有光束和攻击判定")
			"shatter":
				_expect(field.broken_cover.has(Vector2i(2,3)) and mage.opening_left > 0 and mage.ray.is_empty() and route.hp == route.MAX_HP,"出手前砍碎星晶立即打断折射并暴露破绽")
				hero.position = mage.position-Vector2(60,0)
				_tap(KEY_J)
				for i in 19: await physics_frame
				_expect(mage.hp < before and mage.opening_left == 0,"抢攻镜使可消耗拆晶打出的破绽")
	await _room(3)
	_expect(mage.title == "折光镜使" and field.ward != null,"镜光祭台编队也带有镜使和星晶")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[MIRROR] failures=",failures)
	quit(1 if failures else 0)
