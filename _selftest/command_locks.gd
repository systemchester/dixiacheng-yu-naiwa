extends "res://_selftest/earth_wave.gd"

const DIRECTIONS := [
	[KEY_S,KEY_D],[KEY_W,KEY_D],[KEY_D,KEY_S,KEY_D],[KEY_W,KEY_W],
	[KEY_D,KEY_D],[KEY_S,KEY_S],[KEY_S,KEY_W],[KEY_W,KEY_A,KEY_D],
]
const SHORTCUTS := [KEY_Z,KEY_1,KEY_F,KEY_4,KEY_2,KEY_5,KEY_6,KEY_7]

func _menu() -> void:
	_tap(KEY_F1)
	_tap(KEY_TAB)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("command_locks_%d.cfg" % OS.get_process_id())
	route.records.set_value("wallet","gold",321)
	for i in DIRECTIONS.size():
		await _room()
		var hud = current_scene.hud
		var skill: StringName = hud.COMMAND_ROWS[i][0]
		_expect(not route.command_locked(skill),"未设定时启用指令 "+str(skill))
		_menu()
		if i%2==0: _tap(KEY_1+i)
		else: _click(hud.COMMAND_LIST.position+Vector2(160,i*hud.COMMAND_ROW_HEIGHT+12))
		_expect(paused and hud.commands_open and route.command_locked(skill),"在指令页用键盘或鼠标锁定 "+str(skill))
		_tap(KEY_ESCAPE)
		await _frames(2)
		for key in DIRECTIONS[i]: _tap(key)
		_tap(KEY_Z)
		await _frames(3)
		_expect(hero.action==&"rise" and not hero.using_command and hero.cooldown_left(skill)==0,"锁定后 Z 上挑，长指令不降级成短指令 "+str(skill))
		await _frames(90)
		if i==0: _key(KEY_H,true)
		if i in [1,4]:
			_key(KEY_SHIFT,true)
			_key(KEY_D,true)
			await _frames(2)
		_tap(SHORTCUTS[i])
		await _frames(2)
		_expect(hero.action==skill and hero.cooldown_left(skill)>0,"快捷键仍能发动 "+str(skill))
		for key in held.keys(): _key(key,false)
	route.records = ConfigFile.new()
	_expect(route.records.load(route.records_path)==OK and route.gold==321,"磁盘重读保留原冒险记录")
	await _room()
	var hud = current_scene.hud
	_menu()
	for row in hud.COMMAND_ROWS:
		_expect(route.command_locked(row[0]),"重进副本仍保留锁定 "+str(row[0]))
	_click(hud.COMMAND_LIST.end+Vector2(5,5))
	_tap(KEY_1)
	_tap(KEY_ESCAPE)
	_tap(KEY_D)
	_tap(KEY_S)
	_tap(KEY_D)
	_tap(KEY_Z)
	await _frames(2)
	_expect(hero.action==&"rise" and hero.cooldown_left(&"wave_grab")==0,"噬魂之手被锁，即使裂波斩可用也不吞掉 Z 上挑")
	await _frames(85)
	_tap(KEY_S)
	_tap(KEY_D)
	_tap(KEY_Z)
	await _frames(2)
	_expect(hero.action==&"wave_grab","单独输入相同末两步可正常施放裂波斩")
	await _frames(60)
	_menu()
	_tap(KEY_1)
	_tap(KEY_3)
	_tap(KEY_ESCAPE)
	_tap(KEY_A)
	_tap(KEY_S)
	_tap(KEY_A)
	_key(KEY_Z,true)
	await _frames(2)
	_expect(hero.action==&"soul_hand" and hero.facing==-1 and hero.using_command and route.command_locked(&"wave_grab"),"单独解锁后恢复镜像长指令，裂波斩仍锁定")
	_key(KEY_Z,false)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[COMMAND LOCKS] failures=",failures)
	quit(1 if failures else 0)
