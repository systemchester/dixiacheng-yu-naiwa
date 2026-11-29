extends SceneTree

# Starts from the configured game entry and drives the same keyboard events as a player.
var failures := 0
var held := {}
var route: Node

func _initialize() -> void:
	_run.call_deferred()

func _key(code: Key, pressed: bool) -> void:
	if held.get(code,false) == pressed:
		return
	held[code] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)

func _click(point: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)

func _expect(ok: bool, message: String) -> bool:
	print("[ROUTE] ", "PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1
	return ok

func _scene(path: String) -> bool:
	for frame in range(600):
		if current_scene and current_scene.scene_file_path == path and not route.changing:
			return true
		await physics_frame
	return false

func _walk(code: Key, path: String) -> bool:
	_key(code,true)
	var arrived := await _scene(path)
	_key(code,false)
	return _expect(arrived,path)

func _walk_right_to(x: float) -> bool:
	_key(KEY_D,true)
	for frame in range(320):
		if current_scene.player.position.x >= x:
			_key(KEY_D,false)
			return true
		await physics_frame
	_key(KEY_D,false)
	return _expect(false,"步行到 %s" % x)

func _idle_plays(sprite: AnimatedSprite2D, caption: String) -> bool:
	var frames := sprite.sprite_frames
	var start := sprite.frame
	for i in range(18):
		await process_frame
		if sprite.frame != start:
			break
	return _expect(sprite.is_playing() and frames.get_animation_loop(&"idle") and frames.get_frame_count(&"idle") > 2 and sprite.frame != start, caption + " 待机循环播放")

func _visit_resident(node_name: String) -> bool:
	var resident = current_scene.get_node("Actors/" + node_name)
	if not await _idle_plays(resident.get_node("Sprite"),resident.display_name):
		return false
	if not await _walk_right_to(resident.position.x - 30):
		return false
	_tap(KEY_J)
	await physics_frame
	if not _expect(resident.talking and resident.line_index == 0, resident.display_name + " 开始交谈"):
		return false
	for i in range(1, resident.dialogue.size()):
		_tap(KEY_J)
		await physics_frame
		if not _expect(resident.talking and resident.line_index == i, resident.display_name + " 对话翻页"):
			return false
	_tap(KEY_J)
	return _expect(not resident.talking, resident.display_name + " 对话结束")

func _combat(field, player) -> bool:
	# Let enemies approach, then attack through the real skill and combo inputs.
	var approach := preload("res://world/cover_navigation.gd").new()
	for frame in range(9000):
		if not is_instance_valid(field) or route.changing: return _expect(false,"清场前存活")
		if field.living == 0: break
		var target: Node2D
		var nearest := INF
		for mob in get_nodes_in_group("fighter_targets"):
			var distance: float = mob.position.distance_to(player.position)
			if distance < nearest:
				target = mob
				nearest = distance
		if target != null:
			var diff := target.position - Vector2(player.position)
			var covers := get_nodes_in_group("dungeon_cover")
			var detour: bool = absf(diff.x)>102 and preload("res://actors/combat.gd").blocked(covers,player.position,target.position,18)
			if detour:
				approach.configure(player.floor_bounds,covers,22)
				var walk := approach.next_point(player.position,target.position)-Vector2(player.position)
				_key(KEY_S,walk.y > 1)
				_key(KEY_W,walk.y < -1)
				_key(KEY_A,walk.x < -2)
				_key(KEY_D,walk.x > 2)
			else:
				_key(KEY_S,diff.y > 12)
				_key(KEY_W,diff.y < -12)
				_key(KEY_A,diff.x < -102 or (diff.x < -5 and player.facing == 1))
				_key(KEY_D,diff.x > 102 or (diff.x > 5 and player.facing == -1))
			if absf(diff.x) < 135 and absf(diff.y) < 32:
				if frame % 40 == 0: _tap(KEY_U)
				elif frame % 61 == 0: _tap(KEY_L)
				elif frame % 9 == 0: _tap(KEY_J)
		await physics_frame
	for code in [KEY_A,KEY_D,KEY_W,KEY_S]: _key(code,false)
	if not _expect(field.living == 0 and not field.exits[0].locked,"实战清场开门"): return false
	return true

func _cross_room(field, way: Vector2i, target: int) -> bool:
	var gate
	for candidate in field.exits:
		if candidate.way == way and candidate.room_target == target:
			gate = candidate
	if not _expect(gate != null and not gate.locked, "路线与实际出口对应"): return false
	var code: Key = {Vector2i.LEFT:KEY_A,Vector2i.RIGHT:KEY_D,Vector2i.UP:KEY_W,Vector2i.DOWN:KEY_S}[way]
	var before: int = route.room
	for frame in range(500):
		var offset: Vector2 = gate.position-field.player.position
		if way.x:
			_key(KEY_S,offset.y > 8)
			_key(KEY_W,offset.y < -8)
		else:
			_key(KEY_D,offset.x > 8)
			_key(KEY_A,offset.x < -8)
		_key(code,true)
		await physics_frame
		if route.changing or route.room != before or not is_instance_valid(field): break
	for key in [KEY_W,KEY_S,KEY_A,KEY_D]: _key(key,false)
	return _expect(route.room == target if target >= 0 else await _scene(route.RESULT),"通过出口到达目标")

func _arena(index: int) -> bool:
	if index == 1:
		_click(current_scene.CARDS[1].get_center())
		_expect(current_scene.selected == 1 and not route.changing,"鼠标选择熔炉")
		_click(current_scene.MAP_ENTER.get_center())
	else:
		for i in range(route.DUNGEONS.size()):
			if current_scene.selected == index: break
			_tap(KEY_D if current_scene.selected < index else KEY_A)
		_tap(KEY_J)
	var data: Dictionary = route.DUNGEONS[index]
	if not _expect(await _scene(data.scene),data.title): return false
	var field = current_scene
	var player = field.player
	var paths := [[0,1,0,3,4,5,2], [0,5,3,1,3,4,2], [0,6,5,6,0,4,2,1,5,1,2,3], [0,7,5,7,0,1,2,3,4,6]]
	var path: Array = paths[index]
	var seen := {}
	var initial_enemies := 0
	var reinforcements: Array[NodePath] = []
	var count_arrival := func(node: Node):
		if node.has_signal("fallen"): reinforcements.append(node.get_path())
	for step_index in range(path.size()):
		var room: int = path[step_index]
		var count: int = 0 if seen.has(room) else data.count[room]
		initial_enemies += count
		seen[room] = true
		if not _expect(route.room == room and field.living == count,"房间和遭遇数量"): return false
		_expect(field.exits[0].locked == (count>0),"清场才开门")
		if count == 0 and data.count[room] == 0:
			_expect(room in field.cleared_rooms,"补给室计入已清场")
		var bosses := 0
		for mob in get_nodes_in_group("fighter_targets"):
			if mob.boss: bosses += 1
		_expect(bosses == (1 if room in [data.boss_room,data.get("element_room",-1)] and count>0 else 0),"首领配置")
		_expect((field.hud.boss_max_hp > 0) == (bosses == 1),"固定血条仅在首领遭遇时出现")
		if bosses == 1:
			_expect(field.hud.boss_hp == field.hud.boss_max_hp and field.hud.boss_name == (field.hud.boss_actor.NAMES[data.element_kind] if room == data.get("element_room",-1) else data.boss),"首领血条名称与初始生命")
		var guided := 0
		for gate in field.exits:
			if gate.guided:
				guided += 1
				_expect(gate.room_target == route.next_room_toward(room,data.boss_room),"引导指向首领或通关出口")
			_expect(gate.boss_gate == (gate.room_target >= 0 and gate.room_target in [data.boss_room,data.get("element_room",-1)] and gate.room_target not in field.cleared_rooms),"首领入口标记")
		_expect(guided == 1,"每个房间仅一个主线方向")
		if count > 0:
			field.get_node("Actors").child_entered_tree.connect(count_arrival)
			var cleared := await _combat(field,player)
			field.get_node("Actors").child_entered_tree.disconnect(count_arrival)
			if not cleared: return false
		if bosses == 1:
			_expect(field.hud.boss_hp == 0,"首领死亡归零")
		_tap(KEY_M)
		_expect(field.hud.map_open and paused and field.hud.minimap.cells.size() == data.rooms.size() and room in field.hud.visited_rooms,"迷宫小地图与当前房间一致")
		_tap(KEY_ESCAPE)
		_expect(not field.hud.map_open and not paused,"关闭大地图不打开菜单")
		if step_index+1 < path.size():
			var next: int = path[step_index+1]
			var way: Vector2i = data.cells[next]-data.cells[room]
			var hp_before: int = route.hp
			var gets_supply: bool = data.count[next] == 0 and next not in field.cleared_rooms
			if not await _cross_room(field,way,next): return false
			if data.count[next] == 0:
				var expected := mini(hp_before+45,route.MAX_HP) if gets_supply else hp_before
				if not _expect(route.hp == expected, "补给只在首次到达生效"): return false
		else:
			if not await _cross_room(field,Vector2i.RIGHT,-1): return false
	return _expect(route.won and route.kills == initial_enemies+reinforcements.size(),"通关击败数与沿途守军和实际到场的援兵一致")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_route_times_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if not _expect(await _scene(route.LOGIN),"默认入口为登录界面"): quit(1); return
	_tap(KEY_J)
	if not _expect(await _scene(route.ROSTER),"开始游戏进入角色选择"): quit(1); return
	for slot in ["Ranger","Brawler","Mage"]:
		if not await _idle_plays(current_scene.get_node(slot),slot): quit(1); return
	for x in [368,592,815]:
		_click(Vector2(x,300))
		_click(Vector2(x,430))
		_expect(not route.changing and current_scene.scene_file_path == route.ROSTER,"备用角色不可出战")
	_tap(KEY_J)
	if not _expect(await _scene(route.HOME),"剑士确认后进入赛利亚的房间"): quit(1); return
	_expect(current_scene.get_node_or_null("Actors/Saidoubao") != null,"赛包豆在房间内")
	_tap(KEY_F5)
	if not await _walk(KEY_D,route.STREET): quit(1); return
	_expect(not current_scene.player.ha_enabled,"音效设置跨场景保留")
	_tap(KEY_F5)
	if not await _walk(KEY_W,route.TAVERN): quit(1); return
	if not await _walk(KEY_A,route.STREET): quit(1); return
	_expect(current_scene.player.position.distance_to(Vector2(123,365)) < 10,"离开酒馆回到街边入口")
	if not await _visit_resident("Courier"): quit(1); return
	if not await _walk_right_to(520): quit(1); return
	if not await _walk(KEY_W,route.ARTISAN): quit(1); return
	if not await _visit_resident("Danjin"): quit(1); return
	if not await _visit_resident("Kiri"): quit(1); return
	if not await _walk(KEY_D,route.MARKET): quit(1); return
	_tap(KEY_M)
	_expect(current_scene.hud.map_open and current_scene.hud.minimap.town_id >= 0,"灯市街区导览")
	_tap(KEY_M)
	if not await _walk(KEY_D,route.PORT): quit(1); return
	if not await _walk(KEY_D,route.TIDE_SELECT): quit(1); return
	_tap(KEY_ESCAPE)
	if not _expect(await _scene(route.PORT),"码头出征取消后返回码头"): quit(1); return
	if not await _walk(KEY_D,route.TIDE_SELECT): quit(1); return
	_tap(KEY_D)
	_expect(current_scene.selected == 5,"横向选择潮心圣殿")
	_tap(KEY_J)
	if not _expect(await _scene(route.DUNGEONS[5].scene),"从码头进入潮心圣殿"): quit(1); return
	_tap(KEY_ESCAPE)
	var pause_menu = current_scene.get_node("Interface/DungeonPause")
	_expect(paused and pause_menu.visible,"Esc 打开副本暂停菜单")
	_tap(KEY_J)
	_expect(not paused and not pause_menu.visible,"默认选项继续战斗")
	_tap(KEY_ESCAPE)
	_tap(KEY_S)
	_tap(KEY_J)
	if not _expect(await _scene(route.PORT),"从副本撤退回出发码头"): quit(1); return
	if not await _walk(KEY_A,route.MARKET): quit(1); return
	if not await _walk(KEY_A,route.ARTISAN): quit(1); return
	if not await _walk(KEY_A,route.STREET): quit(1); return
	_expect(current_scene.player.position.distance_to(Vector2(520,365)) < 10,"工匠广场返回对应街口")
	if not await _walk(KEY_A,route.HOME): quit(1); return
	if not await _walk(KEY_D,route.STREET): quit(1); return
	for index in range(4):
		if not await _walk(KEY_D,route.SELECT): quit(1); return
		if index == 0:
			_tap(KEY_ESCAPE)
			if not _expect(await _scene(route.STREET),"取消选图返回街区"): quit(1); return
			if not await _walk(KEY_D,route.SELECT): quit(1); return
		if not await _arena(index): quit(1); return
		var finish_time: float = route.run_seconds
		_expect(route.picked_gold > 0 and route.gold >= route.picked_gold,"副本实战走过掉落金币并入账")
		_expect(route.best_combo > 0 and finish_time > 0 and route.best_clear_time(index) == roundi(finish_time*100),"本次实战产生连击、用时和首通纪录")
		var previous_gold: int = route.gold
		var card_index := 0
		if index != 2:
			var result = current_scene
			for i in range(40): await process_frame
			if index == 0:
				card_index = 2
				_click(result._card_rect(card_index).get_center())
			else:
				card_index = 1
				_tap(KEY_D)
				_tap(KEY_J)
			_tap(KEY_J)
			_click(result._card_rect(3).get_center())
			_expect(route.claimed_card == card_index and not route.changing,"翻牌中重复输入只领一次")
			for i in range(50): await process_frame
			_expect(result.phase == result.Phase.REVEALED,"翻牌完成后显示奖励")
		_tap(KEY_ESCAPE)
		_expect(is_equal_approx(route.run_seconds,finish_time),"结算翻牌期间计时冻结")
		_expect(route.gold == previous_gold+route.clear_cards[card_index],"通关金币正确入账")
		var saved := ConfigFile.new()
		_expect(saved.load(route.records_path) == OK and saved.get_value("wallet","gold",-1) == route.gold,"拾取与翻牌金币均保存到钱包")
		if not _expect(await _scene(route.STREET),"结算返回街区"): quit(1); return
	if not await _walk(KEY_D,route.SELECT): quit(1); return
	_tap(KEY_P)
	if not _expect(await _scene(route.TRAINING),"修炼场保留入口"): quit(1); return
	_tap(KEY_ESCAPE)
	if not _expect(await _scene(route.STREET),"离开修炼场"): quit(1); return
	if not await _walk(KEY_D,route.SELECT): quit(1); return
	_tap(KEY_J)
	if not await _scene(route.DUNGEONS[route.dungeon].scene): quit(1); return
	for frame in range(9000):
		if current_scene and current_scene.scene_file_path == route.RESULT: break
		if paused and route.hp == 0:
			_tap(KEY_DOWN)
			_tap(KEY_ENTER)
		await physics_frame
	if not _expect(await _scene(route.RESULT) and not route.won and route.hp == 0 and route.clear_cards.is_empty(),"怪物追击后失败结算"): quit(1); return
	_expect(route.hits_taken > 0 and not route.new_time_record,"失败记录实受击且不颁发纪录")
	_tap(KEY_J)
	_expect(await _scene(route.DUNGEONS[route.dungeon].scene) and route.hp == route.MAX_HP and route.room == 0 and route.kills == 0,"重试重置副本")
	_expect(route.picked_gold == 0 and route.gold > 0,"重试清空本局拾取并保留钱包")
	_tap(KEY_ESCAPE)
	_expect(paused,"副本菜单暂停战斗")
	var paused_time: float = route.run_seconds
	for frame in range(20): await physics_frame
	_expect(is_equal_approx(route.run_seconds,paused_time) and route.best_combo == 0 and route.hits_taken == 0,"重试清空战绩且暂停不计时")
	_tap(KEY_BACKSPACE)
	_expect(await _scene(route.STREET) and not paused,"从副本菜单撤退回城")
	# The audio mixer runs in real time even when the test advances with --fixed-fps.
	root.get_node("Music").stop()
	DirAccess.remove_absolute(route.records_path)
	OS.delay_msec(250)
	await process_frame
	print("[ROUTE] failures=", failures)
	quit(1 if failures > 0 else 0)
