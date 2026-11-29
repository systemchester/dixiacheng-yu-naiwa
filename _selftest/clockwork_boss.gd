extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("clockwork_test_%d.cfg" % OS.get_process_id())
	route.dungeon = 1
	route.room = route.DUNGEONS[1].boss_room
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	var field = current_scene
	var boss
	field.set_physics_process(false)
	field.player.set_physics_process(false)
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		if mob.boss: boss = mob
		else: mob.receive_vent_hit(mob.hp)
	_expect(boss.max_hp == 480 and field.living == 1,"普通难度熔炉首领生命提高到 480")
	var origin: Vector2 = field.camera.position - Vector2(480,270)
	boss.position = origin + Vector2(650,409)
	field.player.position = boss.position - Vector2(67,0)
	boss.next_heavy = false
	boss.pace = 0
	boss._physics_process(0.01)
	var before: int = boss.hp
	boss.receive_weapon_hit(20,-1,1,field.player.position.x)
	boss.pull_toward(-70)
	boss.spit_out(-1)
	_expect(boss.hp < before and boss.telegraph > 0 and not boss.airborne and not boss.pull_active and boss.hurt_left == 0,"霸体照常扣血，抬手不被挑空或抓取打断")
	_expect(field.hud.popups.any(func(p): return p.text.begins_with("25") and p.font_size == 27),"破招实际伤害飘字")
	for i in 32: boss._physics_process(1.0/60)
	_expect(field.hud.popups.any(func(p): return p.text == "-40"),"挨斧后显示玩家实际失血(-40)")
	boss.receive_vent_hit(boss.hp-roundi(boss.max_hp*0.70))
	for i in 120: boss._physics_process(1.0/60)
	var summons := get_nodes_in_group("clockwork_summons")
	_expect(summons.size() == 2 and field.living == 3 and boss.call_wave == 1,"第一次上弦召出两只活怪并计入房间")
	if summons.size() == 2:
		var crawler = summons[0]
		for clip in [&"idle",&"walk",&"attack",&"hurt",&"death"]:
			_expect(crawler.motion.has_clip(clip),"发条动作 "+String(clip))
		crawler.position = field.player.position + Vector2(116,0)
		crawler.lane = 0
		crawler.pace = 0
		for i in 110:
			crawler._physics_process(1.0/60)
			if crawler.telegraph > 0: break
		_expect(crawler.telegraph > 0 and crawler.melee_reaches(field.player.position,0),"爬兵从近战范围外主动接近并起手")
		for i in crawler.ground_escape_hits - 1: crawler.receive_hit(1,1,0,false)
		_expect(crawler.hurt_left > 0 and not crawler.has_super_armor(),"普通怪未达脱身阈值前可持续打出硬直")
		crawler.receive_hit(1,1,1,false)
		crawler.pace = 0
		crawler.position = field.player.position + Vector2(35,0)
		crawler._physics_process(0.01)
		crawler.receive_hit(1,-1,1,false)
		_expect(crawler.has_super_armor() and crawler.telegraph > 0 and not crawler.airborne,"达到脱身连击上限触发短暂霸体，后续攻击打不断反击")
		crawler._physics_process(1.3)
		_expect(not crawler.has_super_armor(),"普通怪霸体按时结束")
		boss.receive_vent_hit(boss.hp-roundi(boss.max_hp*0.34))
		for i in 145: boss._physics_process(1.0/60)
		_expect(boss.call_wave == 1 and field.living == 3,"上一波存活时不会重复召唤")
		for mob in summons: mob.receive_vent_hit(mob.hp)
		await create_timer(1.2).timeout
		for i in 180: boss._physics_process(1.0/60)
		_expect(boss.call_wave == 2 and field.living == 3,"清除首波后第二波上场")
		boss.receive_vent_hit(boss.hp)
		_expect(field.living == 2 and route.room not in field.cleared_rooms,"首领倒下后仍须清理爬兵")
		for mob in get_nodes_in_group("clockwork_summons"): mob.receive_vent_hit(mob.hp)
		_expect(field.living == 0 and route.room in field.cleared_rooms,"最后一只召唤物死亡后房间解锁")
	await _repair_encounters()
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CLOCKWORK] failures=", failures)
	quit(1 if failures else 0)

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _repair_encounters() -> void:
	for mode in ["repair","blade","throw","reverse","cover","death","block_throw"]:
		change_scene_to_file(route.DUNGEONS[1].scene)
		await scene_changed
		var field = current_scene
		var hero = field.player
		var boss
		for mob in get_nodes_in_group("fighter_targets"):
			if mob.boss: boss = mob
			else: mob.receive_vent_hit(mob.hp)
		var side := -1 if mode=="reverse" else 1
		hero.position = hero.floor_bounds.position+Vector2(380,76)
		hero.facing = side
		boss.position = hero.position+Vector2(side*149,0)
		for cover in get_nodes_in_group("dungeon_cover"): cover.position = hero.floor_bounds.end-Vector2(15,9)
		boss.receive_vent_hit(roundi(boss.max_hp*0.35))
		for i in 150:
			await physics_frame
			if boss.call_wave>0: break
		var summons := get_nodes_in_group("clockwork_summons")
		if not _expect(summons.size()==2,"血线触发的真实召唤 "+mode): continue
		var crawler = summons[0]
		var other = summons[1]
		other.position = boss.bounds.end-Vector2(40,20)
		other.set_physics_process(false)
		boss.set_physics_process(false)
		boss.position = hero.position+Vector2(side*149,0)
		crawler.position = hero.position+Vector2(side*64,0)
		crawler.repair_rest = 0
		var healed: Array[int] = []
		boss.motor_repaired.connect(func(amount: int): healed.append(amount))
		await _frames(3)
		_expect(boss.repair_unit==crawler and crawler.winding_left>1,"发条准备回充，明确连至自己的首领")
		if mode=="repair":
			var before: int = boss.hp
			_tap(KEY_M)
			await process_frame
			var frozen: float = crawler.winding_left
			await _frames(12)
			_expect(paused and crawler.winding_left==frozen,"展开地图时回充读条暂停")
			_tap(KEY_ESCAPE)
			await _frames(92)
			_expect(healed==[24] and boss.hp==before+24 and not crawler.wound and boss.repair_unit==null,"放任回充只消耗一枚弹簧，首领恢复 5%")
			_expect(not crawler.jam_motor(boss) and boss.opening_left<=0,"弹簧耗尽后不能让首领失衡")
		elif mode=="blade":
			_tap(KEY_J)
			await _frames(27)
			_expect(crawler.wound and boss.repair_unit==null and healed.is_empty() and crawler.repair_rest>0,"普攻命中打断回充，保留可以抛投的发条芯")
		elif mode=="cover":
			get_nodes_in_group("dungeon_cover")[0].position = boss.position.lerp(crawler.position,0.5)
			await _frames(90)
			_expect(boss.repair_unit==null and crawler.wound and healed.is_empty(),"实体掩体切断回充连接")
		elif mode=="death":
			boss.receive_vent_hit(boss.hp)
			await _frames(90)
			_expect(healed.is_empty() and crawler.winding_left<=0 and field.living==2,"首领阵亡立即终止回充，召唤物继续参与清房")
		else:
			_key(KEY_F,true)
			await _frames(24)
			_expect(hero.absorb_target==crawler and boss.repair_unit==null,"噬魂之手抓住回充爬兵并断开连接")
			if mode=="block_throw":
				get_nodes_in_group("dungeon_cover")[0].position = hero.position+Vector2(side*101,0)
			else:
				boss.next_heavy = true
				boss.swing_clip = &"heavy"
				boss.counter()
				boss.set_physics_process(true)
			_key(KEY_F,false)
			for i in 58:
				await physics_frame
				if boss.opening_left>0 or crawler.dead: break
			if mode=="block_throw":
				_expect(crawler.wound and boss.opening_left<=0,"抛出的爬兵撞墙时不会隔墙卡住首领")
			else:
				_expect(not crawler.wound and boss.opening_left>0 and boss.telegraph<=0 and not boss.has_super_armor(),"爬兵真实撞到机械牛时卡住重斧并打开抓取窗口 "+mode)
				crawler.receive_vent_hit(crawler.hp)
				hero.position = boss.position-Vector2(side*48,0)
				for i in 40:
					await physics_frame
					if hero.action==&"idle": break
				_key(KEY_H,true)
				_tap(KEY_Z)
				_key(KEY_H,false)
				for i in 35:
					await physics_frame
					if boss.pull_active: break
				_expect(hero.wave_victim==boss and boss.pull_active,"卡住重斧后可以用裂波斩抓住原本霸体的首领 "+mode)
