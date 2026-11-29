extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("relic_play_%d.cfg" % OS.get_process_id())
	seed(71219)
	for dodge in [false,true]:
		for index in [8,7]:
			var data: Dictionary = route.DUNGEONS[index]
			for room in (range(5) if index == 8 else [3]):
				route.dungeon = index
				route.difficulty = 0
				route.room = room
				route.hp = route.MAX_HP
				change_scene_to_file(data.scene)
				await scene_changed
				await _probe(current_scene,dodge)
				if dodge and index==7:
					route.hp = route.MAX_HP
					change_scene_to_file(data.scene)
					await scene_changed
					await _probe(current_scene,true,true)
	route.dungeon = 8
	route.room = 1
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[8].scene)
	await scene_changed
	await _guard_cycle(current_scene)
	for mode in ["stand","jump","dodge"]: await _king_check(mode)
	for mode in ["stand","escape","jump","interrupt"]: await _king_spin(mode)
	for move in ["stomp","charge"]:
		for evade in [false,true]: await _rider_check(move,evade)
	for response in ["stand","escape","interrupt"]: await _rider_sweep(response)
	for response in ["edge_hit","edge_safe","sidestep","wall","cover","interrupt","right_up","right_down","left_up","left_down"]: await _rider_line(response)
	await _apophis_forms()
	for room in [0,2,3,4]:
		route.dungeon=8
		route.room=room
		route.hp=route.MAX_HP
		change_scene_to_file(route.DUNGEONS[8].scene)
		await scene_changed
		await _chamber_check(current_scene)
	for index in [8,7]:
		# Each route starts with the same supplies as a new player.
		route.records = ConfigFile.new()
		seed(71219+index)
		if not await _play(index):
			_expect(false,"未完成副本 %d" % index)
			break
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path):
		DirAccess.remove_absolute(route.records_path)
	print("[LIVE] failures=",failures)
	quit(int(failures>0))

func _guard_cycle(field) -> void:
	var guard = get_nodes_in_group("fighter_targets")[0]
	var knocks := [0]
	guard.speed = 0.0
	field.player.position = field.player.floor_bounds.position + Vector2(35,24)
	var hero_hp: int = route.hp
	guard.struck.connect(func(_damage): knocks[0] += 1)
	guard.receive_series_hit(40,1,0,false,72)
	var after_hit: int = guard.hp
	await process_frame
	_expect(after_hit == guard.max_hp-40 and route.hp==hero_hp,"可攻击阶段只扣骑士血量")
	var flips := 0
	var previous: bool = guard.guard_absorbs
	for frame in 620:
		await physics_frame
		if previous == guard.guard_absorbs: continue
		flips += 1
		previous = guard.guard_absorbs
		_expect(guard.guard_duration >= 1.5 and guard.guard_duration <= 2.0,"阶段时长在 1.5 到 2 秒内")
		if flips == 1:
			var left: float = guard.guard_remaining
			paused = true
			for tick in 12: await process_frame
			_expect(guard.guard_remaining == left,"暂停时阶段倒计时冻结")
			paused = false
			field.grace = 0
			guard.receive_series_hit(12,1,0,false,72)
			await process_frame
			_expect(route.hp==hero_hp-6 and field.hud.hp_value==route.hp,"跨阶段的 12 点攻击反伤 6 点，玩家血条同步")
			_expect(guard.hp == after_hit+12 and knocks[0]==1,"同一多段技能跨阶段后转为回血")
			guard._bleed_hit()
			_expect(guard.hp == after_hit+12+guard.BLEED_DAMAGE,"持续出血按当下阶段结算")
			guard.receive_weapon_hit(400,1,0,guard.position.x-40)
			_expect(guard.hp==guard.max_hp and field.hud.boss_hp==guard.hp and knocks[0]==1,"武器命中回血有上限，血条同步")
			await process_frame
			_expect(route.hp==hero_hp-6,"连续命中共享受伤保护")
			field.grace = 0
			guard._bleed_hit()
			guard.receive_vent_hit(30)
			await process_frame
			_expect(route.hp==hero_hp-6,"已有出血和场景机关不触发反伤")
			guard.receive_weapon_hit(400,1,0,guard.position.x-40)
			await process_frame
			_expect(route.hp==hero_hp-26,"满血守护骑士也会反伤，单次上限 20")
		elif flips == 2:
			guard.receive_series_hit(22,1,0,false,72)
			field.grace = 0
			await process_frame
			_expect(guard.hp==guard.max_hp-22 and knocks[0]==2 and route.hp==hero_hp-26,"再次切换后恢复正常伤害")
		elif flips == 3:
			guard.set_physics_process(false)
			field.grace = 0
			route.hp = 1
			field.player.position = guard.position - Vector2(58,0)
			field.player.facing = 1
			_tap(KEY_J)
			for tick in 90:
				await physics_frame
				if route.hp==0: break
			_expect(route.hp==0 and field.player.action==&"defeat" and field.get_node("Interface/DungeonPause").revival,"反伤阶段实按 J 可触发正常死亡和复活币流程")
			return
	_expect(false,"守护骑士完成阶段切换及反伤检查")

func _king_check(mode: String) -> void:
	route.dungeon = 8
	route.room = route.DUNGEONS[8].boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[8].scene)
	await scene_changed
	var field = current_scene
	var king = get_nodes_in_group("fighter_targets")[0]
	var hero = field.player
	_expect(king.title=="波罗丁王" and field.living==1,"五骑士之后进入国王房")
	var hits := [0]
	king.hammer_landed.connect(func(_p): hits[0]+=1)
	for i in 320:
		if king.telegraph>0 and king.telegraph<0.12:
			if mode=="jump": _tap(KEY_SPACE)
			elif mode=="dodge": _tap(KEY_K)
			break
		await physics_frame
	for i in 90:
		await physics_frame
		if hits[0]>0: break
	_expect(hits[0]==1 and field._shake_strength>=8.0,"落锤触发一次全场震屏")
	_expect((route.hp==route.MAX_HP)==(mode=="jump"),"远端实按 %s 的震地伤害判定"%mode)
	if mode!="jump": return
	for i in 380:
		await physics_frame
		if field.living>1: break
	_expect(field.living==5,"第一道王令召唤四名近卫")
	for guard in get_nodes_in_group("fighter_targets"):
		if guard!=king: _expect(guard.title=="王陵近卫" and not guard.caster and not guard.boss,"近卫使用无属性近战")
	king._damage(king.max_hp/2)
	for i in 700:
		await physics_frame
		if king.summons==2: break
	_expect(king.summons==2 and field.living==9,"半血后召出第二批近卫")
	king._damage(king.max_hp)
	_expect(field.living==8 and field.exits[0].locked,"国王倒下时仍需清除残余近卫")
	for guard in get_nodes_in_group("fighter_targets"): guard._damage(guard.max_hp)
	_expect(field.living==0 and not field.exits[0].locked,"清场后开放出口")

func _king_spin(mode: String) -> void:
	route.dungeon = 8
	route.room = route.DUNGEONS[8].boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[8].scene)
	await scene_changed
	var field = current_scene
	var hero = field.player
	var king = get_nodes_in_group("fighter_targets")[0]
	king.position = hero.floor_bounds.get_center()-Vector2(200,0)
	hero.position = king.position+Vector2(42 if mode=="jump" else 150,0)
	king.slams = 2
	king.summons = 1
	king.pace = 0
	var contacts := [0]
	var heights: Array[float] = []
	king.spin_contact.connect(func(_x):
		contacts[0] += 1
		heights.append(hero.elevation))
	var start: Vector2 = king.position
	var warned := 0
	var poses := {}
	var travel := 0.0
	var previous := start
	for i in 420:
		await physics_frame
		if king.spin_phase == king.Spin.WINDUP:
			warned += 1
			if mode=="jump" and warned==32: _tap(KEY_SPACE)
			if mode=="escape":
				_key(KEY_D,true)
				_key(KEY_W,true)
		elif king.spin_phase == king.Spin.SWEEP:
			if mode=="interrupt":
				king._damage(king.max_hp)
				_expect(king.spin_phase==king.Spin.OFF and not king.signature.visible and king.motion.state==&"death","死亡立即停止旋风并切换死亡动画")
				return
			poses[king.art.texture] = true
			travel += previous.distance_to(king.position)
		elif warned>0: break
		previous = king.position
	_release()
	_expect(warned>=48 and warned<=53 and poses.size()>=10 and travel>140,"王锤预警后移动旋转，动画帧数 %d，移动 %.0f 像素" % [poses.size(),travel])
	if mode=="jump":
		_expect(not heights.is_empty() and heights.max()>72 and route.hp<route.MAX_HP,"旋风锤命中跳至高处的角色")
	elif mode=="escape":
		_expect(route.hp==route.MAX_HP and contacts[0]==0,"看到旋风预警后侧移撤离，全程避开")
	else:
		_expect(contacts[0]>=1 and contacts[0]<=3 and route.hp<route.MAX_HP,"站在锤圈内受伤，每转至多命中一次")
	_expect(king.spin_phase==king.Spin.OFF and not king.signature.visible and king.slams==2 and king.summons==1,"旋风收招，震地和召唤各自计数")

func _rider_check(move: String,evade: bool) -> void:
	route.dungeon = 7
	var data: Dictionary = route.DUNGEONS[7]
	route.room = data.guardian_room
	route.hp = route.MAX_HP
	change_scene_to_file(data.scene)
	await scene_changed
	var hero = current_scene.player
	var enemies = get_nodes_in_group("fighter_targets")
	if not _expect(enemies.size()==1 and enemies[0].boss and enemies[0].species=="headless_ride","冥骑关门单独生成无头骑士首领"): return
	var rider = enemies[0]
	rider.position = hero.floor_bounds.get_center()-Vector2(125,0)
	rider.next_heavy = move=="stomp"
	rider.pace = 0.0
	hero.position = rider.position+Vector2(106 if move=="stomp" else 215,0)
	var warned := false
	var released := false
	for i in 155:
		await physics_frame
		if rider.telegraph>0:
			warned = true
			if evade and move=="charge": _key(KEY_W,true)
			if evade and move=="stomp" and rider.telegraph<0.20 and hero.action==&"idle": _tap(KEY_SPACE)
		if rider.rush_left>0 or rider.shockwave>0: released = true
		elif released: break
	_release()
	_expect(warned and released and (route.hp==route.MAX_HP)==evade,"无头骑士 %s %s" % [move,"避开" if evade else "命中"])

func _release() -> void:
	for code in [KEY_A,KEY_D,KEY_W,KEY_S]: _key(code,false)

func _apophis_forms() -> void:
	route.dungeon = 7
	var data: Dictionary = route.DUNGEONS[7]
	route.room = data.boss_room
	route.hp = route.MAX_HP
	change_scene_to_file(data.scene)
	await scene_changed
	var field = current_scene
	var sword = field.hud.boss_actor
	var hero = field.player
	var start: Vector2 = hero.floor_bounds.get_center()+Vector2(215,0)
	sword.position = start
	var fallen := [0]
	sword.fallen.connect(func(): fallen[0]+=1)
	var music = root.get_node("Music")
	_expect(music.requested.resource_path.ends_with("/诺伊佩拉boss.ogg"),"魔剑一阶段使用诺伊佩拉")
	sword.receive_weapon_hit(sword.max_hp*4,1,0,hero.position.x)
	_expect(sword.form==sword.Form.RETURNING and not sword.dead and field.living==1 and fallen[0]==0,"一阶段归零仍封门，回中时不掉落")
	hero.position.x = hero.floor_bounds.position.x
	var center_checks := 0
	var saw_center := true
	var reveal_frames := 0
	var recall_music_ok := true
	var unsealing_music_ok := true
	for tick in ceili((sword.RECALL_TIME+sword.AWAKEN_TIME+0.5)*Engine.physics_ticks_per_second):
		await physics_frame
		if sword.form==sword.Form.UNBOUND: break
		reveal_frames += 1
		sword.receive_vent_hit(9999)
		if sword.form==sword.Form.RETURNING:
			recall_music_ok = recall_music_ok and music.requested.resource_path.ends_with("/诺伊佩拉boss.ogg")
		if sword.form==sword.Form.AWAKENING:
			unsealing_music_ok = unsealing_music_ok and music.requested.resource_path.ends_with("/邪龙之墓boss.ogg")
			center_checks += 1
			if center_checks == 25: hero.position.x = hero.floor_bounds.end.x
			saw_center = saw_center and absf(sword.global_position.x-field.get_node("Backdrop").global_position.x)<1 and sword.motion.state==&"awaken"
	_expect(center_checks>25 and saw_center and sword.form==sword.Form.UNBOUND and sword.hp==sword.max_hp and field.hud.boss_name==sword.title,"玩家位于两侧时均在底图中央解封并刷新血条")
	_expect(reveal_frames>=3.7*Engine.physics_ticks_per_second,"归位与解封完整播放后才进入战斗")
	_expect(recall_music_ok and unsealing_music_ok and music.playing and music.stream.resource_path.ends_with("/邪龙之墓boss.ogg"),"归位保留一阶段曲，解封起切歌并持续播放")
	for clip in [&"idle",&"walk",&"attack",&"heavy",&"hurt",&"death"]:
		_expect(sword.motion.clips.get_frame_count(clip)>5,"解封魔剑独立序列 "+clip)
	var seen := {}
	var last_rite := -1
	for turn in 10:
		var evade := turn >= 5
		if turn == 5: seen.clear()
		route.hp = route.MAX_HP
		hero.position = hero.floor_bounds.get_center()
		sword.position = hero.position-Vector2(185,0)
		sword.next_heavy = true
		sword.pace = 0
		for i in 100:
			await physics_frame
			if sword.telegraph>0: break
		var rite: int = sword.rite
		_expect(sword.telegraph>0 and not seen.has(rite) and rite != last_rite,"五种剑技轮换且相邻不重复")
		last_rite = rite
		seen[rite] = true
		sword.pace = 20
		var before: int = route.hp
		var casts := 0
		var winding := false
		var rain_target := Vector2.ZERO
		var gap_side := 1 if hero.position.y<=sword.bounds.get_center().y else -1
		for i in 360:
			if sword.telegraph>0:
				if not winding:
					casts += 1
					rain_target = sword.signature.global_position
				if evade:
					match rite:
						sword.Rite.QUAKE:
							if sword.telegraph<0.18 and hero.elevation==0: _tap(KEY_SPACE)
						sword.Rite.GATE:
							_key(KEY_S if gap_side>0 else KEY_W,absf(hero.global_position.y-rain_target.y)<40)
						sword.Rite.RAIN:
							_key(KEY_D,true)
						_: _key(KEY_W,true)
				if rite==sword.Rite.RAIN and sword.telegraph<0.022:
					_expect(sword.signature.global_position==rain_target,"每把追剑落点在预警期间锁定")
			elif winding:
				_release()
				if sword.rain_strike==0: break
			winding = sword.telegraph>0
			await physics_frame
		_release()
		_expect(casts==(3 if rite==sword.Rite.RAIN and evade else 1) and (route.hp==before)==evade,"实战%s · %s" % [sword.RITE_NAMES[rite],"躲开" if evade else "站定命中"])
		for i in 105: await physics_frame
	for wave in 2:
		sword.receive_vent_hit(ceili(sword.max_hp*(0.26 if wave==0 else 0.41)))
		sword.pace = 0
		var warned := false
		for i in 240:
			await physics_frame
			warned = warned or sword.tell_text()=="亡骨集结"
			if sword.legion_wave==wave+1: break
		var army := get_nodes_in_group("fighter_targets").filter(func(mob): return mob.get_meta("skeleton_master",0)==sword.get_instance_id())
		_expect(warned and army.size()==(4 if wave==0 else 6) and field.living==army.size()+1,"魔剑召唤预警、两波兵力与房间计数")
		if wave==0 and not army.is_empty():
			var soldier=army[0]
			soldier.counter()
			var winding_up: bool = soldier.telegraph > 0
			soldier.receive_hit(1,1,0,false)
			_expect(soldier.motion.has_clip(&"death") and soldier.motion.has_clip(&"attack") and winding_up and soldier.telegraph==0 and soldier.hurt_left>0,"死灵骷髅使用独立序列且可以打断")
			soldier.receive_vent_hit(soldier.hp)
			_expect(field.living==4 and not sword.dead,"可单独击败死灵骷髅")
	sword.receive_vent_hit(sword.max_hp*4)
	_expect(sword.dead and sword.motion.state==&"death" and fallen[0]==1 and field.living==0,"二阶段死亡才清场结算一次")

func _rider_line(response: String) -> void:
	route.dungeon = 7
	var data: Dictionary = route.DUNGEONS[7]
	route.room = data.guardian_room
	route.hp = route.MAX_HP
	change_scene_to_file(data.scene)
	await scene_changed
	var rider = current_scene.hud.boss_actor
	var hero = current_scene.player
	var side := -1 if response in ["edge_safe","wall","left_up","left_down"] else 1
	var depth := -1 if response.ends_with("_up") else (1 if response.ends_with("_down") else 0)
	var start: Vector2 = hero.floor_bounds.get_center()-Vector2(side*185,0)
	start.y -= depth*40
	if response == "wall": start.x = hero.floor_bounds.position.x+380
	rider.position = start
	var offset := Vector2(side*345,depth*80)
	hero.position = start+offset
	var direction := offset.normalized()
	if response == "cover":
		var cover = load("res://world/dungeon_cover.gd").new()
		cover.position = start+Vector2(side*235,0)
		current_scene.get_node("Actors").add_child(cover)
	rider.pace = 0
	var hits := [0]
	rider.rush_contact.connect(func(_x): hits[0]+=1)
	var locked := Vector2.INF
	var ran := false
	var aligned := true
	var thrust_poses := {}
	for tick in 160:
		await physics_frame
		if rider.line_state == rider.LineCharge.WINDUP and not locked.is_finite():
			locked = rider.line_end
			_expect(rider.motion.has_clip(&"line_brace") and rider.motion.state == &"line_brace","预警时已向前端斧 "+response)
			match response:
				"edge_hit": hero.position.y += rider.LINE_HALF_WIDTH-1
				"edge_safe": hero.position.y -= rider.LINE_HALF_WIDTH+1
				"sidestep": _key(KEY_W,true)
				"left_down","right_up": _key(KEY_W if depth>0 else KEY_S,true)
				"interrupt": rider.receive_vent_hit(rider.hp)
		if rider.line_state == rider.LineCharge.RIDING:
			ran = true
			aligned = aligned and absf(direction.cross(rider.position-start))<0.1 and rider.line_end == locked
			aligned = aligned and rider.motion.state == &"line_thrust" and rider.art.flip_h == (side > 0)
			thrust_poses[rider.art.texture] = true
		elif locked.is_finite() and rider.line_state == rider.LineCharge.READY: break
	_release()
	_expect(locked.is_finite() and aligned and ran == (response!="interrupt"),"贯阵突袭锁线 "+response)
	_expect((hits[0]==1 and route.hp<route.MAX_HP) if response in ["edge_hit","wall","left_up","right_down"] else (hits[0]==0 and route.hp==route.MAX_HP),"贯阵突袭按冲到的位置结算一次 "+response)
	if ran:
		_expect(thrust_poses.size()>=3,"位移期间持续播放端斧疾驰序列 "+response)
		_expect(rider.position.distance_to(locked)<1.0,"冲刺在预警尽头停下 "+response)
		if response=="wall": _expect(is_equal_approx(locked.x,hero.floor_bounds.position.x),"左侧墙面截断冲刺")
		if response=="cover": _expect(locked.x<hero.position.x,"坚固掩体截断冲刺")

func _rider_sweep(response: String) -> void:
	route.dungeon = 7
	var data: Dictionary = route.DUNGEONS[7]
	route.room = data.guardian_room
	route.hp = route.MAX_HP
	change_scene_to_file(data.scene)
	await scene_changed
	var rider = current_scene.hud.boss_actor
	var hero = current_scene.player
	var side := -1 if response == "escape" else 1
	var start: Vector2 = hero.floor_bounds.get_center()-Vector2(side*140,0)
	rider.position = start
	hero.position = start+Vector2(side*(245 if response=="interrupt" else 130),0)
	rider.sweep_rest = 0
	rider.pace = 0
	var contacts := [0]
	rider.sweep_contact.connect(func(_x): contacts[0]+=1)
	var warned := false
	var played := false
	var trail_aligned := true
	var positions: Array[float] = []
	for i in 200:
		await physics_frame
		if rider.sweep_winding and not warned:
			warned = rider.signature.visible and route.hp == route.MAX_HP
			if response == "escape": _key(KEY_W,true)
		if rider.sweep_elapsed >= 0:
			played = rider.motion.state == &"spin" and rider.motion.has_clip(&"spin")
			var frame := floori(fmod(rider.sweep_elapsed,rider.TURN_TIME)/rider.TURN_TIME*rider.AXE_EDGE.size())
			var tip: Vector2 = rider.art.get_rect().position+rider.AXE_EDGE[frame]
			if rider.art.flip_h: tip.x = -tip.x
			trail_aligned = trail_aligned and rider.blade_trail.visible and rider.blade_trail.global_position.distance_to(rider.art.to_global(tip)) < 0.5
			trail_aligned = trail_aligned and rider.blade_trail.show_behind_parent == (frame in [2,3,4,5,6])
			positions.append(rider.position.x)
			if response == "interrupt":
				rider.receive_vent_hit(rider.hp)
				break
		elif not positions.is_empty(): break
	_release()
	_expect(warned and played,"骑士先预警再播放独立旋斩动作")
	_expect(trail_aligned and not rider.blade_trail.visible,"移动旋斩刀光随刃口、切换遮挡并在收招或死亡时消失")
	if response == "interrupt":
		await physics_frame
		_expect(rider.dead and rider.sweep_elapsed < 0 and not rider.signature.visible and contacts[0]==0,"骑士死亡会解除移动旋斩")
		return
	_expect(positions.size()>60 and side*(positions.back()-positions.front())>165,"旋斩连续移动超过一个身位")
	_expect(rider.sweep_elapsed<0 and rider.sweep_rest>0 and not rider.signature.visible,"收斧后退出扫击并进入冷却")
	_expect((contacts[0] in [1,2] and route.hp<route.MAX_HP) if response=="stand" else (contacts[0]==0 and route.hp==route.MAX_HP),"回旋骑斩 "+response)

func _probe(field,dodge: bool, return_to_cut := false) -> void:
	var mob = get_nodes_in_group("fighter_targets")[0]
	var hero = field.player
	# Isolate the blade telegraph from floor hazards; the chamber and route tests exercise those separately.
	if mob.species == "relic_frost": mob.chamber.ice.set_physics_process(false)
	if mob.species in ["relic_wind","relic_ember"]: mob.chamber.set_physics_process(false)
	var warns := 0
	var age := 0
	var initial: int = route.hp
	var start_y := 0.0
	var saw_second := false
	var first_hp := 0
	var released := [0]
	mob.counter_swing.connect(func(heavy): released[0] += int(heavy))
	for frame in 850:
		if warns == 0:
			if mob.telegraph>0 and mob.next_heavy and mob.signature.visible:
				warns = 1
				start_y = hero.position.y
				initial = route.hp
				_release()
				if dodge:
					match mob.species:
						"relic_wind","relic_guard","relic_ember","apophis": _key(KEY_S if hero.position.y<374 else KEY_W,true)
						"relic_light": _key(KEY_A if hero.position.x<mob.position.x else KEY_D,true)
						"relic_frost": _key(KEY_A if hero.position.x>field.player.floor_bounds.position.x+390 else KEY_D,true)
			else:
				var offset: Vector2 = mob.position-hero.position
				_key(KEY_D,offset.x>43)
				_key(KEY_A,offset.x < -43)
				_key(KEY_W,offset.y < -4)
				_key(KEY_S,offset.y > 4)
		else:
			age+=1
			if dodge and mob.species=="relic_light" and age==5: _release()
			if mob.species=="apophis" and mob.followups>0:
				if not saw_second: first_hp=route.hp
				saw_second=true
				if return_to_cut:
					_key(KEY_S,hero.position.y<start_y-2)
					_key(KEY_W,hero.position.y>start_y+2)
			if age> (128 if mob.species=="relic_frost" else 77): break
		await physics_frame
	_release()
	_expect(warns==1 and released[0]>=1,"%s 自主预警并释放" % mob.species)
	if mob.species=="apophis": _expect(saw_second,"魔剑第二道剑痕出现")
	if return_to_cut: _expect(first_hp==initial,"第一斩躲过再回到剑痕")
	_expect(mob.opening_left<=0,"秘技收招后继续战斗")
	print("[LIVE] ",mob.species," dodge=",dodge," HP ",initial," -> ",route.hp," tell=",warns," attack=",released," location=",hero.position," boss=",mob.position)
	_expect(route.hp==initial if dodge and not return_to_cut else route.hp<initial,"%s %s" % [mob.species,"躲开" if dodge else "承伤"])

func _bounds(field) -> void:
	var hero=field.player
	for code in [KEY_W,KEY_S]:
		_key(code,true)
		for frame in 105: await physics_frame
		_key(code,false)
		var limit: float = hero.floor_bounds.position.y if code==KEY_W else hero.floor_bounds.end.y
		_expect(absf(hero.position.y-limit)<2.0,"行走边界 %s %s" % [field.hud.stage_name,limit])

func _play(index: int) -> bool:
	route.travel_town(route.MARKET,route.WAYSTATION)
	if not await _scene(route.WAYSTATION): return _expect(false,"营地")
	await _bounds(current_scene)
	_key(KEY_W,true)
	for frame in 29: await physics_frame
	_key(KEY_W,false)
	if not await _walk(KEY_D,route.DUSK_SELECT): return false
	var menu=current_scene
	_click(menu.cards[index-7].get_center())
	_tap(KEY_J)
	var data: Dictionary=route.DUNGEONS[index]
	if not await _scene(data.scene): return _expect(false,"进图")
	var field=current_scene
	var rooms: Array = range(data.rooms.size()) if index==8 else [0,1,2,1,4,3]
	for step in rooms.size():
		var room: int=rooms[step]
		if index==7 and room in [0,1] and field.living>0:
			var types := {}
			for mob in get_nodes_in_group("fighter_targets"):
				_expect(not mob.boss and mob.species in ["tomb_stagjaw","tomb_hound","tomb_moth","tomb_scorpion","tomb_coffer","chain_warden"],"剑冢兽群 "+mob.title)
				types[mob.species] = true
			_expect(types.size()==(4 if room==0 else 6),"剑冢普通房怪物种类")
		if field.living>0:
			if not await _battle(field): return false
			print("[LIVE] cleared ",data.rooms[room]," HP ",route.hp)
		# Walk vertically away from gates, after clearing enemies.
		var safe_x: float = field.player.floor_bounds.position.x+510
		for frame in 650:
			var diff: float=safe_x-field.player.position.x
			if absf(diff)<5: break
			_key(KEY_A,diff<0)
			_key(KEY_D,diff>0)
			await physics_frame
		_release()
		if not (index==7 and step==3): await _bounds(field)
		if not _expect(route.room == room,"检查边界后仍在本房间"): return false
		var next: int=rooms[step+1] if step+1<rooms.size() else -1
		var way: Vector2i=Vector2i.RIGHT if next==-1 else data.cells[next]-data.cells[room]
		if not await _cross_room(field,way,next):return false
	_expect(route.won,"正常战斗通关 "+data.title)
	for frame in 50: await physics_frame
	_tap(KEY_J)
	return _expect(route.claimed_card>=0,"翻牌 "+data.title)

func _battle(field) -> bool:
	var hero=field.player
	var panel = field.get_node("Interface/DungeonPause")
	var nav=preload("res://world/cover_navigation.gd").new()
	var skills=[["awaken",KEY_T],["draw_slash",KEY_7],["earth_crush",KEY_R],["eruption",KEY_U],["blood_sword",KEY_G],["ghost_slash",KEY_4],["cross",KEY_L]]
	for frame in 11000:
		if field.living==0:
			_release()
			return _expect(not field.exits[0].locked,"清场开门")
		if panel.revival:
			_release()
			while is_instance_valid(panel) and panel.revival and not panel.visible:
				await process_frame
			if not is_instance_valid(panel) or route.changing: return _expect(false,"复活币耗尽")
			_tap(KEY_J)
			await physics_frame
			continue
		if route.hp<110 and route.potions>0 and field.hud.potion_cooldown<=0: _tap(KEY_3)
		var mobs=get_nodes_in_group("fighter_targets")
		var target
		var quake_imminent := false
		for mob in mobs:
			if mob.dead: continue
			if mob.species=="borodin" and mob.next_heavy and mob.telegraph>0.0 and mob.telegraph<0.23:
				quake_imminent = true
			if target==null or hero.position.distance_squared_to(mob.position)<hero.position.distance_squared_to(target.position): target=mob
		if quake_imminent and hero.action in [&"idle",&"run"]:
			_tap(KEY_SPACE)
			await physics_frame
			continue
		if not is_instance_valid(target):
			await physics_frame
			continue
		var diff: Vector2=target.position-hero.position
		if hero.action in hero.GROUND:
			if target.telegraph > 0 and target.telegraph < 0.22 and absf(diff.x)<160 and absf(diff.y)<38 and hero.cooldown_left(&"dodge")<=0:
				_tap(KEY_K)
				await physics_frame
				continue
			if hero.awaken_ready_left>0 and diff.x*hero.facing>55 and absf(diff.y)<30:
				_tap(KEY_T)
				await physics_frame
				continue
			if hero.buff_left<=0 and absf(diff.x)>210:
				_tap(KEY_Q)
				await physics_frame
				continue
		var move:=diff
		var covers=get_nodes_in_group("dungeon_cover")
		if absf(diff.x)>100 and preload("res://actors/combat.gd").blocked(covers,hero.position,target.position,18):
			nav.configure(hero.floor_bounds,covers,22)
			move=nav.next_point(hero.position,target.position)-Vector2(hero.position)
		_key(KEY_S,move.y>10)
		_key(KEY_W,move.y < -10)
		_key(KEY_D,move.x>72 or (diff.x>5 and hero.facing<0))
		_key(KEY_A,move.x < -72 or (diff.x < -5 and hero.facing>0))
		if target.species == "relic_guard" and target.guard_absorbs:
			await physics_frame
			continue
		if absf(diff.x)<156 and absf(diff.y)<36 and frame%5==0:
			var used:=false
			for skill in skills:
				if hero.cooldown_left(skill[0])<=0 and hero.action in [&"idle",&"run"]:
					_tap(skill[1])
					used=true
					break
			if not used: _tap(KEY_J)
		await physics_frame
	_release()
	return _expect(false,"战斗超时 %s HP %s" % [field.hud.stage_name,route.hp])

func _chamber_check(field) -> void:
	var boss=get_nodes_in_group("fighter_targets")[0]
	var hero=field.player
	var ch=boss.chamber
	boss.set_physics_process(false)
	var origin: Vector2=ch.global_position
	hero.position=origin+Vector2(443,70)
	match boss.species:
		"relic_wind":
			hero.position = origin+Vector2(443,ch._path_y(443))
			_key(KEY_D,true)
			for frame in 8: await physics_frame
			var east: float=hero.velocity.x
			_release()
			_key(KEY_A,true)
			for frame in 8: await physics_frame
			_release()
			_expect(east>hero.walk_speed and absf(hero.velocity.x)<hero.walk_speed,"顺风快、逆风慢")
			_expect(ch.spikes.size()>=10,"风场多处地刺")
			var fixed_spikes := PackedVector2Array()
			var sizes := PackedFloat32Array()
			for spike in ch.spikes:
				fixed_spikes.append(spike.at)
				sizes.append(spike.size)
			sizes.sort()
			_expect(sizes[-1]-sizes[0]>0.60,"同场地刺有明显大小差异")
			var middle := Vector2(443,ch._path_y(443))
			for phase in [0.0,0.7,2.4,3.8]:
				ch.clock = phase
				ch.spike_rest = 0.0
				field.grace = 0.0
				hero.position = origin+ch.spikes[0].at
				var hp_before: int = route.hp
				ch._physics_process(0.0)
				_expect(route.hp<hp_before,"不同时刻踏上固定尖刺立即受伤")
				ch.spike_rest = 0.0
				field.grace = 0.0
				hero.position = origin+middle
				hp_before = route.hp
				ch._physics_process(0.0)
				_expect(route.hp==hp_before,"尖刺之间的通道可安全穿行")
				for frame in 72: await physics_frame
			for i in ch.spikes.size():
				_expect(ch.spikes[i].at == fixed_spikes[i],"地刺整场位置固定")
			hero.position = origin+ch.spikes[0].at
			hero.elevation = 60.0
			var hp_in_air: int = route.hp
			ch._physics_process(0.0)
			_expect(route.hp==hp_in_air,"跳过固定尖刺不受伤")
		"relic_frost":
			var ice = ch.ice
			var impacts := [0]
			ice.contact.connect(func(_x): impacts[0]+=1)
			hero.position = origin+Vector2(950,65)
			boss.position = origin+Vector2(450,65)
			ice._form()
			for frame in 75: await physics_frame
			_expect(ice.heading.x>0.95 and ice.global_position.x>origin.x+595 and ice.tracks.size()==4,"冰刺高速向右，留下四段晶痕")
			hero.position = origin+Vector2(270,65)
			for frame in 54: await physics_frame
			_expect(ice.heading.x < -0.85,"冰刺随角色换边转向")
			for frame in 300:
				await physics_frame
				if impacts[0]>0: break
			_expect(impacts[0]==1 and route.hp<route.MAX_HP and ice.phase==ice.Phase.SHATTERED,"追上只命中一次，立即碎裂")
			while hero.action == &"hurt": await physics_frame
			field.grace = 0
			field._hurt(hero.position.x+40,true,true)
			_expect(hero.action==&"down","由骑士重击进入倒地")
			var down_hp: int = route.hp
			while hero.action==&"down": await physics_frame
			for frame in 60: await physics_frame
			_expect(ice.phase==ice.Phase.SHATTERED and route.hp==down_hp and impacts[0]==1,"倒地至普通起身后一秒均不追击或补伤")
			field.grace = 0
			field._hurt(hero.position.x+40,true,true)
			_key(KEY_V,true)
			for frame in 30: await physics_frame
			_expect(hero.action==&"rebound" and impacts[0]==1,"受身蹲伏期间冰刺不锁定")
			_key(KEY_V,false)
			for frame in 64: await physics_frame
			_expect(ice.phase==ice.Phase.SHATTERED and impacts[0]==1,"松开受身后有时间走位")
			for frame in 330:
				await physics_frame
				if ice.phase == ice.Phase.CHASING: break
			_expect(ice.phase==ice.Phase.CHASING and impacts[0]==1,"保护期过后重新凝结追踪")
			# Crossing an active tip in the air is safe; its fading trail has no hitbox.
			hero._start(&"jump")
			hero.elevation=75
			ice.global_position=hero.global_position
			ice._physics_process(0)
			_expect(ice.phase==ice.Phase.CHASING and impacts[0]==1,"跳过冰锋时不会触发伤害")
		"relic_ember":
			var hits := [0]
			boss.chamber_hit.connect(func(_x): hits[0]+=1)
			var old: Vector2=ch.meteor_target
			hero.position=origin+old+Vector2(155,0) if old.x<ch.floor_size.x/2 else origin+old-Vector2(155,0)
			_expect(ch.get_node("Meteor").material is ShaderMaterial,"单颗陨石使用 GPU 材质")
			for frame in 76: await physics_frame
			_expect(route.hp==route.MAX_HP and ch.meteor_target==old,"陨石预警期落点固定")
			for frame in 25: await physics_frame
			_expect(route.hp<route.MAX_HP,"陨石触地按范围命中")
			var hp_before: int=route.hp
			var next_cycle := floori(ch.clock/ch.METEOR_PERIOD)+1
			while floori(ch.clock/ch.METEOR_PERIOD)<next_cycle: await physics_frame
			_expect(hits[0]==1 and route.hp==hp_before,"单轮陨石只命中一次，烟尘不追加伤害")
			var locked: Vector2=ch.meteor_target
			hero.position=origin+Vector2(35 if locked.x>ch.floor_size.x*0.5 else ch.floor_size.x-35,66)
			for frame in 110: await physics_frame
			_expect(ch.meteor_target==locked,"预警后移动不会改变落点")
			_expect(route.hp==hp_before,"移出下一轮落点避过流星")
		"relic_light":
			_key(KEY_D,true)
			for frame in 58: await physics_frame
			_release()
			_expect(ch.darkness>0 and ch.darkness<1,"短暂直视出现暗幕预警")
			_key(KEY_A,true)
			for frame in 3: await physics_frame
			_release()
			for frame in 38: await physics_frame
			_expect(ch.darkness==0 and ch.gaze==0,"预警时转身可以避免致盲")
			_key(KEY_D,true)
			for frame in 3: await physics_frame
			_release()
			for frame in 72: await physics_frame
			_expect(ch.darkness<1 and ch.blind_left==0,"直视超过一秒仍有时间转身")
			for frame in 75: await physics_frame
			_expect(ch.darkness==1 and ch.shade.size.x>=960,"连续直视 2.4 秒触发致盲")
			_expect(ch.shade.get_canvas_layer_node().layer>field.hud.get_canvas_layer_node().layer and ch.shade.color.a>0.9,"致盲覆盖战斗界面和菜单")
			_key(KEY_A,true)
			for frame in 3: await physics_frame
			_release()
			for frame in 96: await physics_frame
			_expect(ch.darkness==1 and ch.gaze==0,"致盲后背身仍会保持黑屏")
			for frame in 28: await physics_frame
			_expect(ch.darkness>0 and ch.darkness<1,"黑屏结束后视野逐渐恢复")
			for frame in 25: await physics_frame
			_expect(ch.darkness==0,"持续背身后完全恢复视野")
	boss._damage(boss.max_hp)
	_expect(not ch.is_physics_processing() and not ch.visible and hero.chamber_wind==0,"首领击败后房间机关停止")
