extends "res://_selftest/journey_route.gd"

var hero
var keeper
var patch
var ally

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup() -> void:
	for code in held.keys(): _key(code,false)
	route.room = 4
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	patch = current_scene.briars
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(14,14)
	keeper = party[3]
	ally = party[0]
	keeper.position = patch.position+Vector2(36,65)
	keeper.pace = 0
	hero.position = patch.position+Vector2(96,0)
	hero.facing = -1

func _begin() -> void:
	keeper.set_physics_process(true)
	await _frames(2)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_keeper_%d.cfg"%OS.get_process_id())
	for mode in ["stay","jump","lane","cut","fire","ally","cover","interrupt"]:
		await _setup()
		if mode=="cover":
			var stone=get_nodes_in_group("dungeon_cover")[0]
			hero.position=stone.position+Vector2(-28,0)
		if mode=="ally": ally.position = patch.position+Vector2(58,0)
		await _begin()
		if mode in ["ally","cover"]:
			_expect(not keeper.channel,"有友军或实体掩体阻挡时不催棘 "+mode)
			if mode=="cover": continue
			ally.position=keeper.bounds.end-Vector2(18,18)
			await _frames(2)
		if not _expect(keeper.channel and keeper.tell_text()=="催棘 · J 斩芽" and keeper.is_in_group("active_briar_buds"),"正常出招并显示芽眼 "+mode): continue
		var hp_before: int=ally.hp
		var old_tip: Vector2=keeper.tip
		match mode:
			"jump": _tap(KEY_SPACE)
			"lane": _key(KEY_S,true)
			"cut": _tap(KEY_J)
			"fire": current_scene._ignite_briars(patch.position,Vector2(25,10))
			"ally": ally.position=patch.position+Vector2(54,0); _key(KEY_S,true)
			"interrupt":
				hero.position=keeper.position+Vector2(64,0)
				_tap(KEY_J)
		await _frames(40)
		_key(KEY_S,false)
		_expect(not keeper.channel and not keeper.is_in_group("active_briar_buds"),"预警与判定及时结束 "+mode)
		if mode=="stay":
			_expect(route.hp==route.MAX_HP-route.DUNGEONS[0].damage,"留在根线上只受到一次副本伤害")
		else:
			_expect(route.hp==route.MAX_HP,"反制成功 "+mode)
		if mode=="lane": _expect(old_tip==keeper.tip,"玩家换线不改变已预告根线")
		if mode=="cut":
			_expect(keeper.opening_left>0 and keeper.hp==keeper.max_hp,"实按 J 切中芽眼，施法者远处露出破绽")
		if mode=="ally": _expect(ally.hp==hp_before-12,"预警后进入根线的同伴受到一次误伤")
		if mode=="fire":
			keeper.rest=0
			keeper.pace=0
			await _frames(4)
			_expect(patch.state!=patch.State.GREEN and not keeper.channel,"引燃后无法再次以该荆棘施法")
		if mode=="interrupt": _expect(keeper.hp<keeper.max_hp,"命中施法者本体也能打断")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BRIAR KEEPER] failures=",failures)
	quit(1 if failures else 0)
