extends "res://_selftest/mirror_adept.gd"

var crystal
var ally

func _setup() -> void:
	for key in held.keys(): _key(key,false)
	await _room(7)
	crystal=field.moon_screen
	ally=get_nodes_in_group("fighter_targets")[3]
	hero.position=crystal.position-Vector2(59,0)
	hero.facing=1
	mage.position=crystal.position+Vector2(155,-22)

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_shard_%d.cfg"%OS.get_process_id())
	for mode in ["hit","cut","step","jump","friend","ally_late","wall","late_wall","interrupt","death","pause"]:
		await _setup()
		var pillar = get_nodes_in_group("dungeon_cover")[1]
		var intercept: Vector2 = mage.position.lerp(crystal.position,0.5)
		if mode=="wall": pillar.position=intercept
		if mode=="friend": ally.position=crystal.position+Vector2(34,7)
		await _frames(2)
		_expect(mage.title=="碎镜术士" and field.hud.stage_name=="碎镜前庭" and field.living==4,"新房间编队 "+mode)
		if mode in ["wall","friend"]:
			_expect(not mage.focusing and not crystal.is_in_group("monster_hazard_warnings"),"同伴或石柱在场时放弃引爆 "+mode)
			continue
		_expect(mage.focusing and crystal.is_in_group("monster_hazard_warnings") and mage.tell_text()=="碎镜 · J 破晶","锁定月晶后预告范围 "+mode)
		match mode:
			"cut": _tap(KEY_J)
			"jump": _tap(KEY_SPACE)
			"step","ally_late":
				_key(KEY_W,true)
				if mode=="ally_late": ally.position=crystal.position+Vector2(37,0)
			"late_wall": pillar.position=intercept
			"interrupt":
				hero.position=mage.position-Vector2(62,0)
				_tap(KEY_J)
			"death": mage.receive_vent_hit(mage.hp)
			"pause":
				_tap(KEY_M)
				await _frames(2)
				var left: float=mage.telegraph
				await _frames(20)
				_expect(paused and left>0 and is_equal_approx(mage.telegraph,left),"地图暂停时预警冻结")
				_tap(KEY_ESCAPE)
		await _frames(44)
		if mode in ["interrupt","death","late_wall"]:
			_expect(is_instance_valid(crystal) and crystal.hp==crystal.STRENGTH and not crystal.is_in_group("monster_hazard_warnings") and route.hp==route.MAX_HP,"失去施法或射线后保留月晶 "+mode)
		else:
			_expect(field.broken_cover.has(Vector2i(7,0)),"月晶消耗一次 "+mode)
			if mode in ["hit","pause"]:
				_expect(route.hp==route.MAX_HP-route.DUNGEONS[3].damage,"原地只受一次伤害")
			else:
				_expect(route.hp==route.MAX_HP,"反制成功 "+mode)
			if mode=="cut":
				_expect(mage.opening_left>0.3,"普通 J 切开满耐久晶核，术士出现破绽")
			if mode=="ally_late": _expect(ally.hp==ally.max_hp-9,"晚入圈的怪物吃到碎片")
	_key(KEY_W,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SHARD CALLER] failures=",failures)
	quit(1 if failures else 0)
