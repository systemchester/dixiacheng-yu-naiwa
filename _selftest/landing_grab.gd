extends "res://_selftest/journey_route.gd"

# 空中键位重映射回归（用户 2026-11-24 拍板）：
# ① 空中普攻 X = 空中斩击 F102-104 一轮，走完可再按续轮（原"追斩/坠击"随重映射退役）；
# ② 空中 ↓+普攻 = 银光落刃，落地前普攻/跳跃均不响应；
# ③ 落刃 CD 未好时 ↓+普攻 不吞键，回落普通空中斩击续轮。
# 注：本文件原名测"坠击急降追抓"，该机制已随追斩移除，改测新空中键位（文件名保留历史）。

var hero

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _encounter() -> void:
	for key in held: _key(key,false)
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	hero.position = hero.floor_bounds.position+Vector2(119,64)
	hero.facing = 1
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(12,8)

func _place_foe() -> void:
	# 把第一只怪摆到上挑/空斩能命中的近身位
	var foe = get_nodes_in_group("fighter_targets")[0]
	foe.position = hero.position+Vector2(44,0)
	foe.face = -1
	foe.pace = 8
	foe.hp = 500
	foe.max_hp = 500
	foe.set_physics_process(true)

func _combo() -> void:
	# 上挑挑空 → 跳追 → 空中斩击命中一轮
	_tap(KEY_Z)
	await _frames(8)
	_tap(KEY_SPACE)
	for i in 32:
		if hero.action==&"jump": break
		await physics_frame
	await _frames(5)
	_tap(KEY_J)
	await _frames(4)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("air_remap_%d.cfg"%OS.get_process_id())
	route.room = 0
	route.difficulty = 3
	for mode in ["repeat","dive_block","cooldown_fallback"]:
		await _encounter()
		var foe = get_nodes_in_group("fighter_targets")[0]
		var cuts: Array[StringName] = []
		foe.struck.connect(func(_amount): cuts.append(hero.action))
		if mode=="repeat":
			_place_foe()
			await _combo()
			_expect(cuts.count(&"air_cut")>=1 and hero.elevation>0,"追跳空中斩击命中浮空目标")
			_tap(KEY_J)
			for i in 60:
				if cuts.count(&"air_cut")>=2: break
				await physics_frame
			_expect(cuts.count(&"air_cut")>=2 and hero.elevation>0,"一轮走完再按普攻续轮，续轮再命中")
			for i in 4:
				_tap(KEY_J)
				await _frames(2)
			_expect(hero.air_cuts_used==2 and not hero.chain_queued,"第二刀后连按不会排队第三刀")
			await _frames(95)
			_expect(cuts.count(&"air_cut")==2 and hero.action==&"idle" and hero.elevation==0,"同一跳只命中两刀并正常落地")
			foe.set_physics_process(false)
			foe.position = hero.floor_bounds.end-Vector2(12,8)
			_tap(KEY_SPACE)
			await _frames(4)
			_tap(KEY_J)
			await _frames(3)
			_tap(KEY_J)
			await _frames(9)
			_tap(KEY_J)
			await _frames(9)
			_expect(hero.action==&"air_cut" and hero.air_cuts_used==2 and not hero.chain_queued and cuts.count(&"air_cut")==2,"再次起跳可重新挥两刀，挥空也受上限约束")
		elif mode=="dive_block":
			_place_foe()
			await _combo()
			_key(KEY_S,true)
			_tap(KEY_J)
			_key(KEY_S,false)
			await _frames(3)
			_expect(hero.action==&"silver_fall","空中 ↓+普攻 直接转银光落刃")
			_tap(KEY_J)
			_tap(KEY_SPACE)
			await _frames(2)
			_expect(hero.action==&"silver_fall" and hero.elevation>0,"落地前普攻/跳跃均不响应且仍在下落")
			for i in 90:
				await physics_frame
				if hero.elevation<=0: break
			await _frames(3)
			_expect(hero.elevation==0 and hero.cooldown_left(&"silver_fall")>0,"落刃正常落地并进入冷却")
		else:
			_place_foe()
			await _combo()
			hero.cooldowns[&"silver_fall"] = 1.5
			_key(KEY_S,true)
			_tap(KEY_J)
			_key(KEY_S,false)
			for i in 30:
				await physics_frame
				if cuts.count(&"air_cut")>=2: break
			_expect(hero.action!=&"silver_fall" and cuts.count(&"air_cut")>=2,"落刃冷却中 ↓+普攻 不吞键，回落空中斩击续轮")
		unload_current_scene()
		await process_frame
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[AIR REMAP] failures=",failures)
	quit(1 if failures else 0)
