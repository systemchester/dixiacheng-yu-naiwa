extends "res://_selftest/journey_route.gd"

var hero
var party: Array[Node]
var shield
var front
var rear
var cover

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup(room := 0) -> void:
	for key in held.keys(): _key(key,false)
	route.room = room
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	party = get_nodes_in_group("fighter_targets")
	for body in party:
		body.set_physics_process(false)
		body.position = body.bounds.end-Vector2(20,20)
		body.hp = 300
		body.pace = 10
		if body.has_signal("shield_contact"): shield = body
	front = party[0]
	rear = party[1]
	cover = get_nodes_in_group("dungeon_cover")[0]
	hero.position = hero.floor_bounds.position+Vector2(115,70)
	hero.facing = 1

func _hook() -> void:
	_key(KEY_H,true)
	_tap(KEY_Z)
	_key(KEY_H,false)
	for i in 36:
		await physics_frame
		if hero.action==&"wave_grab" and hero.last_frame>=2: break

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("wave_ring_%d.cfg"%OS.get_process_id())
	await _setup(route.DUNGEONS[0].boss_room)
	var boss = party.filter(func(mob): return mob.boss).front()
	boss.position = hero.position+Vector2(43,15)
	front.position = hero.position+Vector2(55,0)
	await _hook()
	_expect(hero.wave_victim==null and not hero._has_armor() and front.hp==300 and not front.pull_active,"霸体首领挡住探剑，不能越过它捞后排")

	await _setup()
	shield.position = hero.position+Vector2(40,0)
	shield.face = -1
	shield.guard_left = 0.9
	rear.position = hero.position+Vector2(67,0)
	var blocks: Array[bool] = []
	shield.shield_contact.connect(func(broken): blocks.append(broken))
	await _hook()
	_expect(hero.wave_victim==shield and blocks==[true] and shield.guard_left==0 and rear.hp==300,"捞斩先挑开正面盾牌，只锁住前排盾卫")

	await _setup()
	hero.position = cover.position-Vector2(77,0)
	front.position = cover.position-Vector2(27,0)
	rear.position = cover.position+Vector2(28,0)
	cover.hp = 5
	await _hook()
	for i in 30:
		await physics_frame
		if hero.last_frame>=4: break
	_expect(hero.wave_victim==front and cover.hp<=0 and rear.hp==300,"首圈先被木栅挡住，同一圈砍碎木栅也不会穿栅伤人")
	for i in 24:
		await physics_frame
		if hero.last_frame>=6: break
	_expect(rear.hp==295,"第二圈才穿过新缺口击中后排")

	await _setup()
	front.position = hero.position+Vector2(50,0)
	rear.position = front.position+Vector2(18,0)
	rear.airborne = true
	rear.air_elevation = 170
	var corner = party[3]
	corner.position = front.position+Vector2(52,32)
	var near = party[2]
	near.position = front.position+Vector2(76,0)
	near.pull_x = -28
	await _hook()
	await _frames(65)
	_expect(rear.hp==300 and corner.hp==300 and near.hp==273,"刀环按实际高度、椭圆纵深和被拉后的脚点命中")

	await _setup(route.DUNGEONS[0].boss_room)
	cover = get_nodes_in_group("dungeon_cover").filter(func(c): return "barricade" in c and not c.barricade).front()
	hero.position = cover.position-Vector2(77,0)
	front.position = cover.position-Vector2(27,0)
	rear.position = cover.position+Vector2(28,0)
	await _hook()
	await _frames(65)
	_expect(not cover.barricade and rear.hp==300 and front.hp<300,"石柱挡住全部三圈，柱后敌人没有受到波轮伤害")

	await _setup()
	front.position = hero.position+Vector2(70,0)
	await _hook()
	var hp_before: int = front.hp
	cover.position = hero.position+Vector2(35,0)
	await _frames(3)
	_expect(hero.wave_victim==null and not front.pull_active and current_scene._hurt(hero.position.x+40,true,false),"活动掩体切入后解除抓取，随即能被击倒")
	await _frames(55)
	_expect(front.hp==hp_before and not front.thrown_body,"抓取被隔断后不会继续隔墙切割或抛投")

	for side in [-1,1]:
		await _setup()
		hero.facing = side
		front.position = hero.position+Vector2(47*side,0)
		rear.position = hero.position-Vector2(24*side,0)
		await _hook()
		front.set_physics_process(true)
		var clashes: Array[Node] = []
		front.throw_clash.connect(func(body,_amount,_impact): clashes.append(body))
		_tap(KEY_A if side==1 else KEY_D)
		_expect(hero.wave_throw_side==-side and hero.facing==side,"抓稳后点按反向预选抛向，波轮阶段不提前转身")
		await _frames(80)
		_expect(hero.facing==-side and clashes==[rear] and rear.hp==288,"收招反抛能把身前敌人撞向背后的追兵，左右镜像成立")

	for held_at_start in [true,false]:
		await _setup()
		front.position = hero.position+Vector2(47,0)
		if held_at_start:
			_tap(KEY_Z)
			for i in 30:
				await physics_frame
				if hero.air_contact: break
			_key(KEY_A,true)
		_key(KEY_H,true)
		_tap(KEY_Z)
		_key(KEY_H,false)
		await _frames(2)
		_expect(hero.action==&"wave_grab" and hero.wave_victim==null,"探剑起手尚未锁住敌人")
		if held_at_start: _key(KEY_A,false)
		else: _tap(KEY_A)
		for i in 24:
			await physics_frame
			if hero.wave_victim==front: break
		_expect(hero.wave_victim==front and hero.wave_throw_side==-1 and hero.facing==1,"起手前按住或探剑时轻点反向，抓稳后都保留抛向")
		if held_at_start: _tap(KEY_D)
		for i in 60:
			await physics_frame
			if hero.throw_released: break
		var expected_side := 1 if held_at_start else -1
		_expect(front.thrown_body and signf(front.knockback_speed)==expected_side,"末段按最后一次选择抛出，方向预选不会改变抓取目标")

	for reverse in [false,true]:
		await _setup()
		front.position = hero.position+Vector2(47,0)
		rear.position = hero.position-Vector2(24,0)
		shield.position = hero.position+Vector2(121,39)
		await _hook()
		front.set_physics_process(true)
		shield.set_physics_process(true)
		if reverse: _tap(KEY_A)
		var impacts: Array[int] = []
		front.throw_clash.connect(func(_body,_damage,impact): impacts.append(impact))
		for i in 48:
			await physics_frame
			if shield.guard_left>0: break
		_expect(hero.wave_victim==front and shield.face==-1 and absf(shield.position.y-front.position.y)<=12,"盾卫看到波轮后赶到前方架盾，不提前获知反抛输入")
		await _frames(70)
		if reverse:
			_expect(impacts==[front.ChargeImpact.BODY] and rear.hp==288,"选择反抛绕过正面盾阵，飞行身体撞中背后目标")
		else:
			_expect(impacts==[front.ChargeImpact.BRACED] and shield.hp==300 and rear.hp==300,"正抛被赶到路线上的高举盾牌拦下")

	await _setup()
	front.position = hero.position+Vector2(40,0)
	await _hook()
	front.receive_hit(500,1,0,false)
	_expect(not hero._wave_holds_target() and current_scene._hurt(hero.position.x-24,true,true),"目标死亡的同一帧即可被背后重击打倒")
	await _frames(2)
	_expect(hero.wave_victim==null and not is_instance_valid(hero.wave_arc),"死亡目标不会留下波轮或后续抛投")
	await _grab_protection()
	unload_current_scene()
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[WAVE RING] failures=",failures)
	quit(1 if failures else 0)

func _grab_protection() -> void:
	await _setup()
	_key(KEY_H,true)
	_tap(KEY_Z)
	_key(KEY_H,false)
	await _frames(3)
	_expect(hero.action==&"wave_grab" and not hero._wave_holds_target() and current_scene._hurt(hero.position.x-45,true,true),"探剑起手尚未抓住时可以被击倒")

	await _setup()
	rear.position = hero.position+Vector2(48,0)
	var footman = current_scene._spawn(rear.position+Vector2(1,31),8,false)
	footman.hp = 300
	footman.set_physics_process(false)
	await _hook()
	var mage = party.filter(func(body): return body.caster).front()
	mage.position = hero.position-Vector2(59,0)
	mage.aim = Vector2.RIGHT
	current_scene._swing(false,mage)
	var contacts: Array[float] = []
	for bolt in current_scene.get_node("Actors").get_children():
		if bolt.get_script()==current_scene.BOLT:
			bolt.touched.connect(func(x: float): contacts.append(x))
	var hp: int = route.hp
	var hits: int = route.hits_taken
	footman.pace = 0
	footman.set_physics_process(true)
	await _frames(16)
	_expect(contacts.size()==1 and contacts[0]<hero.global_position.x and route.hp==hp and route.hits_taken==hits and current_scene.grace<=0 and hero.wave_victim==rear,"实际飞弹从身后抵达，抓取期间免伤且维持刀环")
	_expect(footman.hp==300 and footman.position.y>rear.position.y+36 and footman.telegraph==0,"临近刀环边缘的步兵向外撤出，避开两次切割")
	for i in 24:
		await physics_frame
		if not hero._wave_holds_target(): break
	_expect(hero.action==&"wave_grab" and hero.wave_victim==null and current_scene._hurt(hero.position.x-45,true,true) and route.hp<hp,"抛出后仍在收刀动画，背后追击立即恢复伤害")
