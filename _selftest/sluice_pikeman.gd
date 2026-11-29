extends "res://_selftest/journey_route.gd"

var field
var gate
var hero
var pike
var ally

func frames(n: int) -> void:
	for i in n: await physics_frame

func setup() -> void:
	for key in held.keys(): _key(key,false)
	route.room=1
	route.hp=route.MAX_HP
	change_scene_to_file(route.DUNGEONS[2].scene)
	await scene_changed
	field=current_scene
	hero=field.player
	gate=field.sluice
	var party:=get_nodes_in_group("fighter_targets")
	pike=party[5]
	ally=party[0]
	for mob in party:
		if mob!=pike:
			mob.position=hero.floor_bounds.end-Vector2(18,14)
			mob.set_physics_process(false)
	pike.position=gate.position+Vector2(gate.direction*(gate.RADIUS.x+17),0)
	pike.pace=0
	hero.position=gate.position
	hero.facing=-gate.direction
	field.grace=0

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_pike_%d.cfg"%OS.get_process_id())
	for mode in ["hit","brace","jump","step","parry","ally","wall","interrupt","pause"]:
		await setup()
		var start: Vector2=hero.position
		if mode=="wall": get_nodes_in_group("dungeon_cover")[1].position=pike.position+Vector2(49,0)
		if mode=="ally": ally.position=pike.position+Vector2(49,0)
		await frames(42)
		_expect(not pike.intercepting and pike.title=="持叉守闸兵" and field.living==6,"闸水尚静 "+mode)
		gate.turn_wheel()
		for i in 65:
			await physics_frame
			if pike.intercepting: break
		if mode in ["wall","ally"]:
			_expect(not pike.intercepting and pike.pace<=0,"障碍或同伴挡道时收枪 "+mode)
			continue
		_expect(pike.intercepting and pike.tell_text()=="截流刺" and not pike.melee_reaches(start,0),"提前锁定可随水而至的目标 "+mode)
		match mode:
			"brace": _key(KEY_H,true)
			"jump": _tap(KEY_SPACE)
			"step": _key(KEY_S,true)
			"parry":
				hero.facing=gate.direction
				while pike.telegraph>0.12: await physics_frame
				_key(KEY_H,true)
			"interrupt": pike.receive_weapon_hit(12,1,0,hero.position.x)
			"pause":
				_tap(KEY_M)
				await frames(2)
				var t: float=pike.telegraph
				await frames(15)
				_expect(paused and is_equal_approx(t,pike.telegraph),"地图暂停同时冻结水闸和刺击")
				_tap(KEY_ESCAPE)
		await frames(33 if mode!="parry" else 12)
		if mode in ["hit","pause"]:
			_expect(route.hp==route.MAX_HP-route.DUNGEONS[2].damage and not pike.intercepting,"顺水入枪仅受一次伤害 "+mode)
		elif mode=="interrupt":
			_expect(pike.hp<pike.max_hp and not pike.intercepting and route.hp==route.MAX_HP,"打断准备取消截流刺")
		else:
			_expect(pike.opening_left>0 and route.hp==route.MAX_HP,"反制产生可追击破绽 "+mode)
			if mode=="brace": _expect(hero.position.distance_to(start)<1,"面朝上游举盾留在枪尖外")
			if mode=="parry": _expect(route.perfect_guards>0,"面朝持叉兵可精准招架")
	for key in held.keys(): _key(key,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[SLUICE PIKE] failures=",failures)
	quit(1 if failures else 0)
