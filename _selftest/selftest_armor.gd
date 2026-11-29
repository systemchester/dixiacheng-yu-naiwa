extends Node2D

# 隔离自测：奶蛙技能霸体 + 金色描边 + H 格挡键位。
# 1) 键位：block=H(72)，counter=P(80)，dodge=K(75)
# 2) 站立待机会被木桩打（idle → take_hit 命中，进 hurt）
# 3) 技能霸体：soul_hand 期间被打 → 不中断、armored 信号触发
# 4) X 普攻不霸体：slash_1 被打断进 hurt
# 5) buff 不霸体：focus 被打断进 hurt
# 6) 金色描边：技能期间副本可见且帧同步，回 idle 后隐藏

var _main: Node = null
var _dummy = null
var _player = null
var _pass: int = 0
var _fail: int = 0
var _armored: int = 0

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
	_player.armored.connect(_on_armored)
	await _run()
	_main.queue_free()
	get_node("/root/Music").stop()
	await get_tree().process_frame
	OS.delay_msec(250)
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)

func _on_armored() -> void:
	_armored += 1

func _wait_for(cond: Callable, frames: int = 200) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _check(name: String, ok: bool) -> void:
	print("[ARMORTEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _key_bound(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == code:
			return true
	return false

func _wait_idle(frames: int = 120) -> void:
	await _wait_for(func() -> bool: return _player.action == &"idle", frames)

func _run() -> void:
	# 1) 键位互换
	_check("格挡键绑定为H", _key_bound("block", KEY_H))
	_check("P 木桩反击，K 后跳闪避", _key_bound("counter", KEY_P) and _key_bound("dodge", KEY_K))

	# 2) 站立待机会被木桩打
	_player._start(&"idle")
	await get_tree().physics_frame
	var hit_ok: bool = _player.take_hit(_dummy.global_position.x)
	var hurt_now: bool = _player.action == &"hurt"
	_check("站立待机被木桩打(进入受击)", hit_ok and hurt_now)
	await _wait_idle()

	# 3) 技能霸体：被打不中断
	_player._start(&"soul_hand")
	await get_tree().physics_frame
	var armor_hit: bool = _player.take_hit(_dummy.global_position.x,true)
	var kept_action: bool = _player.action == &"soul_hand"
	_check("技能霸体承受重击且不被击倒", armor_hit and kept_action and _armored >= 1)

	# 6a) 霸体期间金色描边可见 + 帧同步
	var copies: Array = _player._outline_copies
	var outline_on := copies.size() == 8
	for copy in copies:
		outline_on = outline_on and copy.visible and copy.animation == _player.sprite.animation \
			and copy.frame == _player.sprite.frame
	_check("技能期间金色描边显示且帧同步", outline_on)

	await _wait_idle()

	# 4) X 普攻不霸体：会被打断
	_player._start(&"slash_1")
	await get_tree().physics_frame
	var slash_hit: bool = _player.take_hit(_dummy.global_position.x)
	_check("X普攻会被打断(无霸体)", slash_hit and _player.action == &"hurt")
	await _wait_idle()

	# 5) buff 不霸体：会被打断
	_player._start(&"focus")
	await get_tree().physics_frame
	var focus_hit: bool = _player.take_hit(_dummy.global_position.x)
	_check("buff蓄势会被打断(无霸体)", focus_hit and _player.action == &"hurt")
	await _wait_idle()

	# 6b) 回 idle 后描边隐藏
	var outline_off := true
	for copy in copies:
		outline_off = outline_off and not copy.visible
	_check("动作结束金色描边消失", outline_off)

	print("[ARMORTEST] TOTAL pass=%d fail=%d" % [_pass, _fail])
