extends "res://_selftest/journey_route.gd"

var entrances := 0
var rooms: Dictionary = {}
var unsafe_feet := 0
var crowded := 0
var door_crowding := 0
var blocked_gates := 0

func _check(field, data: Dictionary) -> void:
	var party := get_nodes_in_group("fighter_targets")
	var bounds: Rect2 = field.player.floor_bounds
	var hero: Vector2 = field.player.position
	var feet: Array[Vector2] = [hero]
	var covers := get_nodes_in_group("dungeon_cover")
	for gate in field.exits:
		if not gate.way.y: continue
		var approach := Vector2(gate.position.x,bounds.get_center().y)
		for cover in covers:
			if cover.blocks_segment(approach,gate.position,16): blocked_gates += 1
	entrances += 1
	rooms[Vector2i(route.dungeon,route.room)] = true
	_expect(field.living == data.count[route.room] and party.size() == field.living,"进门时编队人数与房间配置一致")
	for mob in party:
		var point: Vector2 = mob.position
		var gap := point-hero
		if gap.length() < 115 or (gap/Vector2(174,88)).length_squared() < 1: door_crowding += 1
		for i in range(1,feet.size()):
			if ((point-feet[i])/Vector2(62,33)).length_squared() < 1: crowded += 1
		feet.append(point)
	for point in feet:
		var blocked := not bounds.has_point(point)
		for cover in covers:
			var split: Vector2 = (point-cover.position).abs()
			if split.x < cover.HALF.x+12 and split.y < cover.HALF.y+8: blocked = true
		if is_instance_valid(field.briars) and field.briars.touches(point,0): blocked = true
		if is_instance_valid(field.vent) and ((point-field.vent.position)/field.vent.PLATE).length_squared() <= 1: blocked = true
		if blocked: unsafe_feet += 1

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_formations_%d.cfg" % OS.get_process_id())
	for dungeon in route.DUNGEONS.size():
		route.dungeon = dungeon
		var data: Dictionary = route.DUNGEONS[dungeon]
		for source in data.count.size():
			for way in route.neighbors(source):
				route.room = source
				change_scene_to_file(data.scene)
				await scene_changed
				var field = current_scene
				if source == 0 and way == route.neighbors(0).keys()[0]: _check(field,data)
				for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
				var target: int = route.neighbors(source)[way]
				for gate in field.exits:
					if gate.room_target != target: continue
					field.player.position = gate.position
					field._physics_process(0)
					break
				_expect(route.room == target,"经过已解封的实际出口到达相邻房间")
				_check(field,data)
	_expect(unsafe_feet == 0,"每个入口的玩家与怪物都落在可行走位置，避开实体、荆棘及踏板")
	_expect(crowded == 0 and door_crowding == 0,"怪物不互相重叠，进门时给玩家留出走位距离")
	_expect(blocked_gates == 0,"从房间中央走向南北出口有一条足够宽的通道")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[FORMATIONS] rooms=",rooms.size()," entrances=",entrances," unsafe=",unsafe_feet," overlaps=",crowded," near_door=",door_crowding," blocked_gates=",blocked_gates," failures=",failures)
	quit(1 if failures else 0)
