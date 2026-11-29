extends "res://_selftest/journey_route.gd"

# Sample the marked ground and resolve the actual contact frame in a loaded boss room.
const INSIDE := [Vector2.ZERO,Vector2(80,0),Vector2(101,0),Vector2(60,23)]
const OUTSIDE := [Vector2(38,14),Vector2(80,33),Vector2.ZERO,Vector2(60,0)]

func _bell_counterattack() -> void:
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	var field = current_scene
	var player = field.player
	var boss
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.boss: boss = mob
		else: mob.set_physics_process(false)
	var station: Vector2 = boss.bounds.position+Vector2(370,81)
	boss.position = station
	boss.pace = 0
	player.position = station+Vector2(87,0)
	for i in 4: await physics_frame
	_expect(boss.telegraph > 0 and boss.signature.contains_point(player.position),"沉钟蓄力时，玩家起步位置在伤害圈内")
	_key(KEY_A,true)
	var planted := true
	var first_pose: Texture2D = boss.art.texture
	var pose_changed := false
	for i in 12:
		await physics_frame
		planted = planted and is_zero_approx(boss.art.rotation) and is_zero_approx(boss.art.position.x)
		pose_changed = pose_changed or boss.art.texture != first_pose
	_expect(planted and pose_changed,"首领蓄力时身体锚点稳定，攻击动画继续播放")
	_key(KEY_A,false)
	for i in 26: await physics_frame
	_expect(boss.opening_left > 0 and route.hp == route.MAX_HP,"用 A 走进内圈避开沉钟后出现破绽")
	_tap(KEY_M)
	var frozen: float = boss.opening_left
	for i in 8: await physics_frame
	_expect(paused and boss.opening_left == frozen,"查看迷宫地图时反击倒计时暂停")
	_tap(KEY_ESCAPE)
	var hits: Array[int] = []
	boss.struck.connect(func(amount: int): hits.append(amount))
	_tap(KEY_J)
	for i in 35:
		await physics_frame
		if not hits.is_empty(): break
	_expect(hits == [roundi(player._damage(12)*1.35)] and boss.opening_left == 0,"J 命中破绽按当前武器的普攻伤害加成一次")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_patterns_%d.cfg" % OS.get_process_id())
	for index in route.DUNGEONS.size():
		var data: Dictionary = route.DUNGEONS[index]
		if data.signature == route.BossPattern.Kind.RELIC: continue # 独立机制由 relic_playthrough 覆盖。
		route.dungeon = index
		route.room = data.boss_room
		change_scene_to_file(data.scene)
		await scene_changed
		var field = current_scene
		var player = field.player
		field.set_physics_process(false)
		player.set_physics_process(false)
		var boss
		for mob in get_nodes_in_group("fighter_targets"):
			mob.set_physics_process(false)
			if mob.boss: boss = mob
		var station: Vector2 = boss.bounds.get_center()+Vector2(-35,0)
		boss.position = station
		var title: String = data.boss
		if boss.species == "niulai_boss": boss.call_wave = boss.CALL_THRESHOLDS.size() # Exercise the axe pattern in isolation.
		for enraged in [false,true]:
			boss.hp = boss.max_hp/2 if enraged else boss.max_hp
			for sample in ["hit","safe","jump","armored"]:
				boss.position = station
				player.position = station + Vector2(74,0)
				player.elevation = 0
				player.ha_enabled = sample != "jump"
				boss.signature.impact_sound.stop()
				player._start(&"idle")
				boss.face = 1
				boss.next_heavy = true
				boss.recovery_left = 0
				boss.hurt_left = 0
				boss.hit_grace = 0
				boss.shockwave = 0.0
				boss.pace = 0
				field.grace = 0
				route.hp = route.MAX_HP
				boss._physics_process(0.01)
				_expect(boss.signature.visible and boss.telegraph > 0 and boss.motion.state == &"heavy",title+" AI 起手预警")
				var center: Vector2 = boss.signature.global_position
				player.global_position = center + (OUTSIDE[data.signature] if sample == "safe" else INSIDE[data.signature])
				if sample == "jump": player.elevation = 74.0
				if sample == "armored":
					boss.receive_hit(1,-1,0,false)
					_expect(boss.signature.visible,title+" 霸体受击保留预警")
				for i in 29:
					boss._physics_process(1.0/60)
				_expect((route.hp < route.MAX_HP) == (sample in ["hit","armored"] or (sample=="jump" and data.signature in [boss.Pattern.Kind.FURNACE,boss.Pattern.Kind.STAR])),title+" "+sample+" 实际伤害")
				var audible: bool = boss.signature.impact_sound.playing and boss.signature.impact_sound.stream == boss.signature.IMPACTS[data.signature]
				_expect(audible == (sample in ["hit","safe","armored"]),title+" 落空发声、打断和关闭音效静音")
				_expect(boss.signature.global_position.is_equal_approx(center),title+" 预警与落点一致")
				boss._physics_process(0.32)
				_expect(not boss.signature.visible,title+" 招式结束后清除印记")
				_expect((boss.opening_left > 0.0) == (sample=="safe" or (sample=="jump" and data.signature in [boss.Pattern.Kind.ROOTS,boss.Pattern.Kind.BELL])),title+" 命中、躲避、跳跃与打断分别判定破绽")
				if sample == "safe":
					var held: float = boss.opening_left
					var old_hp: int = boss.hp
					boss.receive_vent_hit(2)
					boss._bleed_hit()
					_expect(boss.opening_left == held and boss.hp == old_hp-2-boss.BLEED_DAMAGE,title+" 环境与出血不消耗破绽")
					boss.counter()
					_expect(boss.telegraph == 0.0 and field.hud.boss_actor == boss,title+" 破绽期间停手并显示在血条上")
					var before: int = boss.hp
					boss.receive_hit(20,1,0,false)
					boss.receive_hit(20,1,0,false)
					_expect(boss.opening_left == 0.0 and boss.hp == before-27-20,title+" 首击增伤 35%，后续恢复原伤害")
				elif sample == "jump" and boss.opening_left > 0:
					player.position = station + Vector2(320,0)
					boss._physics_process(boss.OPENING_DURATION)
					_expect(boss.opening_left == 0.0,title+" 未反击时破绽自动结束")
		if index == 2:
			await _bell_counterattack()
	route.room = 0
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	# The audio mixer releases its final playback on a real-time buffer callback.
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path):
		DirAccess.remove_absolute(route.records_path)
	print("[BOSS] failures=",failures)
	quit(1 if failures else 0)
