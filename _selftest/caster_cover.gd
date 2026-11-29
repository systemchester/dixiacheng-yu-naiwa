extends "res://_selftest/journey_route.gd"

var mage
var cover
var hero

func _encounter(fence := false) -> void:
	route.room = 0
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.caster: mage = mob
		else:
			mob.set_physics_process(false)
			mob.position = Vector2(840,320)
	cover = get_nodes_in_group("dungeon_cover")[0 if fence else 1]
	hero.position = cover.position-Vector2(65,0)
	hero.facing = 1
	mage.position = cover.position+Vector2(-22,31 if fence else -31)
	mage.pace = 0.9
	var from: Vector2 = mage.position
	var last := from
	var passed_through := false
	for i in 115:
		await physics_frame
		passed_through = passed_through or cover.blocks_segment(last,mage.position)
		last = mage.position
		if mage.step == mage.Step.SHELTER: break
	_expect(mage.step == mage.Step.SHELTER and not passed_through and mage.position.distance_to(from)>45 and cover.blocks_segment(hero.position,mage.position),"咒师从玩家身前绕到实体掩体后，全程没有穿墙")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_mage_%d.cfg" % OS.get_process_id())
	for mode in ["bolt","interrupt","fence"]:
		await _encounter(mode == "fence")
		if mode == "fence": cover.hp = 8
		var hp: int = mage.hp
		_tap(KEY_J)
		for i in 15: await physics_frame
		_expect(mage.hp == hp,"平砍被掩体挡下")
		if mode == "fence":
			_expect(current_scene.broken_cover.has(Vector2i(0,0)) and mage.step == mage.Step.FREE,"J 拆掉残血木栅后咒师立即失去掩护")
			for i in 16: await physics_frame
			_tap(KEY_J)
			for i in 19: await physics_frame
			_expect(mage.hp < hp,"拆栅后从原方向能直接砍中咒师")
			continue
		var peeked := false
		for i in 125:
			await physics_frame
			if mage.step == mage.Step.PEEK: peeked = true
			if mage.telegraph > 0: break
		_expect(peeked and mage.telegraph > 0.40 and mage.chime.playing and not cover.blocks_segment(hero.position,mage.position),"咒师探出柱边取得射线后起手施法并发出预警音")
		if mode == "interrupt":
			var flank: Key = KEY_W if mage.position.y < hero.position.y else KEY_S
			_key(flank,true)
			for i in 8: await physics_frame
			_key(flank,false)
			_tap(KEY_J)
			for i in 18: await physics_frame
			_expect(mage.telegraph <= 0 and not mage.chime.playing,"打断施法会立即停止预警音")
			for i in 54: await physics_frame
			_expect(mage.hp < hp and route.hp == route.MAX_HP and route.counter_hits > 0,"沿柱侧换线按 J 抢招，飞弹未能击中玩家")
		else:
			for i in 105: await physics_frame
			_expect(route.hp < route.MAX_HP,"留在原地会被绕柱发出的飞弹实际命中")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CASTER COVER] failures=",failures)
	quit(1 if failures else 0)
