extends Node2D

# 隔离自测：验证木桩挑飞三段行为（上挑挑飞 / 空中无受击落地 / 空中受击续浮）。
# 实例化真实主场景，断开 struck→顿帧连接以免 time_scale 干扰物理计时。

const KEY_Z := 90

var _main: Node = null
var _dummy = null
var _pass: int = 0
var _fail: int = 0

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_dummy = _main.get_node("Actors/Dummy")
	# 断开主场景的 struck 监听，避免顿帧把物理推进拖慢。
	for conn in _dummy.struck.get_connections():
		_dummy.struck.disconnect(conn.callable)
	await _run()
	_main.queue_free()
	var music = get_node("/root/Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await get_tree().process_frame
	OS.delay_msec(250)
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)

func _tap(code: int) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)

func _wait_for(cond: Callable, frames: int = 200) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _check(name: String, ok: bool) -> void:
	print("[LAUNCHTEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _run() -> void:
	var player = _main.get_node("Actors/Player")
	# 把玩家挪到木桩跟前，保证起手上挑命中（木桩在右侧，facing 默认 1）。
	player.global_position = Vector2(_dummy.global_position.x - 100.0, _dummy.global_position.y)

	# 1) 上挑命中 → 挑飞：airborne 且高度上扬
	_tap(KEY_Z)
	var launched := await _wait_for(func(): return _dummy.airborne and _dummy.air_elevation > 4.0, 60)
	_check("上挑命中把木桩挑飞", launched)

	# 2) 空中不再受击 → 重力落地，高度归零、airborne 复位
	var landed := await _wait_for(func(): return not _dummy.airborne and is_equal_approx(_dummy.air_elevation, 0.0), 240)
	_check("空中无受击则落地", landed)

	# 3) 再挑飞一次，在空中追加普通命中 → 滞空被刷新（air_speed 回升，仍 airborne）
	await _wait_for(func(): return player.action == &"idle", 120)
	_tap(KEY_Z)
	var up_again := await _wait_for(func(): return _dummy.airborne and _dummy.air_elevation > 4.0, 60)
	_check("二次上挑再次挑飞", up_again)
	# 等到上升速度开始衰减（进入下落段）再补一刀，确保续浮来自受击而非初速度
	var descending := await _wait_for(func(): return _dummy.air_speed < 0.0, 120)
	_dummy.receive_hit(12, 1)
	var juggled: bool = descending and _dummy.airborne and _dummy.air_speed > 0.0
	_check("空中受击被继续击打在空中", juggled)

	# 4) 等木桩落地、玩家回 idle，X 三连段 → 第三段小浮空
	var settled := await _wait_for(func(): return not _dummy.airborne and player.action == &"idle", 300)
	_check("续测前木桩落地且玩家回idle", settled)
	_tap(KEY_J)
	await _wait_for(func(): return player.action == &"slash_1", 60)
	_tap(KEY_J)
	await _wait_for(func(): return player.action == &"slash_2", 60)
	_tap(KEY_J)
	var third := await _wait_for(func(): return player.action == &"slash_3", 60)
	_check("三连段推进到第三段", third)
	var popped := await _wait_for(func(): return _dummy.airborne and _dummy.air_elevation > 2.0, 60)
	_check("普攻第三段挑空生效", popped)
	# 采样到落地为止的峰值高度：整挑≈66px，小浮空≈24px，用 40 分界区分两种挑法
	var peak := 0.0
	for i in range(240):
		peak = maxf(peak, _dummy.air_elevation)
		if not _dummy.airborne and i > 5:
			break
		await get_tree().physics_frame
	_check("第三段是小浮空(峰值4~40px)", popped and peak > 4.0 and peak < 40.0)

	print("[LAUNCHTEST] TOTAL pass=%d fail=%d" % [_pass, _fail])
