extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")
var hero
var scout
var other
var hud

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _setup() -> void:
	route.start(0,3)
	await _scene(route.DUNGEONS[0].scene)
	hero = current_scene.player
	hud = current_scene.hud
	var party := get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position = mob.bounds.end-Vector2(15,15)
	scout = party[1]
	other = party[0]
	hero.position = Vector2(182,385)
	hero.facing = 1
	scout.position = hero.position+Vector2(77,0)
	scout.face = -1
	scout.pace = 6
	scout.set_physics_process(true)

func _launch() -> void:
	_tap(KEY_Z)
	for i in 45:
		await physics_frame
		if scout.flip == scout.Flip.WINDUP: break
	_expect(scout.tell_text()=="准备侧翻" and route.aerial_hits==0,"Z 上挑只算起手，伏击手亮出侧翻落点")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records.set_value("difficulty",route.DUNGEONS[0].scene,3)
	route.records_path = OS.get_temp_dir().path_join("dnf_air_read_%d.cfg"%OS.get_process_id())
	await _setup()
	await _launch()
	var origin: Vector2 = scout.position
	var mark: Vector2 = scout.landing
	_key(KEY_S,true)
	for i in 90:
		await physics_frame
		if not scout.airborne: break
	_key(KEY_S,false)
	_expect(absf(mark.y-origin.y)>30 and scout.position.distance_to(mark)<1 and scout.flip==scout.Flip.NONE,"停刀时怪物侧翻并准确落在已显示的圈内")

	await _setup()
	await _launch()
	var stop: Vector2 = scout.position
	var intercepted: Array[bool] = []
	scout.flip_interrupted.connect(func(): intercepted.append(true))
	_tap(KEY_SPACE)
	for i in 45:
		await physics_frame
		if hero.action == &"jump": break
	await _frames(4)
	_tap(KEY_J)
	for i in 45:
		await physics_frame
		if not intercepted.is_empty(): break
	_expect(intercepted==[true] and scout.flip==scout.Flip.NONE and scout.flip_rest>0 and scout.position.distance_to(stop)<12,"上挑接C和 J，实际空斩能在侧翻前截落")
	_expect(route.aerial_hits==1 and hud.combo==2 and hud.popups.any(func(p): return "浮空" in p.text),"只给第二刀浮空奖励，伤害数字显示对应技巧")

	await _setup()
	scout.set_physics_process(false)
	other.position = scout.position+Vector2(8,3)
	other.face = -1
	scout.airborne = true
	scout.air_elevation = 49
	_tap(KEY_J)
	await _frames(12)
	var labels: Array = hud.popups.map(func(p): return p.text)
	_expect(labels.has("13 浮空") and labels.has("12") and route.aerial_hits==1,"同一刀扫到浮空与地面两个目标，各用实际伤害和技巧标注")
	other.position = other.bounds.end-Vector2(12,12)
	scout.air_elevation = 145
	var original: Vector2 = scout.position
	var count := Combat.strike(self,hero.position,1,140,0,10)
	_expect(count==0 and route.aerial_hits==1,"地面刀够不到过高目标")
	scout.position = hero.position+Vector2(225,0)
	scout.pull_x = -142
	count = Combat.strike(self,hero.position,1,105,85,10)
	_expect(count==1 and route.aerial_hits==2,"跳刀按被拉拽后的实际横向位置和高度命中")
	scout.pull_x = 0
	scout.position = original
	route.finish(true)
	await _scene(route.RESULT)
	_expect(route.aerial_hits==2,"通关结算保留本次浮空追击数")
	route.start(0)
	await scene_changed
	_expect(route.aerial_hits==0,"再战清零浮空追击数")
	unload_current_scene()
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[AERIAL READ] failures=",failures)
	quit(1 if failures else 0)
