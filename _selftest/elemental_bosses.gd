extends "res://_selftest/journey_route.gd"

var signals_seen: Array[int] = []

func _run() -> void:
	await process_frame
	var Spell = load("res://world/elemental_spell.gd")
	var Boss = load("res://world/elemental_boss.gd")
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_elemental_%d.cfg" % OS.get_process_id())
	for dungeon in 3:
		var data: Dictionary = route.DUNGEONS[dungeon]
		route.dungeon = dungeon
		route.hp = route.MAX_HP
		route.room = [4,3,4][dungeon]
		var entry: int = route.room
		change_scene_to_file(data.scene)
		await scene_changed
		var field = current_scene
		for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)
		var gate = field.exits.filter(func(g): return g.room_target == data.element_room)[0]
		_expect(gate.boss_gate and not gate.locked,"支线首领入口解封")
		field.player.position = gate.position
		field._physics_process(0)
		var boss = field.hud.boss_actor
		if not _expect(is_instance_valid(boss) and field.living == 1 and route.room == data.element_room,"进门出现一个首领"):
			continue
		_expect(field.exits[0].locked and boss.title == Boss.NAMES[dungeon] and boss.has_super_armor() and field.hud.boss_hp == boss.max_hp,boss.title+" 血条、霸体与封门")
		var clips: SpriteFrames = boss.motion.clips
		for clip: StringName in [&"idle",&"walk",&"cast",&"heavy",&"hurt",&"death"]:
			_expect(clips.has_animation(clip) and clips.get_frame_count(clip)>8 and clips.get_animation_loop(clip)==(clip in [&"idle",&"walk"]),boss.title+" 多帧动作 "+clip)
		boss.spell_prepared.connect(func(spell): signals_seen.append(spell.kind))
		var seq: Array = [[Spell.Kind.LIGHTNING,Spell.Kind.LIGHTNING],[Spell.Kind.FIREBALL,Spell.Kind.FIREWALL],[Spell.Kind.ICE_DROP,Spell.Kind.ICE_SPIKES]][dungeon]
		for turn in 2:
			if dungeon == 0 and turn == 1: boss.receive_vent_hit(boss.hp/2+1)
			var target: Vector2 = field.player.floor_bounds.get_center()-Vector2(107,0)
			field.player.position = target
			boss.position = target+Vector2(-185 if dungeon == 0 else 185,0)
			boss.pace = 0
			var hp_before: int = route.hp
			var initial := signals_seen.size()
			var shot: Node2D
			for i in 180:
				await physics_frame
				if not boss.pending.is_empty():
					shot = boss.pending[0]
					break
			if not _expect(is_instance_valid(shot) and shot.kind == seq[turn] and not shot.launched,"AI 预警 "+Spell.TITLES[seq[turn]]): continue
			var action: StringName = &"heavy" if turn == 1 else &"cast"
			_expect(boss.swing_clip == action and boss.motion.state == action and clips.get_meta("contact_frames").has(String(action)),"技能选用相应的施法动作及释放帧")
			if dungeon == 0 and turn == 1: _expect(signals_seen.size()-initial == 2,"半血双落雷")
			boss.pace = 20
			if turn == 1: field.player.position = target+Vector2(0,62)
			var hits: Array[int] = []
			shot.contact.connect(func(_x,_block): hits.append(shot.frame))
			var captured := false
			for tick in 235:
				await physics_frame
				if not is_instance_valid(shot): break
				if not captured and "--boss-preview" in OS.get_cmdline_user_args() and shot.launched and shot.frame >= [8,7,18,19,12][shot.kind]:
					captured = true
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("dnf_boss_%d_%d.png" % [dungeon,turn]))
			if turn == 0:
				_expect(route.hp < hp_before and hits.size() == 1 and hits[0] >= Spell.FIRST_HIT[seq[turn]] and hits[0] <= Spell.LAST_HIT[seq[turn]],"留在攻击区会在有效帧扣血")
			else:
				_expect(route.hp == hp_before,"走出预警范围可以避开伤害")
			for i in 80: await physics_frame
		# Repeat the second cast while stationary to check both ground-wall impact windows.
		if dungeon > 0:
			boss.casts = 1
			boss.pace = 0
			field.player.position = field.player.floor_bounds.get_center()
			boss.position = field.player.position+Vector2(180,0)
			var hp_before: int = route.hp
			for i in 140: await physics_frame
			_expect(route.hp < hp_before,"留在"+Spell.TITLES[seq[1]]+"范围会受到伤害")
		var quest_before = route.forge_quest
		boss.expose_opening()
		boss.receive_hit(1,1,0,false)
		for i in 3: await physics_frame
		_expect(boss.motion.state == &"hurt","破绽受到攻击时播放受击序列")
		boss.receive_vent_hit(boss.hp)
		_expect(boss.motion.state == &"death","击败首领播放倒地动作")
		await physics_frame
		_expect(field.living == 0 and not field.exits[0].locked and route.forge_quest == quest_before,"击败首领开门，主线任务状态正确")
		var return_gates: Array = field.exits.filter(func(exit): return exit.room_target == entry)
		if not _expect(return_gates.size()==1,"首领房间保留通向来路的门"): continue
		field._enter_gate(return_gates[0])
		_expect(route.room == entry,"返回原分岔")
		for back in field.exits:
			if back.room_target == data.element_room:
				field._enter_gate(back)
				break
		_expect(field.living == 0 and field.hud.boss_max_hp == 0,"重进已清场房间")
	await _read_movement()
	await _formations()
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ELEMENTAL] failures=",failures)
	quit(1 if failures else 0)

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _formations() -> void:
	var titles := ["护身雷环","三岔焰弹","霜牙合围"]
	for element in 3:
		for response in ["stay","dodge","kill"]:
			route.dungeon = element
			var data: Dictionary = route.DUNGEONS[element]
			route.room = data.element_room
			route.hp = route.MAX_HP
			change_scene_to_file(data.scene)
			await scene_changed
			var field = current_scene
			var hero = field.player
			var boss = field.hud.boss_actor
			var center: Vector2 = hero.floor_bounds.get_center()
			var gap := 82.0 if element == 0 else 236.0
			boss.position = center-Vector2(gap/2,0)
			hero.position = center+Vector2(gap/2,0)
			boss.casts = 1 if element == 0 else 2
			boss.pace = 0
			for tick in 60:
				await physics_frame
				if not boss.pending.is_empty(): break
			var shots: Array = boss.pending.duplicate()
			if not _expect(boss.cast_tell == titles[element] and shots.size() == (8 if element == 0 else 3),"AI 起手 "+titles[element]): continue
			boss.pace = 20
			var hp_before: int = route.hp
			if element == 0:
				for shot in shots:
					_expect(((shot.position-boss.position)/shot.RADII[shot.kind]).length()>1,"雷环中央可站")
			elif element == 1:
				_expect(shots[0].direction.y < 0 and shots[1].direction.y > 0 and shots[2].wait_left > 0,"外侧焰弹先飞，中央焰弹延迟发射")
			else:
				_expect(shots[0].position.x < hero.position.x and shots[1].position.x > hero.position.x and shots[2].position == hero.position and shots[2].wait_left > 0,"冰刺先封两侧，再封锁定位置")
			if response == "dodge":
				var key := KEY_D if element == 0 else KEY_W
				var start: Vector2 = hero.position
				_key(key,true)
				for i in 55:
					await physics_frame
					if start.distance_to(hero.position) >= (31.0 if element == 1 else 54.0): break
				_key(key,false)
			elif response == "kill":
				for i in 100:
					await physics_frame
					if shots[0].launched: break
				boss.receive_vent_hit(boss.hp)
			await _frames(150)
			_expect((route.hp < hp_before) == (response == "stay"),titles[element]+" 命中、走位或击杀结算 "+response)
			for shot in shots: _expect(not is_instance_valid(shot),"整组法术已回收")

func _read_movement() -> void:
	var Spell = load("res://world/elemental_spell.gd")
	for mode in ["guard","pillar","fireball_cover","cross","rush_right","rush_left","jump","storm_up","storm_down","corner"]:
		for key in held.keys(): _key(key,false)
		route.dungeon = 1 if mode in ["guard","pillar","fireball_cover","cross"] else (0 if mode in ["storm_up","storm_down","corner"] else 2)
		var data: Dictionary = route.DUNGEONS[route.dungeon]
		route.hp = route.MAX_HP
		route.room = data.element_room
		change_scene_to_file(data.scene)
		await scene_changed
		var field = current_scene
		var hero = field.player
		var boss = field.hud.boss_actor
		var side := -1 if mode=="rush_left" else 1
		hero.position = hero.floor_bounds.get_center()-Vector2(side*60,0)
		hero.facing = side
		boss.position = hero.position + Vector2(side*175,0)
		boss.set_physics_process(false)
		if mode=="guard": _key(KEY_H,true)
		elif mode=="pillar":
			var cover = load("res://world/dungeon_cover.gd").new()
			cover.position = hero.position.lerp(boss.position,0.5)
			cover.barricade = false
			field.get_node("Actors").add_child(cover)
		elif mode!="fireball_cover":
			if route.dungeon==0: boss.receive_vent_hit(ceili(boss.max_hp*0.52))
			if mode=="corner": hero.position.y = hero.floor_bounds.end.y-21
			if mode=="jump":
				boss.casts = 1
				_tap(KEY_SPACE)
			_key(KEY_SHIFT,true)
			if mode in ["cross","storm_down","corner"]: _key(KEY_S,true)
			elif mode=="storm_up": _key(KEY_W,true)
			else: _key(KEY_D if side==1 else KEY_A,true)
		await _frames(5)
		boss.pace = 0
		boss.set_physics_process(true)
		for i in 10:
			await physics_frame
			if not boss.pending.is_empty(): break
		if not _expect(not boss.pending.is_empty(),"首领自己起手 "+mode): continue
		var spell = boss.pending[0]
		var offset: Vector2 = spell.global_position-hero.global_position
		var watching = spell
		match mode:
			"fireball_cover":
				var cover = load("res://world/dungeon_cover.gd").new()
				cover.position = hero.position+Vector2(48,0)
				field.get_node("Actors").add_child(cover)
				var travel: Vector2 = spell.direction*spell.FIREBALL_SPEED*(spell.LAST_FRAME[spell.kind]+1)/spell.FPS
				var edge: Vector2 = spell.position+travel*spell._first_cover(travel)
				_expect(spell.kind==Spell.Kind.FIREBALL and absf(edge.x-cover.position.x-cover.HALF.x)<1,"火球读条期间掩体切入，火线截在迎弹一侧")
			"guard","pillar":
				_expect(spell.kind==Spell.Kind.FIREWALL and offset.length()<5,"有遮挡或正面格挡时改用地面火墙 "+mode)
			"cross":
				_expect(spell.kind==Spell.Kind.FIREWALL and offset.y>18,"向下跑时火墙封在前方")
			"rush_left","rush_right":
				_expect(spell.kind==Spell.Kind.ICE_SPIKES and offset.x*side>34,"冰刺在逼近方向上拦截 "+mode)
			"jump":
				_expect(spell.kind==Spell.Kind.ICE_DROP and offset.x>25,"空中移动时坠冰瞄准落点")
			_:
				if not _expect(boss.pending.size()==2,"半血双雷各自有落点"): continue
				watching = boss.pending[1]
				var gap: Vector2 = watching.global_position-spell.global_position
				var expected := -1 if mode in ["storm_up","corner"] else 1
				_expect(gap.y*expected>27 and watching.wait_left>0,"第二道雷跟随可见移动方向，贴边时回落场内 "+mode)
		var locked: Vector2 = watching.global_position
		var hp_before: int = route.hp
		if mode not in ["guard","pillar","fireball_cover"]:
			for key in held.keys(): _key(key,false)
			_key(KEY_SHIFT,true)
			_key(KEY_A if mode not in ["rush_left","jump","rush_right"] else KEY_W,true)
		await _frames(14)
		_expect(is_instance_valid(watching) and watching.global_position==locked,"预警亮起后转向不会改变已锁定落点 "+mode)
		boss.pace = 20
		await _frames(116)
		if mode in ["guard","pillar"]:
			_expect(route.hp<hp_before,"停在火墙里会受伤 "+mode)
		elif mode=="fireball_cover":
			_expect(route.hp==hp_before,"站在临时挡住火线的掩体后方能躲开火球")
		else:
			_expect(route.hp==hp_before,"看到锁定后换线能够避开技能 "+mode)
	for key in held.keys(): _key(key,false)

