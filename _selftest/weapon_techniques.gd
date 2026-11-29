extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_techniques_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	route.start(0)
	await _scene(route.DUNGEONS[0].scene)
	var field = current_scene
	var player = field.player
	var targets := get_nodes_in_group("fighter_targets")
	var mob = targets.filter(func(target): return target.flanker).front()
	for other in targets:
		if other != mob:
			other.position = Vector2(860,328)
			other.set_physics_process(false)
	# Cross an open lane here. The thorn-patch speed penalty has its own encounter test.
	mob.position = Vector2(455,322)
	mob.pace = 0.0
	player.position = mob.position - Vector2(24,0)
	await _frames(2)
	_expect(mob.telegraph > 0.0 and mob.face == -1,"近战怪自行朝玩家蓄力")
	_key(KEY_SHIFT,true)
	_key(KEY_D,true)
	await _frames(10)
	_key(KEY_SHIFT,false)
	_key(KEY_D,false)
	_key(KEY_A,true)
	await _frames(1)
	_key(KEY_A,false)
	_expect((player.position.x-mob.position.x)*mob.face < -12 and player.facing == -1,"真实方向键绕到正在蓄力的怪物背后并转身")
	_tap(KEY_J)
	for i in 40:
		if route.counter_hits: break
		await physics_frame
	_expect(field.hud.damage_total == 17 and mob.hp == mob.max_hp-17-mob.BLEED_DAMAGE,"12 点普攻同时触发破招背击，刀伤取整为 17")
	_expect(route.counter_hits == 1 and route.back_hits == 1 and mob.telegraph == 0.0,"一刀各记录一次且打断攻击")
	_expect(route.technique_points()==6 and field.hud.popups.any(func(p): return p.text=="技巧评分 +6"),"首次同刀破招背击获得两项评分")
	_expect(field.hud.technique_flags == 3 and field.hud.combo == 1,"双条件只计一段连击")
	_tap(KEY_M)
	var remaining: float = field.hud.technique_time
	await _frames(5)
	_expect(field.hud.technique_time == remaining,"打开地图冻结提示时长")
	_tap(KEY_M)
	mob.set_physics_process(false)
	mob.max_hp = 500
	mob.hp = 500
	mob.face = 1
	var amounts: Array[int] = []
	mob.struck.connect(func(value: int): amounts.append(value))
	var center: Vector2 = mob.position
	Combat.strike(self,center+Vector2(50,0),-1,90,0,20)
	Combat.strike(self,center-Vector2(50,0),1,90,0,20)
	Combat.strike(self,center-Vector2(4,0),1,90,0,20)
	mob.rush_left = 0.3
	Combat.strike(self,center+Vector2(50,0),-1,90,0,20)
	_expect(amounts == [20,23,20,25],"正面、背面、脚底重叠与截停冲锋分别结算")
	var before := Vector2i(route.counter_hits,route.back_hits)
	mob.counter()
	Combat.strike_area(self,center-Vector2(50,0),90,0,8)
	mob._bleed_hit()
	_expect(amounts.back() == 8 and Vector2i(route.counter_hits,route.back_hits) == before,"范围脉冲与出血不会刷技巧次数")
	mob.position = Vector2(407,342)
	mob.counter()
	var count := Combat.strike(self,Vector2(291,342),1,140,0,20)
	_expect(count == 0 and mob.telegraph > 0 and Vector2i(route.counter_hits,route.back_hits) == before,"隔着木栅挥刀不会触发破招")
	route.start(0)
	await scene_changed
	_expect(route.counter_hits == 0 and route.back_hits == 0,"新一轮出征清空本次技巧统计")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path):
		DirAccess.remove_absolute(route.records_path)
	print("[TECHNIQUE] failures=",failures)
	quit(1 if failures else 0)
