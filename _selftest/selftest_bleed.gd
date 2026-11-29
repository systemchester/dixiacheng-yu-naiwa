extends Node2D

## 出血自测：技能命中挂出血（3 秒 3 跳）+ 刷新不叠加 + 红染 shader 开关。

const DummyScene = preload("res://arena/dummy.tscn")

var _pass: int = 0
var _fail: int = 0
var _dummy: Node = null
var _tick_count: int = 0
var _tick_damage: int = 0

func _ready() -> void:
	_dummy = DummyScene.instantiate()
	add_child(_dummy)
	_dummy.bleed_tick.connect(_on_bleed_tick)
	await get_tree().process_frame
	await _run()
	get_tree().quit(0 if _fail == 0 else 1)

func _on_bleed_tick(damage: int) -> void:
	_tick_count += 1
	_tick_damage += damage

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[BLEEDTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _mat_strength() -> float:
	var mat: ShaderMaterial = _dummy.art.material
	return mat.get_shader_parameter("strength")

func _wait_frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _run() -> void:
	# 普通命中（无 bleed）：不进入出血
	_dummy.receive_hit(10, 1, 0.0, false)
	_check("显式关闭不挂出血", _dummy.bleed_left == 0.0 and _tick_count == 0)
	_check("显式关闭无红染", is_equal_approx(_mat_strength(), 0.0))

	# 默认命中（bleed 缺省 true，所有技能均挂出血）：立即跳 1 次 + 红染开启
	_dummy.receive_hit(12, 1)
	await _wait_frames(2)  # physics_frame 信号在 _physics_process 之前发出，等 2 帧才见刷新
	_check("出血命中立即跳1次", _tick_count == 1)
	_check("跳伤数值=3", _tick_damage == 3)
	_check("出血时长≈3秒(2帧后)", _dummy.bleed_left > 2.9 and _dummy.bleed_left <= 3.0)
	_check("出血红染开启(0.55)", is_equal_approx(_mat_strength(), 0.55))

	# 推进 2.2 秒：clock 在 t=1s、2s 各跳一次，累计 3 跳
	await _wait_frames(132)
	_check("2.2秒后累计3跳", _tick_count == 3)

	# 出血自然结束：3 秒共 3 跳（立即 1 + 每秒 2），红染无痕归零
	await _wait_frames(100)  # 再推 1.67s → t≈3.9s，出血已结束
	_check("3秒共3跳", _tick_count == 3)
	_check("出血时长归零", _dummy.bleed_left == 0.0)
	_check("结束后红染归零", is_equal_approx(_mat_strength(), 0.0))

	# 刷新语义：结束后再施加 = 新一轮立即跳；活动中再施加只续时不跳、不叠加第二层
	_dummy.apply_bleed()
	_check("再次施加立即跳1次", _tick_count == 4)
	_check("再次施加时长重置", is_equal_approx(_dummy.bleed_left, 3.0))
	await _wait_frames(30)  # 0.5 秒：在下个跳点（t≈1s）之前验证刷新不跳
	_dummy.apply_bleed()
	_check("活动中刷新不跳伤", _tick_count == 4)
	_check("活动中刷新时长重置", is_equal_approx(_dummy.bleed_left, 3.0))
	print("[BLEEDTEST] TOTAL %d/%d" % [_pass, _pass + _fail])
