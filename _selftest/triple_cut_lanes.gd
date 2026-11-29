extends "res://_selftest/earth_wave.gd"

func _setup(with_boss := false) -> void:
	await _room(with_boss)
	for cover in get_nodes_in_group("dungeon_cover"):
		cover.position = hero.floor_bounds.end+Vector2(150,150)
	hero.position = hero.floor_bounds.get_center()
	await _frames(2)

func _command(side: int) -> void:
	_tap(KEY_W)
	_tap(KEY_D if side == 1 else KEY_A)
	_tap(KEY_Z)
	await _frames(2)
	_expect(hero.action == &"triple_cut" and hero.facing == side,"指令发动三段斩")

func _next_stroke(stage: int) -> void:
	_tap(KEY_Z)
	for i in 60:
		await physics_frame
		if hero.rush_cut_stage == stage: break
	_expect(hero.action == &"triple_cut" and hero.rush_cut_stage == stage,"进入第 %d 刀" % (stage+1))

func _pillar_slide(side: int,depth: int) -> void:
	await _setup()
	var pillar := preload("res://world/dungeon_cover.gd").new()
	pillar.barricade = false
	pillar.position = hero.position+Vector2(57*side,0)
	current_scene.add_child(pillar)
	await _frames(2)
	await _command(side)
	await _frames(8)
	var before: Vector2 = hero.position
	_expect((pillar.position.x-before.x)*side >= pillar.HALF.x+17 and absf(before.y-pillar.position.y)<1,"直冲石柱停在柱前")
	var key := KEY_S if depth == 1 else KEY_W
	_key(key,true)
	await _next_stroke(1)
	_key(key,false)
	var penetrated := false
	for i in 22:
		await physics_frame
		if absf(hero.position.y-pillar.position.y) < pillar.HALF.y and absf(hero.position.x-pillar.position.x) < pillar.HALF.x:
			penetrated = true
	_expect(not penetrated and (hero.position.y-before.y)*depth>18,"贴柱斜斩沿边缘换线")
	await _next_stroke(2)
	await _frames(15)
	_expect((hero.position.x-pillar.position.x)*side>0,"绕过柱角后末刀恢复突进")

func _grab(side: int,wave: bool,mode: String) -> void:
	await _setup(mode=="armor")
	var target = party.filter(func(m): return m.boss).front() if mode=="armor" else party[0]
	await _command(side)
	await _next_stroke(1)
	await _next_stroke(2)
	if mode!="miss":
		target.position = hero.position+Vector2(96*side,0)
		target.set_physics_process(true)
	var hp: int = target.hp
	for i in 24:
		await physics_frame
		if hero.last_frame>=hero.TRIPLE_CONTACT[2]: break
	_expect(hero.air_contact==(mode=="hit") and (target.hp<hp)==(mode!="miss"),"末刀区分挑空、霸体和挥空 "+mode)
	if wave:
		_key(KEY_H,true)
		_tap(KEY_Z)
	else:
		_key(KEY_F,true)
	var caught := false
	var skill: StringName = &"wave_grab" if wave else &"soul_hand"
	for i in 40:
		await physics_frame
		caught = caught or (hero.action==skill and target.pull_active and (hero.wave_victim==target if wave else hero.absorb_target==target))
	_key(KEY_H,false)
	_key(KEY_F,false)
	_expect(caught==(mode=="hit") and (hero.cooldown_left(skill)>0)==caught,"%s 接住原目标或保留冷却 %s" % [skill,mode])

func _sidestep(mode: String) -> void:
	await _setup()
	var scout = party.filter(func(m): return m.flanker).front()
	var friends := party.filter(func(m): return m!=scout)
	await _command(1)
	for i in 15:
		await physics_frame
		if hero.last_frame>=hero.TRIPLE_CONTACT[0]: break
	scout.position = hero.position+Vector2(138,18)
	if mode!="free": friends[0].position = scout.position+Vector2(2,27)
	if mode=="both": friends[1].position = scout.position-Vector2(2,28)
	var at: Vector2 = scout.position
	scout.set_physics_process(true)
	await _frames(4)
	if mode=="both":
		_expect(scout.dodge_rest==0,"两侧有人时不穿过同伴")
	else:
		var side := 1 if mode=="free" else -1
		_expect(scout.dodge_left>0 and (scout.position.y-at.y)*side>0,"斥候实际沿空闲侧线闪避 "+mode)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("triple_lanes_%d.cfg"%OS.get_process_id())
	route.difficulty = 3
	await _pillar_slide(1,-1)
	await _pillar_slide(-1,1)
	for wave in [false,true]:
		for mode in ["hit","armor","miss"]:
			await _grab(-1 if wave else 1,wave,mode)
	for mode in ["free","blocked","both"]:
		await _sidestep(mode)
	unload_current_scene()
	await process_frame
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	OS.delay_msec(300)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[TRIPLE CUT LANES] failures=",failures)
	quit(1 if failures else 0)
