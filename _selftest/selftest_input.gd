extends Node2D

# 隔离输入自测：验证本次操作改造（WASD移动 / Z上挑 / Q蓄势开关 / 强化中普攻变双刀）。
# 实例化真实主场景并注入按键事件走完整链路；非主场景，不参与游戏。

const KEY_Q := 81
const KEY_Z := 90

var _main: Node = null
var _player = null
var _pass: int = 0
var _fail: int = 0

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = _main.get_node("Actors/Player")
	await _run()
	_main.queue_free()
	await get_tree().process_frame
	get_tree().root.get_node("Music").stop()
	OS.delay_msec(250)
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)

func _tap(code: int) -> void:
	# headless 下 Input.parse_input_event 注入时序不稳定（按键常丢失），
	# 改为直接把按下/抬起事件送给玩家，走完整 _unhandled_input 链路。
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.pressed = true
	_player._unhandled_input(down)
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.pressed = false
	_player._unhandled_input(up)

func _wait_for(cond: Callable, frames: int = 120) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _check(name: String, ok: bool) -> void:
	print("[INPUTTEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _action_has_physical(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == code:
			return true
	return false

func _run() -> void:
	# 1) 键位映射
	_check("focus=Q", _action_has_physical("focus", KEY_Q))
	_check("rise=Z", _action_has_physical("rise", KEY_Z))
	for binding in [["move_left", KEY_A], ["move_right", KEY_D], ["move_up", KEY_W], ["move_down", KEY_S], ["attack", KEY_J], ["leap", KEY_SPACE]]:
		_check(binding[0], _action_has_physical(binding[0], binding[1]))
	var directions := {KEY_W: Vector2.UP, KEY_S: Vector2.DOWN, KEY_A: Vector2.LEFT, KEY_D: Vector2.RIGHT}
	for key in directions:
		var direction: Vector2 = directions[key]
		var start: Vector2 = _player.position
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().physics_frame
		await get_tree().physics_frame
		_check(OS.get_keycode_string(key) + "移动", (_player.position - start).dot(direction) > 0.0 and _player.action == &"run")
		event = event.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().physics_frame
	_tap(KEY_SPACE)
	_check("空格键跳跃", await _wait_for(func(): return _player.action == &"jump"))
	_tap(KEY_J)
	_check("空中J跳斩", await _wait_for(func(): return _player.action == &"air_cut"))
	await _wait_for(func(): return _player.action == &"idle")

	# 2) 初始无 buff
	_check("初始无buff", is_equal_approx(_player.buff_left, 0.0))

	# 3) Q 开 buff（播蓄势动画，第7帧生效）
	_tap(KEY_Q)
	var opened := await _wait_for(func(): return _player.buff_left > 900.0)
	_check("Q开启buff≈999s", opened and _player.buff_left > 900.0)

	# 4) 再按 Q 取消
	_tap(KEY_Q)
	var closed := await _wait_for(func(): return is_equal_approx(_player.buff_left, 0.0) and _player.action == &"idle")
	_check("再按Q取消buff", closed)

	# 5) 重新开 buff，验证普攻变双刀
	_tap(KEY_Q)
	await _wait_for(func(): return _player.buff_left > 900.0)
	await _wait_for(func(): return _player.action == &"idle")
	_tap(KEY_J)
	var dual := await _wait_for(func(): return _player.action == &"dual_1")
	_check("强化中J变双刀逐段", dual)

	# 6) 取消 buff 后普攻回归普通斩
	_tap(KEY_Q)
	await _wait_for(func(): return is_equal_approx(_player.buff_left, 0.0))
	await _wait_for(func(): return _player.action == &"idle")
	_tap(KEY_J)
	var normal := await _wait_for(func(): return _player.action in [&"slash_1", &"slash_2", &"slash_3"])
	_check("无buff普攻为单刀三段", normal)

	# 7) Z 上挑
	await _wait_for(func(): return _player.action == &"idle")
	_tap(KEY_Z)
	var rise := await _wait_for(func(): return _player.action == &"rise")
	_check("Z触发上挑", rise)

	print("[INPUTTEST] TOTAL pass=%d fail=%d" % [_pass, _fail])
