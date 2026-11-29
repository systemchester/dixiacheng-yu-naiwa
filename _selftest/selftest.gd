extends Node2D

# 隔离自测：实例化真实主场景，模拟一次 attack 命中，断言整条特效链路。
# 用真实场景运行（而非 -s 脚本），确保 _ready 正常触发。

var _main: Node = null

func _ready() -> void:
	var packed: PackedScene = load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_run_check()

func _count_fx(node: Node) -> int:
	var n: int = 0
	if node is FlashFx:
		n += 1
	for child in node.get_children():
		n += _count_fx(child)
	return n

func _run_check() -> void:
	var dummy: Node2D = _main.get_node("Actors/Dummy") as Node2D
	var cam: Camera2D = _main.get_node("ShakeCamera") as Camera2D

	dummy.receive_hit(10, 1)
	await get_tree().process_frame
	await get_tree().process_frame

	var fx_now: int = _count_fx(get_tree().current_scene)
	var hitstop_engaged: bool = Engine.time_scale < 1.0
	var shake_engaged: bool = cam.offset.length() > 0.0

	# 用 ignore_time_scale=true 的计时器等待恢复，否则会被顿帧卡住。
	await get_tree().create_timer(0.5, true, false, true).timeout
	var restored: bool = is_equal_approx(Engine.time_scale, 1.0)
	var shake_reset: bool = cam.offset == Vector2.ZERO
	var fx_gone: bool = _count_fx(get_tree().current_scene) == 0

	var ok: bool = fx_now >= 2 and hitstop_engaged and shake_engaged and restored and shake_reset and fx_gone
	print("[SELFTEST] fx_spawn=%d hitstop=%s shake=%s restored=%s shake_reset=%s fx_autofree=%s" % [
		fx_now, hitstop_engaged, shake_engaged, restored, shake_reset, fx_gone])
	print("[SELFTEST] %s" % ("PASS" if ok else "FAIL"))
	_main.queue_free()
	await get_tree().process_frame
	OS.delay_msec(250)
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)
