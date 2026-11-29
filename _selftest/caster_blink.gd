extends "res://_selftest/journey_route.gd"

var mage
var hero
var bolts := 0

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _encounter() -> void:
	route.room = 0
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	hero.position = hero.floor_bounds.position + Vector2(85,67)
	hero.facing = 1
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.caster:
			mage = mob
			mage.position = hero.position+Vector2(70,0)
			mage.hp = 500
			mage.max_hp = 500
			mage.cover_rest = 9
			mage.tactic_rest = 9
			mage.pace = 0
		else:
			mob.position = mob.bounds.end-Vector2(15,8)
			mob.set_physics_process(false)
	bolts = 0

func _draw_out_blink(close_first_site := false) -> bool:
	for i in 85:
		await physics_frame
		if mage.telegraph > 0: break
	if not _expect(mage.telegraph>0 and not mage.blink_destination.is_finite(),"近身前首次起手仍为进攻法术"): return false
	_tap(KEY_J)
	for i in 30:
		await physics_frame
		if mage.escape_memory>0: break
	if not _expect(mage.escape_memory>0 and mage.telegraph<=0,"J 命中打断读条，咒师记住近身压力"): return false
	var closed_site := Vector2.INF
	if close_first_site:
		var depth := 1 if mage.position.y < mage.bounds.get_center().y else -1
		closed_site = mage.global_position+Vector2(78,depth*44)
		var briars := preload("res://world/brambles.gd").new()
		current_scene.add_child(briars)
		briars.global_position = closed_site
		briars.ignite()
	_key(KEY_D,true)
	for i in 38:
		await physics_frame
		if mage.position.x-hero.position.x<23: break
	_key(KEY_D,false)
	for i in 110:
		await physics_frame
		if mage.blink_destination.is_finite(): break
	if close_first_site:
		_expect(mage.blink_destination.is_finite() and mage.blink_destination.distance_to(closed_site)>75,"首选落点着火时，读条前选另一条退路")
	return _expect(mage.telegraph>0 and mage.blink_destination.is_finite() and mage.echo.visible,"脱离硬直后才起手移形，提前展示落点虚影")

func _corner(mode: String, side: int) -> void:
	await _encounter()
	mage.position.x = mage.bounds.end.x-27 if side==1 else mage.bounds.position.x+27
	hero.position = mage.position-Vector2(side*51,0)
	hero.facing = side
	for i in 25:
		await physics_frame
		if mage.telegraph>0: break
	_tap(KEY_J)
	for i in 140:
		await physics_frame
		if mage.tell_text()=="逼退挥击": break
	if not _expect(mage.ordinary_swing() and mage.telegraph>0.4 and mage.face==-side and not mage.chime.playing,"打断后封住退路，法师朝当前位置起手近战 "+mode): return
	if mode=="parry":
		while mage.telegraph>0.12: await physics_frame
		_key(KEY_H,true)
	elif mode=="step":
		_key(KEY_W,true)
	elif mode=="grab":
		_key(KEY_F,true)
	elif mode=="cover":
		get_nodes_in_group("dungeon_cover")[0].position = (hero.position+mage.position)*0.5
	for i in 48:
		await physics_frame
		if mage.telegraph<=0: break
	_expect(bolts==0 and not mage.blink_destination.is_finite(),"近战结算不发飞弹或移形 "+mode)
	match mode:
		"stand":
			_expect(route.hp < route.MAX_HP,"留在挥击范围内实际受伤")
		"parry":
			_expect(hero.can_riposte() and mage.opening_left>0 and route.hp==route.MAX_HP,"精准格挡后可反刺")
		"step":
			_expect(mage.recovery_left>0 and mage.opening_left<=0 and route.hp==route.MAX_HP,"走出原攻击线后挥空并正常收势")
			_key(KEY_W,false)
			_key(KEY_S,true)
			for i in 32:
				await physics_frame
				if hero.position.y >= mage.position.y-10: break
			_key(KEY_S,false)
			_key(KEY_F,true)
			await _frames(16)
			_expect(hero.absorb_target==mage and mage.pull_active,"回到同线可抓到挥空的法师")
		"grab":
			_expect(hero.absorb_target==mage and mage.pull_active and route.hp==route.MAX_HP,"挥击前摇可以直接抓断")
		"cover":
			_expect(mage.recovery_left>0 and mage.opening_left<=0 and route.hp==route.MAX_HP,"起手后插入的掩体挡住挥击并正常收势")
	for key in held.keys(): _key(key,false)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.difficulty = 3
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("caster_blink_%d.cfg"%OS.get_process_id())
	node_added.connect(func(n: Node):
		if n.get_script() == preload("res://world/spell_bolt.gd"): bolts += 1)
	for mode in ["catch","miss","cooldown"]:
		await _encounter()
		mage.pace = 9
		if mode=="miss": mage.position.y += 52
		if mode=="cooldown": hero.cooldowns[&"soul_hand"] = 2
		_tap(KEY_Z)
		for i in 21:
			await physics_frame
			if hero.air_contact or hero.last_frame>=3: break
		_key(KEY_F,true)
		await _frames(3)
		if mode=="catch":
			_expect(hero.action==&"soul_hand","Z 挑空后按 F 直接取消上挑收势")
			await _frames(15)
			_expect(hero.absorb_target==mage and mage.pull_active,"噬魂之手实际抓住被上挑的咒师")
		else:
			_expect(hero.action==&"rise" and not mage.pull_active,"上挑挥空或 F 冷却时保持原收势")
		_key(KEY_F,false)
	for mode in ["allow","occupy","grab","cover","fire","late_fire","other_site"]:
		await _encounter()
		if not await _draw_out_blink(mode=="other_site"): continue
		var origin: Vector2 = mage.global_position
		var site: Vector2 = mage.blink_destination
		if mode == "grab":
			_key(KEY_F,true)
			await _frames(22)
			_expect(hero.absorb_target==mage and mage.pull_active and not mage.echo.visible and not mage.blink_destination.is_finite(),"F 在原位抓住施法者，落点与读条立即消失")
			_key(KEY_F,false)
			await _frames(35)
			_expect(mage.blink_rest>0 and bolts==0,"放开抓取后不会补发传送或飞弹")
			continue
		if mode == "cover":
			get_nodes_in_group("dungeon_cover")[0].global_position = origin.lerp(site,0.55)
		if mode in ["fire","late_fire"]:
			if mode=="late_fire":
				while mage.telegraph>0.09: await physics_frame
			var patch := preload("res://world/brambles.gd").new()
			current_scene.add_child(patch)
			patch.global_position = site
			patch.ignite()
		for i in 40:
			if not mage.blink_destination.is_finite(): break
			if mode == "occupy":
				_key(KEY_SHIFT,true)
				var offset: Vector2 = site-hero.global_position
				_key(KEY_D,offset.x>5)
				_key(KEY_S,offset.y>5)
				_key(KEY_W,offset.y< -5)
			await physics_frame
		for key in held.keys(): _key(key,false)
		_expect(bolts==0 and not mage.blink_destination.is_finite() and route.hp==route.MAX_HP,"移形结算一次，不发飞弹或造成接触伤害")
		if mode in ["allow","late_fire","other_site"]:
			_expect(mage.global_position.distance_to(site)<1 and mage.echo.visible and mage.echo_left>0,"放任读条会移到预告点，残影留在原位")
			if mode=="late_fire": _expect(mage.global_position.distance_to(site)<1,"最后一刻点火来不及改招，法师仍落入预警圈")
			await _frames(21)
			_expect(not mage.echo.visible and mage.blink_rest>6,"残影淡出，移形进入冷却")
		else:
			_expect(mage.global_position.distance_to(origin)<1 and mage.opening_left>0.7,"已预告的落点被封后，法师留在原位露出破绽 "+mode)
	for mode in ["stand","parry","step","grab","cover"]:
		await _corner(mode,-1 if mode in ["grab","step"] else 1)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CASTER BLINK] failures=",failures)
	quit(1 if failures else 0)
