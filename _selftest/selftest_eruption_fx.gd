extends Node2D

## 怒气爆发序列帧特效自测：资源接入、缩放对齐、播放自毁、技能触发落点。

const EruptionFx = preload("res://effects/eruption_fx.gd")

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _player = null

func _ready() -> void:
	var packed: PackedScene = load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = _main.get_node("Actors/Player")
	await _run()
	get_tree().quit(0 if _fail == 0 else 1)

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[EFXTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _fx_children() -> Array[EruptionFx]:
	var found: Array[EruptionFx] = []
	for child in get_children():
		if child is EruptionFx:
			found.append(child as EruptionFx)
	return found

func _wait_for(cond: Callable, frames: int = 240) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _run() -> void:
	var fx: EruptionFx = EruptionFx.spawn(self, Vector2(120.0, 200.0))
	_check("节点是 AnimatedSprite2D", fx is AnimatedSprite2D)
	_check("12 帧资源已挂", fx.sprite_frames != null and fx.sprite_frames.get_frame_count(&"eruption") == 12)
	_check("18fps", is_equal_approx(fx.sprite_frames.get_animation_speed(&"eruption"), 18.0))
	_check("缩放跟随脚本常量", is_equal_approx(fx.scale.x, EruptionFx.DISPLAY_SCALE) and is_equal_approx(fx.scale.y, EruptionFx.DISPLAY_SCALE))
	_check("脚下对齐偏移 -244", is_equal_approx(fx.offset.y, -244.0))
	_check("落点正确", fx.global_position.is_equal_approx(Vector2(120.0, 200.0)))
	_check("正在播放", fx.is_playing())

	await get_tree().create_timer(0.25).timeout
	_check("帧已推进", fx != null and fx.frame > 0)

	await get_tree().create_timer(1.0).timeout
	_check("播完自毁", _fx_children().is_empty())

	# 真技能触发：按 A 后在第 6 帧生成特效，落点等于角色脚下
	var down := InputEventKey.new()
	down.physical_keycode = KEY_U
	down.pressed = true
	_player._unhandled_input(down)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_U
	up.pressed = false
	_player._unhandled_input(up)
	var spawned: bool = await _wait_for(func(): return not _fx_children().is_empty())
	_check("技能触发特效", spawned)
	if spawned:
		var live: Array[EruptionFx] = _fx_children()
		_check("技能落点=角色脚下", live[0].global_position.is_equal_approx(_player.global_position))
	var back_idle: bool = await _wait_for(func(): return _player.action == &"idle")
	_check("技能结束回待机", back_idle)

	# 8 段伤害：每段 3 点、合计 24，首段击飞后续续浮
	var dummy: Node = _main.get_node("Actors/Dummy")
	var hits: Array[int] = []
	dummy.struck.connect(func(damage: int) -> void: hits.append(damage))
	_player.global_position = Vector2(500.0, 400.0)  # 进入 150px 范围
	await get_tree().process_frame
	var down2 := InputEventKey.new()
	down2.physical_keycode = KEY_U
	down2.pressed = true
	_player._unhandled_input(down2)
	var up2 := InputEventKey.new()
	up2.physical_keycode = KEY_U
	up2.pressed = false
	_player._unhandled_input(up2)
	var eight: bool = await _wait_for(func(): return hits.size() >= 8)
	_check("连续8段伤害", eight)
	if eight:
		_check("首段击飞后续续浮", dummy.airborne and dummy.air_elevation > 0.0)
		var total: int = 0
		for d in hits:
			total += d
		_check("每段3点", hits.all(func(d: int) -> bool: return d == 3))
		_check("总伤害24", total == 24)
		await get_tree().create_timer(0.35).timeout
		_check("恰好8段无多算", hits.size() == 8)
	print("[EFXTEST] TOTAL %d/%d" % [_pass, _pass + _fail])
