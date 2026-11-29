extends "res://_selftest/journey_route.gd"

var field
var hero
var foe
var barrel
var bystander
var fence
var pillar

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _setup(side := 1) -> void:
	for key in held.keys(): _key(key,false)
	route.room=1
	route.hp=route.MAX_HP
	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	field=current_scene
	hero=field.player
	var party:=get_nodes_in_group("fighter_targets")
	foe=party[0]
	bystander=party[3]
	for mob in party:
		mob.set_physics_process(false)
		mob.position=mob.bounds.end-Vector2(20,65)
	for prop in get_nodes_in_group("dungeon_cover"):
		if prop.get_script()==field.Keg: barrel=prop
		elif prop.get_script()==field.Cover:
			if prop.barricade: fence=prop
			else: pillar=prop
	hero.position=barrel.position-Vector2(side*45,0)
	hero.facing=-side
	foe.position=barrel.position-Vector2(side*88,0)
	foe.pace=0
	bystander.position=barrel.position+Vector2(27,23)
	await _frames(2)

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_melee_cover_%d.cfg"%OS.get_process_id())
	for mode in ["bait","west","stay","parry","interrupt","pin","pillar","layers","reverse_layers"]:
		var side := -1 if mode in ["west","reverse_layers"] else 1
		await _setup(side)
		if mode in ["pillar","layers","reverse_layers"]:
			var screen = pillar if mode=="pillar" else fence
			hero.position=barrel.position-Vector2(side*121,0)
			hero.facing=side
			screen.position=hero.position+Vector2(side*58,0)
			screen.hp=1 if screen.barricade else 30
			# Reinsert the front obstacle so the rear barrel is tested first in group order.
			screen.remove_from_group("dungeon_cover")
			screen.add_to_group("dungeon_cover")
			_tap(KEY_J)
			await _frames(26)
			_expect(not barrel.burning and (screen==pillar or not is_instance_valid(screen) or screen.hp<=0),"首刀只接触最前面的障碍 "+mode)
			_tap(KEY_J)
			await _frames(24)
			_expect(barrel.burning==(mode!="pillar"),"下一刀能穿过破口，实体石柱仍阻挡 "+mode)
			continue
		foe.set_physics_process(true)
		await _frames(2)
		_expect(foe.telegraph>0.4 and foe.tell_text()=="挥击 · 可诱爆","预警刀线通向真实火药桶 "+mode)
		if mode in ["bait","west","pin"]:
			if mode=="west": _key(KEY_SHIFT,true)
			_key(KEY_S,true)
		elif mode=="parry":
			while foe.telegraph>0.13: await physics_frame
			_key(KEY_H,true)
		elif mode=="interrupt":
			_tap(KEY_J)
		for i in 37:
			await physics_frame
			if foe.telegraph<=0: break
		if mode in ["stay","interrupt","parry"]:
			_expect(not barrel.burning and (route.hp<route.MAX_HP if mode=="stay" else route.hp==route.MAX_HP),"正面挨刀、抢攻或招架都不点燃身后火药桶 "+mode)
			continue
		_expect(barrel.burning and route.hp==route.MAX_HP,"实按 S 让敌刀点燃引信 "+mode)
		var caught_in_blast: Array[int] = []
		if mode=="pin":
			barrel.broken.connect(func(): caught_in_blast.append(foe.hp if is_instance_valid(foe) else 0))
			for blast in get_nodes_in_group("monster_hazard_warnings"):
				if blast.get_script()==field.Blast and not blast.thrown:
					blast.detonated.connect(func(): caught_in_blast.append(foe.hp))
		if mode=="pin":
			_key(KEY_S,false)
			_key(KEY_W,true)
			for i in 34:
				await physics_frame
				if hero.position.y-foe.position.y<21: break
			_key(KEY_W,false)
			_tap(KEY_J)
			_key(KEY_SHIFT,true)
			_key(KEY_S,true)
		var escaped:=false
		for i in 75:
			await physics_frame
			if is_instance_valid(foe) and foe.tell_text()=="避开引信": escaped=true
		_key(KEY_S,false)
		_key(KEY_SHIFT,false)
		_expect(bystander.hp<bystander.max_hp and not is_instance_valid(barrel),"真实爆炸击中留在桶边的怪物 "+mode)
		if mode=="pin":
			_expect(caught_in_blast.size()==2 and caught_in_blast[0]>caught_in_blast[1] and route.hp==route.MAX_HP,"J 截住准备退开的巡者后撤出爆区")
		else:
			_expect(escaped and foe.hp==foe.max_hp and route.hp==route.MAX_HP,"巡者察觉引信后脱离爆区，换线玩家无伤 "+mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[MELEE COVER] failures=",failures)
	quit(1 if failures else 0)
