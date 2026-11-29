extends "res://_selftest/earth_wave.gd"

const Combat := preload("res://actors/combat.gd")

func _display() -> void:
	await process_frame
	await process_frame

func _pair() -> void:
	await _room()
	hero.position = hero.floor_bounds.get_center()
	hero.ha_enabled = true
	for cover in get_nodes_in_group("dungeon_cover"):
		cover.position=hero.floor_bounds.position+Vector2(8,8)
	for i in 2:
		party[i].position=hero.position+Vector2(65+i*9,0)
		party[i].max_hp=500
		party[i].face=-1

func _sweep(first_heavy: bool) -> void:
	await _pair()
	var field=current_scene
	var stronger = party[0] if first_heavy else party[1]
	stronger.counter()
	Combat.strike(self,hero.position,1,110,0,17)
	var numbers: Array = field.hud.popups.map(func(p): return p.text)
	_expect(field.hud.combo==2 and numbers.has("17") and numbers.has("21 破招"),"一刀扫到普通敌人和前摇敌人，各计伤害与连击")
	hero.defended.emit()
	await _display()
	_expect(field.blade_audio.stream==field.HEAVY and field.contact_audio.stream==field.GUARD,"先后命中顺序不改变重击，格挡音保留独立播放通道")
	_expect(is_equal_approx(Engine.time_scale,0.08),"多目标一次重击顿帧")
	await create_timer(0.25,true,false,true).timeout
	_expect(is_equal_approx(Engine.time_scale,1.0) and field.camera.offset.is_zero_approx(),"顿帧和镜头恢复")

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("crowd_contact_%d.cfg"%OS.get_process_id())
	route.difficulty=3
	await _sweep(false)
	await _sweep(true)
	await _pair()
	var field=current_scene
	Engine.time_scale=0.75
	party[0].receive_hit(11,1,0,false)
	await _display()
	_expect(is_equal_approx(Engine.time_scale,0.06) and field.blade_audio.stream==field.LIGHT,"轻击按原有游戏速度顿帧")
	party[1].receive_hit(25,-1,0,false)
	await _display()
	_expect(field.blade_audio.stream==field.HEAVY and is_equal_approx(Engine.time_scale,0.06),"紧接的重击能盖过轻击，速度只缩放一次")
	unload_current_scene()
	await process_frame
	_expect(is_equal_approx(Engine.time_scale,0.75),"重击顿帧中离场恢复进入前的速度")
	Engine.time_scale=1.0
	await _pair()
	field=current_scene
	hero.awaken_tick_origin=hero.position
	hero.awaken_tick_left=1
	for i in 2: party[i].hp=5000
	party[0].opening_left=1
	hero._awaken_tick()
	await _display()
	_expect(party[0].hp<party[1].hp and field.hud.combo==2 and field.blade_audio.stream==field.LIGHT and is_equal_approx(Engine.time_scale,1.0),"觉醒持续段即使命中破绽也按真实数值扣血，保留轻触音，不重复顿帧")
	_tap(KEY_F5)
	party[0].receive_hit(24,1,0,false)
	await _display()
	_expect(not hero.ha_enabled and field.blade_audio.stream==field.LIGHT and Engine.time_scale<1,"关闭命中音后仍保留重击顿帧")
	_tap(KEY_F5)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CROWD CONTACT] failures=",failures)
	quit(1 if failures else 0)
