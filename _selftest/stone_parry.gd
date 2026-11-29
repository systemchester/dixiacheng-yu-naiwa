extends "res://_selftest/monster_tactics.gd"

func _sample(mode: String) -> void:
	await _encounter()
	hero.set_physics_process(true)
	var side := -1 if mode == "left" else 1
	hero.facing = -side if mode == "back" else side
	fighter.position = hero.position+Vector2(side*230,0)
	fighter.pace = 0
	fighter.tactic_rest = 0
	fighter.hp = 140
	fighter.max_hp = 140
	fighter.set_physics_process(true)
	var mark: Mark
	for i in 100:
		await physics_frame
		if is_instance_valid(fighter.marked_attack): mark = fighter.marked_attack
		if is_instance_valid(mark) and mark.launched: break
	if not _expect(is_instance_valid(mark) and mark.launched,"步兵主动抛石 "+mode): return
	var before: int = route.perfect_guards
	if mode == "early": _key(KEY_H,true)
	if mode == "miss": hero.position.y += 54
	if mode == "intercept": scout.position = mark.global_position+Vector2(side*77,0)
	if mode == "shield":
		ally.position = mark.global_position+Vector2(side*80,0)
		ally.face = -side
		ally.guard_left = ally.HOLD
	var shield_hp: int = ally.hp
	var scout_hp: int = scout.hp
	var cover = get_nodes_in_group("dungeon_cover")[0]
	if mode == "cover": cover.position = mark.global_position+Vector2(side*80,0)
	var cover_hp: int = cover.hp
	for i in 50:
		await physics_frame
		if mark.age >= Mark.DELAYS[Mark.Kind.STONE]-0.10: break
	if mode != "early": _key(KEY_H,true)
	var bolt: Node2D
	for i in 15:
		await physics_frame
		bolt = get_first_node_in_group("returned_spell_bolts")
		if bolt or not is_instance_valid(mark) or mark.resolved: break
	_key(KEY_H,false)
	if mode in ["early","miss","back"]:
		_expect(not bolt and route.perfect_guards==before and (route.hp==route.MAX_HP)==(mode!="back"),"提前格挡、离开落点与背向分别结算 "+mode)
		return
	if not _expect(bolt and bolt.direction.x*side>0.9 and route.perfect_guards==before+1 and route.hp==route.MAX_HP,"实按 H 在落点弹回一颗石头 "+mode): return
	if mode=="miss_return": fighter.position.y+=80
	for i in 120:
		await physics_frame
		if not is_instance_valid(bolt): break
	match mode:
		"left","right":
			_expect(fighter.hp==122 and not fighter.pincer_path.is_empty(),"沿原路命中投手一次，投手改为绕后 "+mode)
		"cover": _expect(cover.hp==cover_hp-14 and fighter.hp==140,"低飞的回石被木栅截住")
		"shield":
			_expect(ally.hp==shield_hp and ally.opening_left>0 and fighter.hp==140,"盾卫承接回石并露出破绽")
			_key(KEY_F,true)
			for i in 20:
				await physics_frame
				if hero.absorb_target==ally: break
			_expect(hero.absorb_target==ally and ally.pull_active,"近身 F 实际抓住回石震开盾面的盾卫")
			_key(KEY_F,false)
		"intercept": _expect(scout.hp==scout_hp-18 and fighter.hp==140,"先碰到的敌人承受回石伤害")
		"miss_return": _expect(fighter.hp==140 and fighter.pincer_path.is_empty(),"投手移出路径，回石不会跟踪")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("stone_parry_%d.cfg"%OS.get_process_id())
	for mode in ["right","left","cover","shield","intercept","miss_return","early","back","miss"]:
		await _sample(mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[STONE PARRY] failures=",failures)
	quit(1 if failures else 0)
