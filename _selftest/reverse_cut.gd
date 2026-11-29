extends "res://_selftest/journey_route.gd"

var hero
var foe
var shield

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _room(side: int) -> void:
	for key in held: _key(key,false)
	route.hp = route.MAX_HP
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	foe = party[1]
	shield = party[4]
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(10,10)
	hero.position = hero.floor_bounds.position+Vector2(185,98)
	hero.facing = -side
	foe.position = hero.position+Vector2(side*54,0)
	foe.face = -side
	foe.max_hp = 500
	foe.hp = foe.max_hp
	foe.pace = 0
	foe.set_physics_process(true)

func _enemy_swing() -> void:
	for i in 85:
		await physics_frame
		if hero.action==&"hurt": break
	_expect(route.hp<route.MAX_HP and hero.action==&"hurt","敌人近身出刀造成实际伤害和硬直")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("reverse_cut_%d.cfg"%OS.get_process_id())
	route.room = 0
	route.difficulty = 3
	for mode in ["left","right","early_buffer","late","front","shield","cover","pause","revive"]:
		var side := -1 if mode=="left" else 1
		await _room(side)
		if mode=="front": hero.facing = side
		if mode=="early_buffer":
			for i in 50:
				await physics_frame
				if foe.telegraph>0 and foe.telegraph<0.06: break
			_key(KEY_J,true)
		await _enemy_swing()
		if mode=="front":
			_expect(hero.reverse_window==0,"正面命中不触发逆转")
			continue
		_expect(hero.reverse_window>0 and hero.facing==-side,"受背击提示反击，等待玩家主动转身")
		if mode=="revive":
			hero.rise_after_revive()
			_expect(hero.reverse_window==0,"复活清除上次受击机会")
			continue
		if mode in ["early_buffer","late"]:
			await _frames(31)
			_expect(hero.reverse_window==0 and hero.cooldown_left(&"reverse_cut")==0,"受击前按住 J 或错过时机不会消耗冷却")
			_key(KEY_J,false)
			_tap(KEY_J)
			await _frames(2)
			_expect(hero.action==&"slash_1","错过时机后 J 正常普攻")
			continue
		if mode=="pause":
			_tap(KEY_M)
			await _frames(3)
			var window: float = hero.reverse_window
			await _frames(18)
			_expect(paused and window==hero.reverse_window,"地图暂停冻结反击窗口")
			_tap(KEY_M)
		if mode=="shield":
			shield.position = (foe.position+hero.position)*0.5
			shield.face = -side
			shield.guard_left = 1.0
		if mode=="cover":
			get_nodes_in_group("dungeon_cover")[0].position = (foe.position+hero.position)*0.5
		var hp: int = route.hp
		var hits: Array[int] = []
		foe.struck.connect(func(d:int): hits.append(d))
		_tap(KEY_J)
		await _frames(2)
		_expect(hero.action==&"reverse_cut" and hero.facing==side and hero.cooldown_left(&"reverse_cut")>0 and route.hp==hp,"回身向实际来刀侧挥击，先前受到的伤害保留")
		for i in 24:
			await physics_frame
			if hero.last_frame>=2: break
		if mode in ["shield","cover"]:
			_expect(hits.is_empty() and not hero.cut_connected,"回身刀被正面盾牌或障碍截住，不能提前取消")
			_tap(KEY_F)
			await _frames(2)
			_expect(hero.action==&"reverse_cut","挡刀后不开放命中接抓")
			continue
		_expect(hits.size()==1 and hero.cut_connected,"反击只命中一次")
		if mode=="left":
			_key(KEY_F,true)
			await _frames(22)
			_expect(hero.absorb_target==foe and foe.pull_active,"向左回斩命中可接 F 抓住包抄者")
		else:
			_tap(KEY_J)
			await _frames(2)
			_expect(hero.action==&"slash_1","向右回斩命中可直接接 J 连斩")
		await _frames(60)
		current_scene.grace = 0
		hero.facing = -side
		current_scene._hurt(hero.position.x+side*55,false,false,Callable(),true,true)
		_expect(hero.action==&"hurt" and hero.reverse_window==0,"冷却中再次挨背击没有第二次反击")
	for wait_frames in [0,13]:
		await _room(1)
		await _enemy_swing()
		_expect(not foe.retreat_goal.is_finite(),"第一次背袭没有预知玩家会回斩")
		_tap(KEY_J)
		for i in 30:
			await physics_frame
			if hero.cut_connected: break
		_expect(foe.wary_of_reverse,"亲自被回身刀命中后才记住应对")
		var speed: float = foe.speed
		foe.pace = 20
		foe.speed = 0
		for i in 565:
			await physics_frame
			if hero.cooldown_left(&"reverse_cut")<=0: break
		foe.speed = speed
		hero.facing = -1
		foe.position = hero.position+Vector2(57,0)
		foe.face = -1
		foe.flank_side = 0
		foe.pace = 0
		await _enemy_swing()
		_expect(foe.tell_text()=="背袭侧撤" and not foe.wary_of_reverse,"再次得手后主动向安全的另一条线撤退")
		var damage: Array[int] = []
		foe.struck.connect(func(d:int): damage.append(d))
		await _frames(wait_frames)
		_tap(KEY_J)
		await _frames(2)
		_expect(hero.action==&"reverse_cut","窗口内快慢两种输入都能发动")
		for i in 28:
			await physics_frame
			if hero.last_frame>=2: break
		if wait_frames==0:
			_expect(damage.size()==1 and hero.cut_connected,"立即出刀能截住刚刚侧撤的斥候")
		else:
			_expect(damage.is_empty() and not hero.cut_connected and absf(foe.position.y-hero.position.y)>27,"斥候用实际侧移躲开较晚的回斩")
	for event in ["heavy","projectile","airborne","armor"]:
		await _room(1)
		if event=="airborne": hero.elevation = 22
		if event=="armor": hero._start(&"rise")
		current_scene._hurt(foe.position.x,event=="heavy",false,Callable(),true,event!="projectile")
		_expect(route.hp<route.MAX_HP and hero.reverse_window==0,"倒地、远程、空中或霸体受击遵循各自原有规则 "+event)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[REVERSE CUT] failures=",failures)
	quit(1 if failures else 0)
