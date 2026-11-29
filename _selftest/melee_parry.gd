extends "res://_selftest/journey_route.gd"

var foe
var hero
var partner

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _encounter(left: bool) -> void:
	for k in held.keys(): _key(k,false)
	route.hp=route.MAX_HP
	route.room=0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero=current_scene.player
	var party:=get_nodes_in_group("fighter_targets")
	foe=party[1]
	partner=party[4]
	for mob in party:
		mob.set_physics_process(false)
		mob.position=Vector2(841,329)
	foe.position=Vector2(432,352)
	hero.position=foe.position+Vector2(-55 if left else 55,0)
	hero.facing=1 if left else -1
	foe.pace=0
	foe.set_physics_process(true)
	await _frames(2)
	_expect(foe.telegraph>0.4 and foe.ordinary_swing(),"怪物自行向玩家起手挥击")

func _riposte(mode: String) -> void:
	await _encounter(mode != "leftward")
	foe.hp = 250
	foe.max_hp = 250
	while foe.telegraph > 0.13: await physics_frame
	_key(KEY_H,true)
	for i in 20:
		await physics_frame
		if hero.can_riposte(): break
	if not _expect(hero.can_riposte(),"近战精准招架点亮反刺"): return
	if mode == "expired":
		await _frames(33)
		_expect(not hero.can_riposte() and foe.opening_left>0,"反刺机会结束后仍可用普通技能命中剩余破绽")
		_tap(KEY_J)
		await _frames(2)
		_expect(hero.action==&"slash_1","迟按 J 回到普通攻击")
		return
	if mode == "defeated":
		foe.receive_hit(500,hero.facing,0,false)
		_expect(not hero.can_riposte(),"被招架者倒下后不能把反刺机会转给别的怪")
		return
	if mode == "close": hero.position.x = foe.position.x-hero.facing*5
	if mode == "blind":
		partner.position = foe.position+Vector2(0,56)
		var pillar = get_nodes_in_group("dungeon_cover")[1]
		pillar.position = (partner.position+foe.position)*0.5
		_expect(partner._rescue_target()==null,"盾卫看不到柱后同伴失衡时不会提前补位")
		pillar.position += Vector2(95,0)
		_expect(partner._rescue_target()==foe,"视线畅通时能发现刚失衡的同伴")
		return
	if mode == "escort":
		partner.position = foe.position+Vector2(foe.face*38,24)
		partner.set_physics_process(true)
		for i in 24:
			await physics_frame
			if partner.is_covering_escort(): break
		_expect(partner.is_covering_escort() and hero.can_riposte(),"附近盾卫赶来掩护刚被招架的健康同伴")
	var x: float = hero.position.x
	var cuts: Array[int] = []
	foe.struck.connect(func(amount): cuts.append(amount))
	_tap(KEY_J)
	await _frames(2)
	_expect(hero.action==&"thrust" and not hero.can_riposte(),"持 H 点 J 消耗一次反刺机会")
	if mode == "cover": get_nodes_in_group("dungeon_cover")[0].position = (hero.position+foe.position)*0.5
	for i in 22:
		await physics_frame
		if hero.last_frame>=4: break
	if mode in ["cover","escort"]:
		_expect(cuts.is_empty() and not hero.cut_connected and foe.opening_left>0,"掩体或盾牌挡住反刺，同伴保留破绽 "+mode)
		_tap(KEY_F)
		await _frames(2)
		_expect(hero.action==&"thrust" and hero.cooldown_left(&"soul_hand")==0,"刀被挡住时不能强制接抓取")
		return
	_expect(cuts==[roundi(hero._damage(19,&"thrust")*1.35)] and hero.cut_connected and foe.opening_left==0,"前刺命中一次，按实际伤害结算破绽")
	if mode=="close":
		_expect(is_equal_approx(hero.position.x,x),"贴身反刺不越过对手")
	else:
		_expect((hero.position.x-x)*hero.facing>8,"反刺沿当前朝向踏步")
	if mode=="wave":
		_tap(KEY_Z)
		await _frames(15)
		_expect(hero.action==&"wave_grab" and hero.wave_victim==foe,"保持 H 不松，J 反刺命中后点 Z 抓起同一名敌人")
		return
	_key(KEY_H,false)
	if mode=="leftward":
		_tap(KEY_F)
		await _frames(19)
		_expect(hero.action==&"soul_hand" and (foe.thrown_body or foe.airborne),"反刺命中可接 F 抛出刚刚失衡的敌人")
	else:
		_tap(KEY_J)
		await _frames(2)
		_expect(hero.action==&"slash_1","命中后点 J 提前进入本套普攻")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_melee_parry_%d.cfg"%OS.get_process_id())
	for mode in ["left","right","early","wrong","behind","cover","two","pause","no_guard"]:
		var guards_before: int = route.perfect_guards
		await _encounter(mode!="right")
		var guarded: Array=[]
		hero.defended.connect(func(): guarded.append(true))
		if mode=="early": _key(KEY_H,true)
		if mode=="two":
			partner.position=foe.position+Vector2(-2,0)
			partner.face=foe.face
			partner.guard_rest=4
			partner.swing_clip=&"attack"
			partner.counter()
			partner.telegraph=foe.telegraph
			partner.set_physics_process(true)
		while foe.telegraph>0.13: await physics_frame
		if mode=="wrong": hero.facing=-hero.facing
		if mode=="behind": hero.position=foe.position-Vector2(foe.face*7,0)
		if mode=="cover": get_nodes_in_group("dungeon_cover")[0].position=foe.position+Vector2(foe.face*28,0)
		if mode not in ["early","no_guard"]: _key(KEY_H,true)
		await _frames(2)
		if mode=="pause":
			_tap(KEY_M)
			var left: float=hero.parry_left
			var winding: float=foe.telegraph
			await _frames(20)
			_expect(paused and left>0 and left==hero.parry_left and winding==foe.telegraph,"地图暂停同时冻结招架窗口和挥刀")
			_tap(KEY_ESCAPE)
		await _frames(9)
		_expect(route.perfect_guards == guards_before+int(mode in ["left","right","two","pause"]),"近战精准招架只计一次 "+mode)
		match mode:
			"early": _expect(guarded.size()==1 and route.hp==route.MAX_HP and foe.opening_left==0,"提前举盾只触发普通格挡")
			"wrong","no_guard": _expect(route.hp==route.MAX_HP-route.DUNGEONS[0].damage and foe.opening_left==0,"背对敌人或未防御时正常受伤："+mode)
			"behind","cover": _expect(route.hp==route.MAX_HP and guarded.is_empty() and foe.opening_left==0 and hero.parry_left>0,"挥空或隔墙不会扣血或白送招架："+mode)
			"two": _expect(guarded.size()==1 and hero.parry_left==0 and route.hp==route.MAX_HP and int(foe.opening_left>0)+int(partner.opening_left>0)==1,"同时两次挥击只招架一刀，另一刀由持续格挡接下")
			_:
				_expect(foe.opening_left>0.75 and hero.parry_left==0 and route.hp==route.MAX_HP and foe.retreat_left==0,"精准招架令对手失衡："+mode)
				var amount: Array=[]
				foe.struck.connect(func(value:int): amount.append(value))
				_key(KEY_H,false)
				_tap(KEY_J)
				await _frames(22)
				_expect(amount.size()==1 and amount[0]==roundi(hero._damage(12)*1.35) and foe.opening_left==0,"J 反斩消耗破绽并获一次额外伤害")
	for mode in ["close","leftward","forward","wave","cover","escort","blind","expired","defeated"]:
		await _riposte(mode)
	for k in held.keys(): _key(k,false)
	change_scene_to_file(route.TRAINING)
	await scene_changed
	hero=current_scene.player
	foe=current_scene.dummy
	hero.position=foe.position-Vector2(61,0)
	hero.facing=1
	for heavy in [false,true]:
		foe.next_heavy=heavy
		_tap(KEY_P)
		await _frames(22)
		_key(KEY_H,true)
		await _frames(10)
		_expect((foe.opening_left>0)==(not heavy) and hero.action==&"guard","修炼场实按 P，轻击可招架、重击可格挡")
		_key(KEY_H,false)
		if not heavy:
			var damage: Array=[]
			foe.struck.connect(func(value:int): damage.append(value))
			_tap(KEY_J)
			await _frames(36)
			_expect(damage==[roundi(hero._damage(12)*1.35)] and foe.opening_left==0,"木桩与副本使用相同 J 反击增伤")
		await _frames(4)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[MELEE PARRY] failures=",failures)
	quit(1 if failures else 0)
