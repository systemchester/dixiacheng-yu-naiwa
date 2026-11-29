extends "res://_selftest/journey_route.gd"

var field
var hero
var mage
var mushroom

func frames(n: int) -> void:
	for i in n: await physics_frame

func setup() -> void:
	for key in held.keys(): _key(key,false)
	route.room=5
	route.hp=route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	field=current_scene
	hero=field.player
	mushroom=field.spore
	for mob in get_nodes_in_group("fighter_targets"):
		if mob.caster:
			mage=mob
		else:
			mob.set_physics_process(false)
			mob.position=hero.floor_bounds.end-Vector2(16,10)
	hero.position=mushroom.position+Vector2(-54,-8)
	hero.facing=1
	mage.position=mushroom.position+Vector2(140,-39)
	mage.pace=0
	await frames(2)
	_expect(mage.telegraph>0.4,"菌盖上方有清晰斜射角")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_spore_%d.cfg"%OS.get_process_id())
	for mode in ["inside","move","flank","flight","pause","revisit"]:
		await setup()
		var start: Vector2=mage.position
		var bolts: Array=[]
		field.get_node("Actors").child_entered_tree.connect(func(node):
			if node.has_signal("returned_hit"): bolts.append(true))
		if mode=="flight":
			for n in 40:
				if bolts.size(): break
				await physics_frame
		_tap(KEY_J)
		for n in 28:
			await physics_frame
			if mushroom.mist_left>0: break
		await frames(2)
		_expect(mushroom.mist_left>0 and field.broken_cover.has(Vector2i(5,6)) and not mushroom.is_in_group("dungeon_cover"),"实际普通攻击放出孢雾 "+mode)
		if mode=="revisit":
			route.room=0
			field._room()
			route.room=5
			field._room()
			await frames(2)
			_expect(not is_instance_valid(field.spore),"折返不再生成已破菌盖")
			continue
		if mode!="flight": _expect(mage.telegraph<=0 and mage.tell_text()=="绕开孢雾","咒师离开原有射角 "+mode)
		if mode=="pause":
			_tap(KEY_M)
			await frames(2)
			var left: float=mushroom.mist_left
			await frames(14)
			_expect(paused and mushroom.mist_left==left,"地图暂停冻结雾时长")
			_tap(KEY_ESCAPE)
		if mode in ["move","flank"]:
			var key := KEY_W if mode=="move" else KEY_A
			_key(key,true)
			await frames(23)
			_key(key,false)
			for n in 115:
				if mage.telegraph>0: break
				await physics_frame
			_expect(is_instance_valid(mushroom) and mage.telegraph>0 and not mushroom.obscures(mage.position,hero.position),"离雾后可在雾散前重新锁定")
			if mode=="flank": _expect(absf(mage.position.y-start.y)>5,"对面仍有雾，咒师横移找回射线")
		else:
			await frames(88)
			if mode=="flight":
				_expect(bolts.size()==1 and route.hp==route.MAX_HP-route.DUNGEONS[0].damage,"已发出的弹穿过雾命中一次")
			else:
				_expect(bolts.is_empty() and route.hp==route.MAX_HP and mage.position.distance_to(start)>10,"待在雾中安全，咒师换位")
			for n in 200:
				if not is_instance_valid(mushroom) and mage.telegraph>0: break
				await physics_frame
			_expect(not is_instance_valid(mushroom) and mage.telegraph>0,"雾散后恢复施法")
	await setup()
	mage.set_physics_process(false)
	var guard = get_nodes_in_group("fighter_targets")[0]
	hero.position=mushroom.position-Vector2(45,0)
	guard.position=mushroom.position-Vector2(88,0)
	guard.guard_rest=4
	guard.pace=0
	guard.set_physics_process(true)
	await frames(2)
	_expect(guard.tell_text()=="挥击 · 可诱出孢雾","预警刀线对准菌盖")
	_key(KEY_S,true)
	await frames(35)
	_key(KEY_S,false)
	_expect(mushroom.mist_left>0 and route.hp==route.MAX_HP,"侧步引敌刀破菇")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SPORE CAP] failures=",failures)
	quit(1 if failures else 0)
