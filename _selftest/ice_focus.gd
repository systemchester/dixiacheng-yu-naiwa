extends "res://_selftest/journey_route.gd"

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	await process_frame
	var Spell = load("res://world/elemental_spell.gd")
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_ice_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	route.dungeon = 2
	var data: Dictionary = route.DUNGEONS[2]
	for sample in ["break","late","dodge","stay","occupied","melt","dead","exit","party"]:
		route.room = data.element_room
		route.hp = route.MAX_HP
		change_scene_to_file(data.scene)
		await scene_changed
		var field = current_scene
		var hero = field.player
		var boss = field.hud.boss_actor
		var side := -1 if sample=="dodge" else 1
		hero.position = hero.floor_bounds.get_center()-Vector2(side*126,0)
		hero.facing = side
		boss.position = hero.position+Vector2(side*252,0)
		boss.face = -side
		boss.receive_vent_hit(ceili(boss.max_hp*0.52))
		boss.pace = 0
		var seed: Node2D
		for i in 100:
			await physics_frame
			if not boss.pending.is_empty():
				seed=boss.pending[0]
				break
		if not _expect(is_instance_valid(seed) and boss.cast_tell=="凝结冰晶","半血冰女瞄准两人之间的空地 "+sample): continue
		var seed_at := seed.global_position
		if sample=="occupied": hero.position=seed_at
		boss.pace=20
		for i in 180:
			await physics_frame
			if not is_instance_valid(seed): break
		var crystal: Node2D=boss.ice_focus
		if sample=="occupied":
			_expect(not is_instance_valid(crystal) and route.hp<route.MAX_HP,"冰刺照常命中，玩家脚下不会生成实体")
			continue
		if not _expect(is_instance_valid(crystal) and crystal.is_in_group("dungeon_cover") and crystal.global_position.is_equal_approx(seed_at),"预警消退后留下可破坏的冰晶"): continue
		if sample=="exit":
			field._room()
			await _frames(2)
			_expect(not is_instance_valid(crystal),"重建房间清除临时冰晶")
			continue
		if sample=="melt":
			_key(KEY_D,true)
			await _frames(52)
			_key(KEY_D,false)
			_expect(hero.position.x<seed_at.x-crystal.HALF.x and hero.position.x>seed_at.x-60,"实走被冰晶截住")
			_tap(KEY_M)
			var frozen: float = crystal.time_left
			await _frames(35)
			_expect(paused and crystal.time_left==frozen,"地图暂停冻结冰晶寿命")
			_tap(KEY_M)
			await _frames(430)
			_expect(not is_instance_valid(crystal),"没有引导时会自行融化")
			continue
		if sample=="late":
			_tap(KEY_J)
			await _frames(45)
			_expect(crystal.hp>0 and crystal.hp<crystal.STRENGTH,"第一刀削弱尚未引导的冰晶")
		boss.pace=0
		for i in 120:
			await physics_frame
			if not crystal.pulses.is_empty(): break
		if not _expect(crystal.pulses.size()==3 and boss.cast_tell=="冰晶连刺","冰女从冰晶向角色依次标出三道冰刺"): continue
		var chain: Array = crystal.pulses.duplicate()
		var last_at: Vector2 = chain[2].global_position
		_expect((chain[1].global_position.x-chain[0].global_position.x)*side<0 and chain[2].wait_left>chain[1].wait_left and chain[1].wait_left>0,"三道落点沿攻击方向错时展开")
		boss.pace=20
		match sample:
			"party":
				var other = field._spawn_elemental(hero.position+Vector2(-230,28),route.DUNGEONS[0])
				other.prepare_cast()
				var lightning = other.pending[0]
				other.pace=20
				_tap(KEY_7)
				await _frames(23)
				_expect(boss.pending.is_empty() and boss.opening_left>0 and is_instance_valid(lightning) and not lightning.is_queued_for_deletion(),"击碎冰晶只切断所属冰女的法术")
				await _frames(120)
				_expect(route.hp<route.MAX_HP and not is_instance_valid(chain[2]),"混战中独立的落雷继续结算")
			"dead":
				boss.receive_vent_hit(boss.hp)
				await _frames(3)
				_expect(not is_instance_valid(crystal) and not is_instance_valid(chain[2]),"击败冰女立即解除冰晶与连刺")
			"break","late":
				if sample=="late":
					for i in 140:
						await physics_frame
						if chain[0].launched and chain[0].frame>=Spell.FIRST_HIT[Spell.Kind.ICE_SPIKES]: break
				_tap(KEY_J if sample=="late" else KEY_7)
				for i in 60:
					await physics_frame
					if not is_instance_valid(crystal) or crystal.hp<=0: break
				_expect(is_instance_valid(crystal) and crystal.hp<=0 and boss.opening_left>0 and not boss.has_super_armor(),"实击劈碎冰晶并解除首领霸体 "+sample)
				if sample=="break":
					_key(KEY_SHIFT,true)
					_key(KEY_D,true)
					for i in 75:
						await physics_frame
						var depth: float = boss.position.y-hero.position.y
						_key(KEY_S,depth>6)
						_key(KEY_W,depth< -6)
						if hero.position.distance_to(boss.position)<55 and absf(depth)<12: break
					_key(KEY_SHIFT,false)
					_key(KEY_D,false)
					_key(KEY_W,false)
					_key(KEY_S,false)
					_key(KEY_F,true)
					for i in 24:
						await physics_frame
						if hero.absorb_target==boss: break
					_expect(hero.absorb_target==boss and boss.pull_active,"破冰后从原位疾跑接噬魂之手，实抓首领")
					_key(KEY_F,false)
				await _frames(100)
				_expect(route.hp==route.MAX_HP and not is_instance_valid(chain[2]),"剩余连刺不再造成伤害 "+sample)
			"dodge","stay":
				if sample=="dodge": _key(KEY_W,true)
				await _frames(18)
				_expect(chain[2].global_position==last_at,"最后一道预警锁定后不追踪")
				_key(KEY_W,false)
				await _frames(165)
				_expect((route.hp==route.MAX_HP)==(sample=="dodge"),"留在冰阵与移出冰阵的结果不同 "+sample)
				_expect(not is_instance_valid(crystal),"连刺自然结束后冰晶消散")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ICE FOCUS] failures=",failures)
	quit(1 if failures else 0)
