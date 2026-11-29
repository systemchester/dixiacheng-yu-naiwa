extends "res://_selftest/journey_route.gd"

var field
var hero
var runner
var pile

func frames(n: int) -> void:
	for i in n: await physics_frame

func setup() -> void:
	for key in held.keys(): _key(key,false)
	route.room=1
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	field=current_scene
	hero=field.player
	var origin := Vector2(field.ROOM_SPAN,0)
	var party := get_nodes_in_group("fighter_targets")
	runner=party[6]
	for mob in party:
		mob.set_physics_process(false)
		mob.position=origin+Vector2(809,332)
	hero.position=origin+Vector2(170,414)
	var victim=party[2]
	victim.position=origin+Vector2(455,405)
	victim.receive_vent_hit(victim.hp)
	pile=field.drops[0]
	runner.position=pile.position+Vector2(17,0)
	runner.pace=6

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_loot_runner_%d.cfg"%OS.get_process_id())
	for mode in ["sword","stash","race","high","pause","fatal","cart"]:
		await setup()
		var original: int=pile.amount
		var before: int=route.gold
		var releases: Array[int]=[]
		runner.purse_dropped.connect(func(_at:Vector2,bonus:int): releases.append(bonus))
		await frames(8)
		_expect(pile.visible and runner.purse==null and runner.title=="背囊地精","掉落金币先落地 "+mode)
		await frames(22)
		if mode=="race":
			hero.position=pile.position
		if mode=="high":
			hero.position=pile.position
			_tap(KEY_SPACE)
			# Start the jump before entering pickup range.
			hero.position.x+=80
			await frames(6)
			hero.position=pile.position
		runner.set_physics_process(true)
		await frames(3)
		if mode=="race":
			_expect(route.gold==before+original and not runner.spent and field.drops.is_empty(),"玩家先到只入账一次")
			continue
		if not _expect(runner.purse==pile and runner.tell_text()=="携金逃跑" and not pile.visible and not pile.can_pick_up(hero.position),"抢到的是同一堆金币 "+mode): continue
		_expect(route.gold==before and runner.refuge.distance_to(runner.position)>15,"携带期间不入账")
		if mode=="high":
			_expect(hero.elevation>12,"跳过金币时地精可以抢先")
			continue
		if mode=="pause":
			_tap(KEY_M)
			await frames(2)
			var at: Vector2=runner.position
			await frames(20)
			_expect(paused and runner.position==at and runner.purse==pile,"暂停冻结携金撤退")
			_tap(KEY_ESCAPE)
		match mode:
			"sword","pause":
				hero.position=runner.position-Vector2(62,0)
				hero.facing=1
				_tap(KEY_J)
			"fatal": runner.receive_vent_hit(runner.hp)
			"cart": runner.receive_cart_hit(10,1)
		for n in 220:
			if not releases.is_empty(): break
			await physics_frame
		var bonus := 5 if mode in ["sword","pause","cart"] else 0
		_expect(releases==[bonus] and pile.visible and not pile.carried and pile.amount==original+bonus,"拦截、死亡或藏妥后准确归还 "+mode)
		if mode=="stash": _expect(runner.position.distance_to(runner.refuge)<8,"成功撤到掩体后放下原款")
		if mode=="fatal":
			_expect(field.drops.size()==2 and field.living==5,"携金死亡正常掉落自身金币")
			continue
		runner.receive_vent_hit(1)
		hero.position=pile.position
		await frames(46)
		_expect(route.gold==before+original+bonus and field.drops.is_empty() and releases.size()==1,"拾回后仅入账一次 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[LOOT RUNNER] failures=",failures)
	quit(1 if failures else 0)
