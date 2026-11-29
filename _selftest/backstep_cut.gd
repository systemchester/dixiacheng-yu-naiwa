extends "res://_selftest/journey_route.gd"

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_backcut_%d.cfg" % OS.get_process_id())
	route.records.set_value("weapons","cinder",1)
	route.room = 1
	route.difficulty = 3
	for mode in ["normal","mirror","heavy","shield","pillar","interrupt","late","archer","blocked_retreat"]:
		change_scene_to_file(route.DUNGEONS[0].scene)
		await scene_changed
		var field = current_scene
		var hero = field.player
		var side := -1 if mode=="mirror" else 1
		var start: Vector2 = hero.floor_bounds.position+Vector2(385,73)
		hero.position = start
		hero.facing = side
		route.equip_weapon(0 if mode in ["normal","mirror","archer"] else 2)
		var mobs := get_nodes_in_group("fighter_targets")
		var shield
		for mob in mobs:
			if mob.is_in_group("shield_bearers"): shield = mob
			mob.set_physics_process(false)
			mob.position = mob.bounds.end-Vector2(18,18)
		var body = mobs[0]
		var rear = mobs[1]
		var hits := []
		var after := []
		body.struck.connect(func(n:int): hits.append(n))
		rear.struck.connect(func(n:int): after.append(n))
		if mode!="archer": body.position = start+Vector2(28*side,0)
		rear.position = start-Vector2(97*side,0)
		if mode=="late": rear.position = start-Vector2(55*side,0)
		var pillar = get_nodes_in_group("dungeon_cover")[0]
		pillar.position = hero.floor_bounds.end-Vector2(12,15)
		_tap(KEY_K)
		await _frames(4 if mode!="late" else 27)
		if mode in ["archer","blocked_retreat"]:
			if mode=="blocked_retreat": pillar.position = hero.position-Vector2(69,0)
			var thrower = field._spawn(hero.position+Vector2(173,0),8,false)
			rear.position = rear.bounds.end-Vector2(18,18)
			thrower.pace = 0
			thrower.tactic_rest = 0
			thrower.set_physics_process(true)
			await _frames(2)
			var mark = thrower.marked_attack
			_expect(is_instance_valid(mark),"步兵看到后跳后选择预判投石")
			if is_instance_valid(mark):
				var locked: Vector2 = mark.position
				if mode=="archer":
					_expect(locked.x<hero.position.x-30,"投石落点提前量沿玩家可见的后退方向")
				else:
					_expect(locked.x >= pillar.position.x+pillar.HALF.x+10 and locked.x < hero.position.x,"落点停在障碍迎面一侧")
				_tap(KEY_J)
				await _frames(8)
				_expect(mark.position==locked,"挥斩和继续后退不改变已预警落点")
			continue
		_tap(KEY_J)
		_expect(hero.action==&"backstep_cut" and hero.facing==side,"后跳按 J 立即切入朝前挥斩 "+mode)
		if mode=="interrupt":
			_expect(field._hurt(hero.position.x+30,true,false) and hero.action==&"down","出刀即放弃闪避保护，重击能中断")
			await _frames(65)
			_expect(hits.is_empty() and after.is_empty(),"中断挥斩不会留下刀击和落地波")
			continue
		if mode=="late":
			body.position = hero.position+Vector2(55,0)
		_tap(KEY_J)
		await _frames(10)
		_expect(hits.size()==1 and hero.facing==side,"连按只产生一次朝面前的刀击 "+mode)
		if mode!="late":
			_tap(KEY_M)
			var mid: Vector2 = hero.position
			await _frames(8)
			_expect(paused and mid==hero.position,"暂停冻结移动与挥刀")
			_tap(KEY_ESCAPE)
		for i in 45:
			if hero.action==&"idle": break
			await physics_frame
		_expect(hero.action==&"idle" and absf((start.x-hero.position.x)*side-208)<1 and is_zero_approx(hero.elevation),"后跳保持原位移曲线并完成收招 "+mode)
		if mode=="pillar": pillar.position = hero.position+Vector2(side*54,0)
		if mode=="shield":
			shield.face = -side
			shield.guard_left = 1
			shield.position = hero.position+Vector2(side*50,0)
		await _frames(65)
		_expect(after.size()==(1 if mode in ["heavy","late"] else 0),"重剑波各目标一次，盾牌、柱子截断 "+mode)
	unload_current_scene()
	await process_frame
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BACKSTEP CUT] failures=",failures)
	quit(1 if failures else 0)
