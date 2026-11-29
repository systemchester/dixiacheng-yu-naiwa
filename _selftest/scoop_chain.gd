extends "res://_selftest/earth_wave.gd"

func _sample(mode: String) -> void:
	await _room(mode=="armor")
	hero.position = hero.floor_bounds.get_center()
	var side := -1 if mode in ["grab","whiff","scoop_whiff"] else 1
	hero.facing = side
	var mob = party[0]
	if mode=="scout": mob = party[1]
	if mode=="armor": mob = party.filter(func(foe): return foe.boss).front()
	if mode=="shield": mob = party[4]
	for cover in get_nodes_in_group("dungeon_cover"):
		cover.position = hero.floor_bounds.position+Vector2(12,12)
	mob.position = hero.position+Vector2(75*side,0)
	mob.face = -side
	mob.max_hp = 500
	if mode=="scout": mob.position = hero.position+Vector2(152,25)
	if mode in ["lane","whiff","scoop_whiff"]: mob.position.y += 60
	if mode=="shield": mob.guard_left = mob.HOLD
	if mode=="wall":
		var wall = get_nodes_in_group("dungeon_cover")[0]
		wall.position = hero.position+Vector2(40,0)
		wall.hp=160
	if mode=="dead": mob.hp=1
	if mode in ["slam","grab","scout"]: mob.set_physics_process(true)
	var hits: Array[int] = []
	var landings: Array[Vector2] = []
	mob.struck.connect(func(amount): hits.append(amount))
	mob.driven_landing.connect(func(at): landings.append(at))
	if mode in ["ground","whiff","scoop_ground","scoop_whiff"]:
		var scoop := mode.begins_with("scoop_")
		var skill := &"scoop" if scoop else &"overhead"
		_tap(KEY_2 if scoop else KEY_1)
		await _frames(2)
		var layers := {}
		var last_pose_at := -1.0
		var last_pose_end := 0.0
		for i in 100:
			if hero.action!=skill: break
			for child in hero.sprite.get_children():
				if not child is AnimatedSprite2D: continue
				if child.sprite_frames not in [AwakenSlashFx.SLASH_N_FRAMES,AwakenSlashFx.SLASH_D_FRAMES]: continue
				if not layers.has(child.get_instance_id()):
					layers[child.get_instance_id()] = true
					_expect(hero.sprite.frame==hero.HITS[skill][0][0] and child.position.x*side>0 and child.flip_h==(side<0) and child.flip_v==scoop,"出刀帧在面前按挥刀方向播放刀光 "+mode)
			if hero.sprite.frame==hero.sprite.sprite_frames.get_frame_count(skill)-1:
				if last_pose_at<0: last_pose_at=hero.elapsed
				last_pose_end=hero.elapsed
			await physics_frame
		_expect(layers.size()==2 and last_pose_end-last_pose_at>=0.15 and hero.action==&"idle","只播一次双层斩光，末帧延长后正常收招 "+mode)
		var expected_hits := [hero.HITS[skill][0][2]] if mode.ends_with("ground") else []
		_expect(hits==expected_hits and landings.is_empty(),"刀光不重复伤敌 "+mode)
		return
	if mode in ["slam","grab"]:
		_tap(KEY_J)
		for i in 25:
			await physics_frame
			if hero.cut_connected: break
	_tap(KEY_2)
	await _frames(2)
	_expect(hero.action==&"scoop","数字 2 发动捞斩 "+mode)
	for i in 50:
		await physics_frame
		if hero.last_frame>=hero.HITS[&"scoop"][0][0]: break
	match mode:
		"slam":
			_expect(hero.air_contact and mob.airborne and hits.size()==2,"普攻与捞斩先后命中同一目标")
			var second = party[2]
			second.position = mob.position+Vector2(22,0)
			var other_hits: Array[int] = []
			second.struck.connect(func(amount): other_hits.append(amount))
			_tap(KEY_1)
			await _frames(2)
			_expect(hero.action==&"overhead","挑起后点 1 立即接下斩")
			await _frames(32)
			_expect(hits.size()==4 and landings.size()==1 and not mob.airborne,"下斩刀身与随后着地各结算一次")
			_expect(other_hits.has(hero.HITS[&"overhead"][0][2]) and not second.driven_down,"同一刀也能砍中后排站立敌人")
		"grab":
			_key(KEY_F,true)
			await _frames(16)
			_expect(hero.absorb_target==mob and mob.pull_active and hero.facing==-1,"向左捞起后接 F 抓住实际敌人")
			_key(KEY_F,false)
		"shield":
			_expect(hero.air_contact and mob.airborne and mob.guard_left==0,"捞斩挑开正面举起的盾")
		"scout":
			_expect(mob.dodge_rest>0 and hits.is_empty(),"刀尖外侧的侧翼怪见到起手后躲出剑路")
		_:
			_expect(not hero.air_contact and hits.size()==(1 if mode in ["armor","dead"] else 0),"按碰撞和霸体结算 "+mode)
			_tap(KEY_1)
			await _frames(2)
			_expect(hero.action==&"scoop","未挑起存活敌人时须先收刀 "+mode)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("scoop_chain_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	for mode in ["slam","grab","ground","whiff","scoop_ground","scoop_whiff","shield","scout","armor","dead","lane","wall"]:
		await _sample(mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SCOOP CHAIN] failures=",failures)
	quit(1 if failures else 0)
