extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_cooldowns_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	route.start(0)
	if not _expect(await _scene(route.DUNGEONS[0].scene),"进入林地测试冷却"):
		quit(1)
		return
	var field = current_scene
	var player = field.player
	# Keep time advancing normally without enemy attacks interrupting the input cases.
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.receive_hit(9999,1,0,false)
	_tap(KEY_SPACE)
	await _frames(3)
	_tap(KEY_U)
	await _frames(50)
	_expect(player.cooldown_left(&"eruption") == 0.0,"空中输入过期不消耗冷却")
	_tap(KEY_U)
	await _frames(4)
	_expect(player.action == &"eruption" and player.cooldown_left(&"eruption") > 5.0,"怒气爆发成功起手后计时")
	await _frames(74)
	_tap(KEY_U)
	await _frames(2)
	_expect(player.action == &"idle" and player.cooldown_left(&"eruption") < 5.0,"冷却中重复按键不重放或重置技能")
	_tap(KEY_M)
	var held_cd: float = player.cooldown_left(&"eruption")
	await _frames(32)
	_expect(paused and is_equal_approx(player.cooldown_left(&"eruption"),held_cd),"暂停冻结冷却")
	_tap(KEY_M)
	_tap(KEY_J)
	await _frames(3)
	_expect(player.action in player.X_CUTS,"冷却独立于普攻")
	await _frames(60)
	_tap(KEY_T)
	await _frames(50)
	_expect(player.awaken_ready_left > 0 and player.cooldown_left(&"awaken") == 0.0,"挂刀后允许二段拔刀")
	_tap(KEY_T)
	await _frames(3)
	_expect(player.action == &"awaken_slash" and player.cooldown_left(&"awaken") > 40,"拔刀后显示原有觉醒冷却")
	_tap(KEY_T)
	await _frames(60)
	_expect(player.awaken_ready_left == 0 and player.action == &"idle","连按不会重复拔刀")
	if not await _cross_room(field,Vector2i.RIGHT,1):
		quit(1)
		return
	_expect(player.cooldown_left(&"awaken") > 0,"切换房间保持冷却")
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.receive_hit(9999,1,0,false)
	await _frames(380)
	_tap(KEY_U)
	await _frames(3)
	_expect(player.action == &"eruption","冷却结束可重新出招")
	route.go(route.TRAINING)
	await _scene(route.TRAINING)
	_tap(KEY_U)
	await _frames(3)
	_expect(current_scene.player.action == &"eruption" and current_scene.player.cooldown_left(&"eruption") == 0,"修炼场可自由练习")
	unload_current_scene()
	if FileAccess.file_exists(route.records_path):
		DirAccess.remove_absolute(route.records_path)
	root.get_node("Music").stop()
	OS.delay_msec(250)
	await process_frame
	print("[COOLDOWNS] failures=",failures)
	quit(1 if failures else 0)
