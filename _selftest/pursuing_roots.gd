extends "res://_selftest/journey_route.gd"

var boss
var hero

func frames(count: int) -> void:
	for i in count: await physics_frame

func arena() -> void:
	route.room = route.DUNGEONS[0].boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.boss: boss = mob
		else:
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(12,12)
	boss.position = boss.bounds.position+Vector2(297,76)
	hero.position = boss.position+Vector2(282,0)
	hero.facing = -1
	boss.pace = 0

func wait_step(step: int) -> bool:
	for i in 85:
		await physics_frame
		if boss.root_step == step and boss.telegraph > 0: return true
	return false

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_roots_%d.cfg" % OS.get_process_id())
	await arena()
	# Use the upper lane so the central barricade does not stop the three dodges.
	boss.position.y = boss.bounds.position.y + 12
	hero.position.y = boss.position.y
	await frames(6)
	_expect(boss.root_step == 0 and boss.position.distance_to(hero.position) < 282,"满血时古木之王继续追近玩家")
	boss.receive_vent_hit(boss.max_hp/2)
	var last_center := Vector2.INF
	for step in [1,2,3]:
		_expect(await wait_step(step),"半血远距发动追根第 %d 刺" % step)
		_expect(boss.signature.root_creak.playing,"锁定新落点时发出木根绷紧声")
		var mark: Vector2 = boss.signature.global_position
		_expect(mark.distance_to(hero.position)<5 and mark != last_center and boss.signature.zones.size()==1 and boss.signature.pursuit_step == step,"本刺只有一个新落点并锁在脚下")
		_expect(boss.signature.contains_point(mark+Vector2(42,0)) == (step == 3),"末刺的实际范围与扩大的预警一致")
		last_center = mark
		if step == 2:
			_tap(KEY_M)
			var time: float = boss.telegraph
			await frames(15)
			_expect(paused and time == boss.telegraph,"打开地图冻结追根预警")
			_tap(KEY_ESCAPE)
		_key(KEY_A,true)
		await frames(20)
		_key(KEY_A,false)
		_expect(boss.signature.global_position == mark and not boss.signature.contains_point(hero.position),"离开后本刺不会改追新位置")
		await frames(12)
		_expect(route.hp == route.MAX_HP and (boss.opening_left > 0) == (step == 3),"躲过末刺才进入破绽")
	var hits: Array[int] = []
	boss.struck.connect(func(amount: int): hits.append(amount))
	_tap(KEY_J)
	await frames(32)
	_expect(hits == [roundi(hero._damage(12)*1.35)] and boss.opening_left == 0,"三次侧移接近后可实按 J 打出一次破绽加伤")
	await arena()
	boss.receive_vent_hit(boss.max_hp/2)
	_expect(await wait_step(1),"第二场开始追根")
	await frames(31)
	_expect(route.hp == route.MAX_HP-route.DUNGEONS[0].damage and hero.action == &"hurt","首刺命中造成轻伤")
	_expect(await wait_step(3),"前两刺命中或落空都继续发动末刺")
	await frames(37)
	_expect(route.hp == route.MAX_HP-route.DUNGEONS[0].damage*3 and hero.action == &"down" and boss.opening_left == 0,"站在末刺范围受到重击倒地")
	await arena()
	boss.receive_vent_hit(boss.max_hp/2)
	_expect(await wait_step(1),"第三场开始追根")
	_key(KEY_SHIFT,true)
	_key(KEY_A,true)
	_expect(await wait_step(2),"疾跑躲过首刺并接近首领")
	_key(KEY_A,false)
	_key(KEY_SHIFT,false)
	_tap(KEY_J)
	await frames(23)
	_expect(boss.root_step >= 2 and boss.opening_left == 0,"霸体保住第二刺的后续施法")
	_expect(await wait_step(3),"抢攻后末刺仍有完整预警")
	await frames(55)
	_expect(boss.root_step == 0 and boss.root_rest > 0,"末刺结算后进入冷却")
	await arena()
	_tap(KEY_F5)
	boss.receive_vent_hit(boss.max_hp/2)
	_expect(await wait_step(1) and not boss.signature.root_creak.playing,"关闭音效后仍显示预警并静音")
	boss.receive_vent_hit(boss.hp)
	await frames(44)
	_expect(route.hp == route.MAX_HP and (not is_instance_valid(boss) or not boss.signature.visible),"预警中首领死亡立即撤掉地刺，不会延迟伤害")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ROOT HUNT] failures=",failures)
	quit(1 if failures else 0)
