extends "res://_selftest/earth_wave.gd"

func _sample(mode: String) -> void:
	await _room(mode=="boss")
	var body = party[0]
	if mode=="boss": body = party.filter(func(enemy): return enemy.boss).front()
	var side := -1 if mode=="left" else 1
	hero.position = hero.floor_bounds.get_center()
	hero.facing = side
	body.position = hero.position+Vector2(side*55,0)
	body.max_hp = 500
	body.speed = 0
	var covers := get_nodes_in_group("dungeon_cover")
	var wall = covers[1]
	for cover in covers: cover.position = hero.floor_bounds.position+Vector2(10,10)
	wall.position = hero.position+Vector2(side*(104 if mode=="boss" else 121),0)
	wall.barricade = mode=="fence"
	wall.hp=300
	var hits: Array[int] = []
	var impacts: Array[int] = []
	body.struck.connect(func(amount): hits.append(amount))
	body.slammed.connect(func(_dir,amount): impacts.append(amount))
	body.set_physics_process(true)
	if mode=="boss": body.expose_opening()
	if mode=="wave":
		_key(KEY_H,true)
		_tap(KEY_Z)
		_key(KEY_H,false)
	else: _key(KEY_F,true)
	for i in 30:
		await physics_frame
		if hero.has_grab_protection(): break
	if not _expect(hero.has_grab_protection(),"近身实按抓住目标 "+mode): return
	await _frames(6)
	_key(KEY_F,false)
	for i in 45:
		await physics_frame
		if hero.throw_released: break
	if mode=="lethal": body.hp=5
	var origin: float = body.position.x
	if mode=="bystander":
		var bystander = party[2]
		bystander.position = body.position+Vector2(side*(body.RUSH_BODY.x+4),0)
		var hp_before: int = bystander.hp
		await _frames(18)
		_expect(bystander.hp==hp_before-12 and impacts.is_empty() and not hero.can_chase_wall_throw(),"先撞同伴时由身体拦截，石柱不会隔人触发")
		return
	if mode=="weak":
		var stopping_distance: float = body.knockback_speed**2/(2*body.KNOCKBACK_DECEL)
		wall.position.x = origin+side*(wall.HALF.x+12+stopping_distance-4)
	for i in 35:
		await physics_frame
		if not impacts.is_empty(): break
	_expect(impacts==[5 if mode=="lethal" else 8],"柱面或栅栏结算一次实际剩余血量 "+mode)
	if mode in ["fence","boss","lethal","weak"]:
		_expect(not hero.can_chase_wall_throw() and is_zero_approx(body.knockback_speed),"障碍和冲击条件限制弹起 "+mode)
		return
	_expect(hero.can_chase_wall_throw() and body.knockback_speed*side<0 and body.air_speed>0,"碰撞后真实反向弹起 "+mode)
	_expect(current_scene.hud.popups.any(func(p): return p.text=="撞柱反弹 8"),"按实际碰撞伤害提示反弹")
	var edge: float = wall.position.x-side*(wall.HALF.x+12)
	_expect(absf(body.position.x-edge)<1 and (edge-origin)*side>=0,"碰撞停在迎面一侧")
	if mode=="wave":
		_tap(KEY_Z)
	else: _tap(KEY_J)
	var prior := hits.size()
	await _frames(2)
	_expect(hero.action==(&"rise" if mode=="wave" else &"slash_1"),"撞柱确认后提前追击 "+mode)
	for i in 30:
		await physics_frame
		if hits.size()>prior: break
	_expect(hits.size()==prior+1 and (edge-body.position.x)*side>2 and impacts.size()==1,"追击实际命中弹回的敌人")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("wall_throw_%d.cfg"%OS.get_process_id())
	route.difficulty=3
	for mode in ["hand","left","wave","fence","weak","lethal","boss","bystander"]:
		await _sample(mode)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[WALL THROW] failures=",failures)
	quit(1 if failures else 0)
