extends "res://_selftest/journey_route.gd"

var hero
var party: Array[Node]

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _room(boss_room := false) -> void:
	for key in held: _key(key,false)
	route.room = route.DUNGEONS[0].boss_room if boss_room else 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	party = get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(10,10)
		mob.hp = 500
		mob.face = -1
	hero.position = hero.floor_bounds.position+Vector2(205,98)

func _charge(side: int, from_running_attack := false) -> void:
	var direction := KEY_D if side==1 else KEY_A
	_key(KEY_SHIFT,true)
	_key(direction,true)
	await _frames(2)
	if from_running_attack:
		_tap(KEY_J)
		for i in 24:
			await physics_frame
			if hero.cut_connected: break
		_expect(hero.action==&"quick_pair" and hero.cut_connected,"疾跑 J 第一刀取得连段命中")
		_key(KEY_SHIFT,false)
		_key(direction,false)
	_tap(KEY_2)
	await _frames(2)
	_key(KEY_SHIFT,false)
	_key(direction,false)
	_expect(hero.action==&"charge" and hero.facing==side and hero.cooldown_left(&"charge")>0,"疾跑或跑攻按 2 发动破军")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("rising_charge_%s.cfg"%OS.get_process_id())
	route.difficulty = 3
	for side in [-1,1]:
		await _room()
		var victim = party[0]
		victim.position = hero.position+Vector2(side*116,0)
		victim.face = -side
		if side == 1:
			for k in victim.ground_escape_hits - 3:
				victim.receive_hit(1, side, 0, false)
			victim.hp = 500
		var hits: Array[int] = []
		victim.struck.connect(func(power): hits.append(power))
		var start: float = hero.position.x
		await _charge(side,side==1)
		for i in 64:
			await physics_frame
			if hero.air_contact: break
		_expect(hits.size()==(3 if side==1 else 2) and hits[-2]==hero._damage(18,&"charge") and hits[-1]==hero._damage(28,&"charge"),"两段各只命中一次")
		_expect((hero.position.x-start)*side>25 and (victim.position.x-hero.position.x)*side>0,"双向冲刺都停在对手身前")
		if side == 1:
			_expect(victim.has_super_armor() and not victim.airborne and not hero.air_contact,"跑攻起手累计三击，触发该敌人的连击保护")
			continue
		_expect(hero.action==&"charge_rise" and hero.air_contact and victim.airborne,"肩撞接升龙将普通敌人挑起")
		_tap(KEY_SPACE)
		await _frames(3)
		_expect(hero.action==&"jump" and hero.elevation>0,"升龙确认浮空可跳取消")
		_tap(KEY_J)
		await _frames(8)
		_expect(hero.action==&"air_cut" and hero.air_contact,"起跳后空斩命中同一敌人")
	await _room()
	var shield = party[4]
	var rear = party[1]
	shield.position = hero.position+Vector2(148,0)
	shield.set_physics_process(true)
	rear.position = shield.position+Vector2(23,0)
	var blocks: Array[bool] = []
	var hp_before: int = route.hp
	shield.shield_contact.connect(func(broken): blocks.append(broken))
	await _charge(1)
	await _frames(10)
	_expect(shield.guard_left>0,"正面盾卫看见远处肩撞会架盾")
	await _frames(44)
	_expect(blocks==[false] and shield.hp==500 and rear.hp==500 and route.hp<hp_before,"盾卫截断肩撞后近身反击，后排安全")
	shield.set_physics_process(false)
	await _frames(55)
	_tap(KEY_2)
	await _frames(3)
	_expect(hero.action==&"scoop","破军冷却中原地 2 仍可捞斩")
	await _room()
	var cover = get_nodes_in_group("dungeon_cover")[0]
	cover.position = hero.position+Vector2(90,0)
	cover.hp = 100
	rear = party[0]
	rear.position = cover.position+Vector2(38,0)
	await _charge(1)
	await _frames(60)
	_expect(cover.hp<100 and cover.hp>0 and rear.hp==500 and hero.position.x<cover.position.x,"撞到木栅只伤掩体，无法越栅挑空")
	await _room(true)
	var boss = party.filter(func(mob): return mob.boss).front()
	boss.position = hero.position+Vector2(107,0)
	await _charge(1)
	for i in 55:
		await physics_frame
		if hero.action==&"charge_rise" and hero.last_frame>=4: break
	_expect(boss.hp<500 and not boss.airborne and not hero.air_contact,"霸体首领受伤但保持脚点，不授予浮空取消")
	_tap(KEY_SPACE)
	await _frames(3)
	_expect(hero.action==&"charge_rise","打中霸体仍走升龙收招")
	for side in [-1,1]:
		await _room()
		var direction := KEY_D if side==1 else KEY_A
		hero.facing = -side
		_tap(direction)
		_tap(direction)
		_tap(KEY_Z)
		await _frames(3)
		_expect(hero.action==&"charge" and hero.facing==side and hero.using_command,"双击方向再按 Z 向最后输入侧施放破军")
		await _frames(70)
		_key(KEY_SHIFT,true)
		_key(direction,true)
		_tap(KEY_2)
		await _frames(3)
		_expect(hero.action==&"run" and hero.cooldown_left(&"charge")>0,"指令后切到疾跑快捷键仍受同一冷却限制")
	await _heavy_followups()
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[RISING CHARGE] failures=",failures)
	quit(1 if failures else 0)

func _heavy_followups() -> void:
	route.records.set_value("weapons","cinder",1)
	for mode in ["right","left","empty","short","boss","scout","wall","jump","pause","interrupted"]:
		await _room(mode=="boss")
		route.equip_weapon(0 if mode=="short" else 2)
		var side := -1 if mode=="left" else 1
		var victim = party.filter(func(body): return body.boss).front() if mode=="boss" else party[0]
		if mode!="empty": victim.position = hero.position+Vector2(side*88,0)
		victim.face = -side
		var hits: Array[int] = []
		var landings: Array[Vector2] = []
		victim.struck.connect(func(damage: int): hits.append(damage))
		victim.driven_landing.connect(func(at: Vector2): landings.append(at))
		await _charge(side)
		victim.pace = 9
		victim.set_physics_process(true)
		for i in 75:
			await physics_frame
			if hero.action==&"charge_rise" and hero.last_frame>=3: break
		var cd: float = hero.cooldown_left(&"charge")
		if mode in ["boss","jump","short"]:
			for i in 10:
				if hero.cut_connected: break
				await physics_frame
		_tap(KEY_SPACE if mode=="jump" else KEY_J)
		if mode=="pause":
			_tap(KEY_M)
			await _frames(2)
			_expect(paused and hero.pending==&"","打开地图清掉提前输入的下劈")
			_tap(KEY_ESCAPE)
			await _frames(50)
			_expect(not paused and landings.is_empty(),"关闭地图后不会自动使出下劈")
			continue
		await _frames(7)
		if mode in ["short","empty","jump"]:
			_expect(hero.action!=&"charge_finish" and (mode!="jump" or hero.action==&"jump"),"短剑、升龙挥空或选择追跳均不触发重剑下劈 "+mode)
			continue
		_expect(hero.action==&"charge_finish" and hero.sprite.animation==&"overhead" and hero.facing==side and hero.cooldown_left(&"charge")<cd,"升龙确认命中后衔接下劈，共用一次破军冷却 "+mode)
		if mode=="interrupted":
			_expect(current_scene._hurt(hero.position.x-side*35,true,true) and hero.action==&"down","举剑阶段尚可被重击抢断")
			await _frames(35)
			_expect(landings.is_empty() and hits.size()==2,"被抢断后不补发下劈")
			continue
		if mode=="wall":
			get_nodes_in_group("dungeon_cover")[0].position = hero.position.lerp(victim.position,0.5)
		if mode=="right":
			party[3].position = victim.position+Vector2(0,30)
			for i in 15:
				if hero.last_frame>=2: break
				await physics_frame
			_expect(current_scene._hurt(hero.position.x-35,true,true) and hero.action==&"charge_finish","重剑下落阶段以霸体承伤，劈砍继续")
		var scout = party[1]
		if mode=="scout":
			scout.position = hero.position+Vector2(100,21)
			scout.pace = 3
			scout.dodge_rest = 0
			scout.set_physics_process(true)
		await _frames(37)
		if mode=="wall":
			_expect(hits.size()==2 and landings.is_empty(),"掩体切入后末刀不能隔墙砸敌")
		elif mode=="boss":
			_expect(hits.size()==3 and not victim.airborne and landings.is_empty(),"霸体首领吃下三次刀伤，保持站立")
		else:
			_expect(landings.size()==1 and hits.size()==4,"同一普通敌人只结算肩撞、升龙、下劈和一次坠地伤害 "+mode)
			if mode=="right": _expect(party[3].hp==492,"刀线外相邻敌人只受到一次坠地震击")
			if mode=="scout": _expect(scout.dodge_rest>0 and scout.hp==500,"侧翼敌人看到举剑后撤出刀线")
