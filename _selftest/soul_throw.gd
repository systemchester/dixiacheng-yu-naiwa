extends "res://_selftest/journey_route.gd"

var hero
var party: Array[Node]
var fence
var shield
var grabbed
var victim

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup(room := 0) -> void:
	for key in held.keys(): _key(key,false)
	route.room = room
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	party = get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(10,9)
		mob.pace = 10
		mob.face = -1
	shield = party[4]
	grabbed = party[1]
	victim = party[3]
	fence = get_nodes_in_group("dungeon_cover")[0]
	hero.position = hero.floor_bounds.position+Vector2(114,50)
	hero.facing = 1

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("soul_throw_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	await _vortex_routes()
	for mode in ["dodge","stay","cooldown","mirror","miss","shield","opening","lethal"]:
		await _repelled_grip(mode)
	await _setup()
	hero.position = fence.position-Vector2(65,0)
	grabbed.position = fence.position+Vector2(42,0)
	var hp: int = grabbed.hp
	_key(KEY_F,true)
	await _frames(26)
	_expect(not is_instance_valid(hero.absorb_target) and not grabbed.pull_active and grabbed.hp==hp and fence.hp<30,"F 被木栅截住，只伤木栅")
	_key(KEY_F,false)
	await _frames(47)
	_key(KEY_E,true)
	await _frames(50)
	_expect(not grabbed.pull_active,"E 无法穿过残栅聚敌")
	_key(KEY_E,false)
	await _frames(48)

	await _setup()
	shield.position = hero.position+Vector2(70,0)
	shield.guard_left = 0.8
	grabbed.position = hero.position+Vector2(112,0)
	hp = grabbed.hp
	_key(KEY_F,true)
	await _frames(23)
	_expect(not is_instance_valid(hero.absorb_target) and not grabbed.pull_active and grabbed.hp==hp,"正面盾牌挡住抓取，后排不会被空抓喷流误伤")

	await _setup()
	shield.position = hero.position+Vector2(174,0)
	shield.set_physics_process(true)
	grabbed.position = hero.position+Vector2(216,0)
	_key(KEY_E,true)
	await _frames(32)
	_expect(shield.guard_left>0 and shield.tell_text()=="架盾抗吸" and not grabbed.pull_active and hero.vortex_targets.is_empty(),"盾卫观察 E 起手，远处架盾护住后排")
	for i in 100:
		await physics_frame
		if grabbed.pull_active: break
	_expect(grabbed.pull_active and shield.pull_active,"继续蓄力可等盾势结束后吸入两敌")
	grabbed.set_physics_process(true)
	var start: Vector2 = grabbed.position
	await _frames(22)
	_expect(grabbed.position.x < start.x-40 and grabbed.pull_x==0,"副本怪物脚点随吸取实际位移")
	_key(KEY_E,false)
	await _frames(30)
	_expect(not grabbed.pull_active and hero.vortex_targets.is_empty() and grabbed.position.x<start.x-25,"松开 E 后结束牵引且怪物留在新位置")

	await _setup()
	party[0].position = hero.position+Vector2(45,36)
	grabbed.position = hero.position+Vector2(88,0)
	victim.position = hero.position+Vector2(123,0)
	var rear_hp: int = victim.hp
	_key(KEY_F,true)
	await _frames(17)
	_expect(hero.absorb_target==grabbed and not party[0].pull_active,"F 从真正命中的敌人中抓最近者，忽略错线的近敌")
	_expect(victim.hp==rear_hp,"起手抓住前排时，后排不受伤也不出血")
	grabbed.set_physics_process(true)
	await _frames(19)
	var contacts: Array[int] = []
	grabbed.throw_clash.connect(func(_ally:Node2D, damage:int, _impact:int): contacts.append(damage))
	hp = victim.hp
	var behind = party[2]
	behind.position = hero.position-Vector2(8,0)
	var behind_hp: int = behind.hp
	var off_lane_hp: int = party[0].hp
	_key(KEY_F,false)
	await _frames(44)
	_expect(contacts==[12] and victim.hp==hp-hero._damage(12,&"soul_hand")-victim.BLEED_DAMAGE-12,"松 F 的喷流和飞出的敌人各命中后排一次")
	_expect(behind.hp==behind_hp and party[0].hp==off_lane_hp,"背后及错线的目标躲过喷流")

	for facing in [-1,1]:
		await _setup()
		grabbed.position = hero.position+Vector2(89,0)
		shield.position = hero.position+Vector2(122,0)
		_key(KEY_F,true)
		await _frames(17)
		grabbed.set_physics_process(true)
		await _frames(18)
		shield.guard_left = 0.8
		shield.face = facing
		hp = shield.hp
		var collisions: Array[int] = []
		grabbed.throw_clash.connect(func(_ally:Node2D, _damage:int, kind:int): collisions.append(kind))
		_key(KEY_F,false)
		await _frames(36)
		if facing == -1:
			_expect(collisions==[shield.ChargeImpact.BRACED] and shield.hp==hp,"从盾面飞来的敌人被挡住，盾卫不受撞击伤害")
		else:
			_expect(collisions==[shield.ChargeImpact.BODY] and shield.hp<hp-12 and shield.guard_left==0,"喷流先击中盾卫背面破防，随后飞出的敌人撞中身体")

	await _setup(1)
	hero.position = fence.position-Vector2(112,0)
	grabbed.position = hero.position+Vector2(70,0)
	_key(KEY_F,true)
	await _frames(17)
	grabbed.set_physics_process(true)
	await _frames(18)
	var impacts: Array[int] = []
	grabbed.slammed.connect(func(_d:int, damage:int): impacts.append(damage))
	_key(KEY_F,false)
	await _frames(44)
	_expect(impacts==[18] and current_scene.broken_cover.has(Vector2i(1,0)),"抛投撞上铁刺木栅，目标受伤且木栅破碎")

	await _setup()
	grabbed.position = hero.position+Vector2(65,0)
	shield.position = hero.position+Vector2(117,40)
	_key(KEY_F,true)
	await _frames(18)
	grabbed.set_physics_process(true)
	shield.set_physics_process(true)
	for i in 46:
		await physics_frame
		if shield.guard_left > 0: break
	_expect(shield.guard_left>0 and absf(shield.position.y-grabbed.position.y)<=12 and shield.face==-hero.facing,"长按抓取给侧面的盾卫时间移到抛投路线上架盾")
	hp = shield.hp
	_key(KEY_F,false)
	await _frames(24)
	_expect(shield.hp==hp,"提前到位的盾卫挡下喷流和抛撞")

	await _setup(route.DUNGEONS[0].boss_room)
	var boss = party.filter(func(mob): return mob.boss).front()
	boss.position = hero.position+Vector2(67,0)
	victim = party.filter(func(mob): return not mob.boss).front()
	victim.position = hero.position+Vector2(113,0)
	hp = victim.hp
	var boss_hp: int = boss.hp
	_key(KEY_F,true)
	await _frames(35)
	_expect(boss.hp<boss_hp and not boss.pull_active and victim.hp==hp,"霸体首领承受起手伤害，阻住抓取和喷流")
	_key(KEY_F,false)
	await _frames(35)
	hero.cooldowns.clear()
	boss.expose_opening()
	_key(KEY_F,true)
	await _frames(25)
	_expect(hero.absorb_target==boss and boss.pull_active and boss.opening_left==0,"先锁住破绽首领，再结算本次破绽伤害")
	_key(KEY_F,false)
	await _frames(4)
	_expect(boss.thrown_body and not boss.pull_active and victim.hp<hp,"松手成功抛出首领，后排承受喷流")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SOUL THROW] failures=",failures)
	quit(1 if failures else 0)

func _repelled_grip(mode: String) -> void:
	await _setup(route.DUNGEONS[0].boss_room)
	route.hp = route.MAX_HP
	var actor = party.filter(func(m): return m.boss).front()
	var side := -1 if mode=="mirror" else 1
	hero.position = hero.floor_bounds.get_center()
	hero.facing = side
	hero.ha_enabled = mode!="mirror"
	actor.position = hero.position+Vector2(64*side,0)
	actor.face = -side
	for cover in get_nodes_in_group("dungeon_cover"): cover.position = hero.floor_bounds.position+Vector2(9,9)
	var points: Array[Vector2] = []
	hero.grip_repelled.connect(func(at): points.append(at))
	var hits: Array[int] = []
	actor.struck.connect(func(damage): hits.append(damage))
	match mode:
		"miss": actor.position.y+=66
		"shield":
			var guard = current_scene._spawn(hero.position+Vector2(side*38,0),4,false)
			guard.set_physics_process(false)
			guard.face = -side
			guard.guard_left = guard.HOLD
		"opening": actor.expose_opening()
		"lethal": actor.hp = 1
		_:
			actor.next_heavy = false
			actor.counter()
			actor.telegraph = 0.25
			actor.set_physics_process(true)
			if mode=="cooldown": hero.cooldowns[&"dodge"]=1.0
	_key(KEY_F,true)
	for i in 25:
		await physics_frame
		if hero.action==&"soul_hand" and hero.last_frame>=2: break
	if mode in ["miss","shield","opening","lethal"]:
		_expect(points.is_empty() and not hero.grip_resisted,"挥空、盾挡、破绽抓取和击杀不误报霸体抵抗 "+mode)
		if mode=="opening": _expect(hero.has_grab_protection() and hero.absorb_target==actor,"首领破绽仍可抓稳")
		return
	_expect(hero.grip_resisted and points.size()==1 and hits.size()==1 and actor.telegraph>0 and not hero.has_grab_protection(),"起手只伤一次，首领继续挥击，玩家未取得抓取保护 "+mode)
	if points.size()==1:
		_expect((points[0].x-hero.position.x)*side>=0 and (actor.position.x-points[0].x)*side>0 and points[0].y<actor.position.y,"反馈落在朝向玩家一侧的身体表面 "+mode)
	if mode!="stay": _tap(KEY_K)
	if mode in ["dodge","mirror"]:
		_expect(hero.action==&"dodge" and not hero.grip_resisted and hero.cooldown_left(&"dodge")>0,"K 立即取消抓取收招并使用正常闪避冷却 "+mode)
	else:
		_expect(hero.action==&"soul_hand","未闪避或闪避冷却时仍需收手 "+mode)
	await _frames(38)
	_expect((route.hp==route.MAX_HP)==(mode in ["dodge","mirror"]),"同一记首领攻击只打中留在原地的玩家 "+mode)
	_expect(not hero.grip_resisted and not actor.pull_active and hits.size()==1,"抵抗不会留下抛投、汲血或延时伤害 "+mode)

func _vortex_routes() -> void:
	await _setup()
	hero.position = hero.floor_bounds.position+Vector2(90,64)
	var upper = party[0]
	var lower = party[3]
	var scout = party[1]
	upper.position = hero.position+Vector2(52,-2)
	lower.position = hero.position+Vector2(122,51)
	scout.position = hero.position+Vector2(145,55)
	for mob in [upper,lower,scout]:
		mob.hp = 500
		mob.set_physics_process(true)
	_tap(KEY_J)
	for i in 32:
		await physics_frame
		if hero.cut_connected: break
	upper.position = hero.position+Vector2(115,-46)
	_key(KEY_E,true)
	for i in 4: await physics_frame
	_expect(hero.action == &"soul_grasp","普攻接触后按 E 可以取消进群吸")
	var scout_escaped := false
	for i in 65:
		await physics_frame
		if scout.dodge_left > 0: scout_escaped = true
	_expect(scout_escaped and not scout.pull_active and absf(scout.position.y-hero.position.y)>hero.SOUL_GRASP_DEPTH,"外围斥候辨认起手后侧闪并从外线绕行")
	_expect(upper.pull_active and lower.pull_active and hero.vortex_targets.size()==2,"上下两排都被吸住，只计实际受控的敌人")
	_expect(absf(upper.position.y-hero.position.y)<5 and absf(lower.position.y-hero.position.y)<5,"持续吸附让两排敌人的脚点进入同一条刀线")
	var upper_hits: Array[int] = []
	var lower_hits: Array[int] = []
	upper.struck.connect(func(d:int): upper_hits.append(d))
	lower.struck.connect(func(d:int): lower_hits.append(d))
	_key(KEY_E,false)
	await _frames(5)
	_expect(hero.last_frame>=6 and upper.pull_active and lower.pull_active and upper_hits.is_empty(),"松键后保持抓取到斩击命中帧")
	for i in 30:
		await physics_frame
		if hero.last_frame>=10: break
	_key(KEY_F,true)
	for i in 32:
		await physics_frame
		if hero.action==&"soul_hand": break
	_expect(upper_hits.size()==1 and lower_hits.size()==1 and hero.vortex_targets.is_empty(),"终结斩对两排各命中一次并解开群体抓取")
	_expect(hero.action==&"soul_hand","斩击命中时可以预输入 F 接单抓")
	await _frames(18)
	_expect(is_instance_valid(hero.absorb_target),"后续抓取实际抓到聚拢的敌人")
	_key(KEY_F,false)

	await _setup()
	lower = party[3]
	lower.position = hero.position+Vector2(112,54)
	lower.speed = 0
	lower.set_physics_process(true)
	var hp: int = lower.hp
	_tap(KEY_E)
	await _frames(65)
	_expect(lower.hp==hp and not lower.pull_active,"点按 E 时侧排来不及被拉齐，能避过斩击")

	await _setup(route.DUNGEONS[0].boss_room)
	var boss = party.filter(func(mob): return mob.boss).front()
	boss.position = hero.position+Vector2(86,8)
	_key(KEY_E,true)
	await _frames(38)
	_expect(not hero.vortex_targets.has(boss) and not boss.pull_active,"霸体首领不占群吸人数")
	boss.expose_opening()
	await _frames(12)
	_expect(hero.vortex_targets.has(boss) and boss.pull_active,"首领暴露破绽后可以被吸住")
	hero._start(&"hurt")
	_expect(hero.vortex_targets.is_empty() and not boss.pull_active,"技能中断立即解除抓取")
	_key(KEY_E,false)
