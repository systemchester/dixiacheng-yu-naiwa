extends "res://_selftest/melee_parry.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("guard_cancel_%d.cfg" % OS.get_process_id())
	for mode: String in ["turn","mirror","back","buffer","release","whiff","shield","heavy","wall","unblockable"]:
		await _encounter(mode!="mirror")
		var side: int = hero.facing
		var towards := KEY_D if side>0 else KEY_A
		var guards: int = route.perfect_guards
		var hp: int = route.hp
		var decoy = get_nodes_in_group("fighter_targets")[0]
		decoy.position = hero.position-Vector2(side*60,0)
		decoy.face = side
		decoy.hp = 500
		hero.facing = -side
		if mode in ["whiff","shield"]:
			decoy.position.y += 70
			if mode=="shield":
				partner.position = hero.position-Vector2(side*55,0)
				partner.face = side
				partner.guard_left = partner.HOLD
		if mode in ["turn","mirror","back"]:
			while foe.telegraph>0.24: await physics_frame
		else:
			foe.set_physics_process(false)
		_tap(KEY_J)
		await _frames(2)
		if mode in ["buffer","release","whiff","shield"]:
			_key(KEY_H,true)
			await _frames(1)
			_expect(hero.action==&"slash_1" and not hero.cut_connected,"起手按 H 不跳过尚未命中的刀 "+mode)
			if mode=="release": _key(KEY_H,false)
			await _frames(11)
			if mode=="buffer":
				_expect(hero.action==&"guard" and hero.parry_left>0 and hero.parry_left<hero.PARRY_WINDOW-0.04,"提前按住 H，命中后举刀，招架计时从按键算起")
			elif mode=="release":
				_expect(hero.cut_connected and hero.action==&"slash_1","命中前松开 H 撤销格挡请求")
			else:
				_expect(not hero.cut_connected and hero.action==&"slash_1","挥空或斩盾不能提前格挡 "+mode)
			continue
		for i in 30:
			if hero.cut_connected: break
			await physics_frame
		if not _expect(hero.cut_connected and hero.action==&"slash_1","普攻命中一侧敌人 "+mode): continue
		if mode!="back": _key(towards,true)
		_key(KEY_H,true)
		await _frames(2)
		_expect(hero.action==&"guard" and hero.parry_left>0,"确认命中后取消收势进入格挡 "+mode)
		_key(towards,false)
		if mode in ["turn","mirror","back"]:
			for i in 50:
				await physics_frame
				if route.hp<hp or hero.can_riposte(): break
			if mode=="back":
				_expect(route.hp<hp and not hero.can_riposte(),"背对来刀时格挡失败")
			else:
				_expect(hero.can_riposte() and route.hp==hp and guards+1==route.perfect_guards,"回身格挡能精准招架另一名敌人的挥击 "+mode)
				_tap(KEY_J)
				await _frames(2)
				_expect(hero.action==&"thrust","继续持 H 点 J 发动反刺")
			continue
		if mode=="unblockable":
			_expect(current_scene._hurt(hero.position.x+side*60,true,true,Callable(),false) and hero.action==&"down","不可格挡的攻击仍会击倒")
			continue
		if mode=="wall":
			var wall = get_nodes_in_group("dungeon_cover")[0]
			wall.position = hero.position-Vector2(side*(wall.HALF.x+22),0)
			await _frames(1)
		var start: Vector2 = hero.position
		_expect(not current_scene._hurt(start.x+side*60,true,true),"正面重击被挡住")
		await _frames(26)
		var retreat: float = (start.x-hero.position.x)*side
		_expect(hero.action==&"guard" and route.hp==hp and is_zero_approx(hero.guard_push),"退步时格挡持续，退势自然结束")
		if mode=="wall": _expect(retreat>=0 and retreat<15,"重击后退受身后障碍限制，位移 %.1f" % retreat)
		else: _expect(retreat>15 and retreat<22,"重击格挡后退半步，位移 %.1f" % retreat)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[GUARD CANCEL] failures=",failures)
	quit(1 if failures else 0)
