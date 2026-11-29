extends Node2D

# 隔离自测：木桩自动攻击 + 格挡。
# 1) 自动攻击周期为 10 秒
# 2) 地面且未受击：到点进入 tween 摇晃预警，随后挥击 counter_swing
# 3) 玩家按住 H 格挡 → 挥击被格挡（defended 触发，玩家不进受击态）
# 4) 木桩在空中 → 跳过这一轮（不发预警、周期重置）
# 5) 木桩受击窗口内 → 跳过这一轮
# 6) 预警中被击中 → 本轮作废，不再挥击

var _main: Node = null
var _dummy = null
var _player = null
var _pass: int = 0
var _fail: int = 0
var _swings: int = 0
var _defended: int = 0

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_dummy = _main.get_node("Actors/Dummy")
	_player = _main.get_node("Actors/Player")
	# 断开 struck→顿帧连接，避免 time_scale 干扰物理计时。
	for conn in _dummy.struck.get_connections():
		_dummy.struck.disconnect(conn.callable)
	_dummy.counter_swing.connect(_on_swing)
	_player.defended.connect(_on_defended)
	await _run()
	_main.queue_free()
	await get_tree().process_frame
	OS.delay_msec(250)
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)

func _on_swing(_heavy: bool) -> void:
	_swings += 1

func _on_defended() -> void:
	_defended += 1

func _wait_for(cond: Callable, frames: int = 200) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _check(name: String, ok: bool) -> void:
	print("[GUARDTEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _run() -> void:
	_check("自动攻击周期为5秒", _dummy.ATTACK_INTERVAL == 5.0)

	# 1) 地面且未受击：到点自动进入预警，随后挥击
	_dummy.attack_clock = 0.05
	var warned := await _wait_for(func() -> bool: return _dummy.telegraph > 0.0, 30)
	_check("地面闲置时到点进入预警摇晃", warned)
	var swung := await _wait_for(func() -> bool: return _swings >= 1, 120)
	_check("预警结束后挥击(counter_swing)", swung)

	# 2) 玩家按住K格挡 → 挥击被格挡
	_player.global_position = Vector2(_dummy.global_position.x - 100.0, _dummy.global_position.y)
	Input.action_press("block")
	var guarding := await _wait_for(func() -> bool: return _player.action == &"guard", 30)
	_check("按住K进入格挡姿态", guarding)
	_dummy.attack_clock = 0.05
	var blocked := await _wait_for(func() -> bool: return _defended >= 1, 120)
	var stayed := await _wait_for(func() -> bool: return _player.action == &"guard", 3)
	_check("格挡挡住挥击(defended触发且未受击)", blocked and stayed and _player.action == &"guard")
	# 格挡成功闪帧：切到第2帧，闪完回第1帧
	var flash_on := await _wait_for(func() -> bool: return _player.sprite.frame == 1, 5)
	_check("格挡成功闪第2帧", flash_on)
	var back := await _wait_for(func() -> bool: return _player.sprite.frame == 0, 60)
	_check("闪帧结束回第1帧", back)
	Input.action_release("block")
	await _wait_for(func() -> bool: return _player.action == &"idle", 30)

	# 3) 木桩在空中 → 跳过这一轮（给真实高度避免第一帧就落地）
	_dummy.airborne = true
	_dummy.air_elevation = 60.0
	_dummy.air_speed = 0.0
	_dummy.attack_clock = 0.001
	for i in range(4):
		await get_tree().physics_frame
	_check("空中时跳过本轮攻击(预警未起/周期重置)", _dummy.telegraph == 0.0 and _dummy.attack_clock > 4.0)
	_dummy.airborne = false
	_dummy.air_elevation = 0.0
	_dummy.air_speed = 0.0
	await get_tree().physics_frame

	# 4) 受击窗口内 → 跳过这一轮
	_dummy.receive_hit(5, 1)
	_dummy.attack_clock = 0.001
	for i in range(4):
		await get_tree().physics_frame
	_check("受击窗口内跳过本轮攻击", _dummy.telegraph == 0.0 and _dummy.attack_clock > 4.0)

	# 5) 预警中被击中 → 本轮作废
	await _wait_for(func() -> bool: return _dummy.hit_grace <= 0.0, 90)
	_dummy.counter()
	var warned2 := await _wait_for(func() -> bool: return _dummy.telegraph > 0.0, 10)
	_dummy.receive_hit(8, 1)
	_check("预警中被击中立即取消", warned2 and _dummy.telegraph == 0.0 and _dummy.shake_amp == 0.0)
	for i in range(90):
		await get_tree().physics_frame
	_check("取消后不再挥击(总挥击数=前两轮)", _swings == 2)

	print("[GUARDTEST] TOTAL pass=%d fail=%d" % [_pass, _fail])
