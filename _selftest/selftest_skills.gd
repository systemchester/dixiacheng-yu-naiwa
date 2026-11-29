extends Node2D

# 新技能自测：8技能键位映射 + 普攻三段 + buff矩阵 + 位移/吸取状态机。
# 隔离场景，实例化真实主场景注入按键，不参与游戏。

const KEYS := {
	"frenzy": KEY_Y, "eruption": KEY_U, "slam": KEY_I, "cross": KEY_L,
	"soul_hand": 70, "soul_grasp": 69, "earth_crush": 82,
	"attack": KEY_J, "focus": 81,
}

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

func _wait_for(cond: Callable, frames: int = 180) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _idle() -> void:
	await _wait_for(func(): return _player.action == &"idle")

func _check(name: String, ok: bool) -> void:
	print("[SKILLTEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _action_has_physical(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == code:
			return true
	return false

func _clear_buffs() -> void:
	if _player.buff_left > 0.0:
		_tap(KEYS["focus"])
		await _wait_for(func(): return is_equal_approx(_player.buff_left, 0.0))
	if _player.frenzy_left > 0.0:
		_tap(KEYS["frenzy"])
		await _wait_for(func(): return is_equal_approx(_player.frenzy_left, 0.0))
	await _idle()

func _run() -> void:
	# 1) 7 个新技能键位映射（blood_sword 已下架，不测键位）
	for action in ["frenzy", "eruption", "slam", "cross", "soul_hand", "soul_grasp", "earth_crush"]:
		_check("键位 " + action, _action_has_physical(action, KEYS[action]))
	_check("旧charge按键已清", not _action_has_physical("charge", 69))

	# 2) 无 buff 普攻 = 单刀三段
	await _clear_buffs()
	_tap(KEYS["attack"])
	var s1 := await _wait_for(func(): return _player.action == &"slash_1")
	_check("无buff普攻=slash_1", s1)
	await _idle()

	# 3) 只开暴走：时长20s，普攻仍是单刀三段（不是双刀）
	_tap(KEYS["frenzy"])
	await _wait_for(func(): return _player.frenzy_left > 15.0)
	_check("暴走时长≈20s", _player.frenzy_left > 15.0 and _player.frenzy_left <= 20.0)
	await _idle()
	_tap(KEYS["attack"])
	var solo := await _wait_for(func(): return _player.action in [&"slash_1", &"slash_2", &"slash_3"])
	_check("只暴走时普攻=单刀", solo and _player.frenzy_left > 0.0 and _player.buff_left <= 0.0)
	await _clear_buffs()

	# 4) 只开血之狂暴：按一次J推进一段双刀 dual_1→2→3→4→循环回1
	_tap(KEYS["focus"])
	await _wait_for(func(): return _player.buff_left > 900.0)
	await _idle()
	var seq_ok := true
	_tap(KEYS["attack"])  # 第一段：从 idle 起手
	for expect in ["dual_1", "dual_2", "dual_3", "dual_4", "dual_1"]:
		var got := await _wait_for(func(e=expect): return _player.action == StringName(e))
		if not got:
			seq_ok = false
			break
		_tap(KEYS["attack"])  # 段播放中按J，推进下一段
	_check("血狂双刀逐段推进+循环", seq_ok)
	await _clear_buffs()

	# 5) 双 buff：双刀只循环前两段 dual_1→2→1
	_tap(KEYS["focus"])
	await _wait_for(func(): return _player.buff_left > 900.0)
	_tap(KEYS["frenzy"])
	await _wait_for(func(): return _player.frenzy_left > 15.0)
	await _idle()
	var short_ok := true
	_tap(KEYS["attack"])
	for expect in ["dual_1", "dual_2", "dual_1"]:
		var got := await _wait_for(func(e=expect): return _player.action == StringName(e))
		if not got:
			short_ok = false
			break
		_tap(KEYS["attack"])
	_check("双buff双刀两段循环", short_ok)
	# 5b) 暴走攻速：双刀段 ×1.6 提速——计帧数验证 dual_2 播完时长 ≈ count/(base×1.6)
	var speed_frames := 0
	if await _wait_for(func(): return _player.action == &"dual_2"):
		while _player.action == &"dual_2" and speed_frames < 600:
			speed_frames += 1
			await get_tree().physics_frame
	var base_fps: float = _player.sprite.sprite_frames.get_animation_speed(&"dual_2")
	var count2: int = _player.sprite.sprite_frames.get_frame_count(&"dual_2")
	var expect_frames: float = count2 / (base_fps * 1.6) * 60.0
	_check("双刀段暴走提速(实测%.0f帧≈期望%.1f)" % [speed_frames, expect_frames],
		speed_frames < 600 and absf(speed_frames - expect_frames) <= expect_frames * 0.35)
	await _clear_buffs()

	# 6) 各技能能触发对应动作
	for action in ["eruption", "cross", "soul_hand", "soul_grasp", "earth_crush", "slam"]:
		await _idle()
		_tap(KEYS[action])
		var s := StringName(action)
		var fired := await _wait_for(func(): return _player.action == s)
		_check("触发 " + action, fired)

	# 7) 血剑已隐藏下架（无特效、无键位绑定）：仅验数据完整性，不测触发
	var bs_frames: int = _player.sprite.sprite_frames.get_frame_count(&"blood_sword")
	_check("血剑帧数=14", bs_frames == 14)
	var bs_hits: Array = _player.HITS[&"blood_sword"]
	var hit_frames: Array = bs_hits.map(func(h): return h[0])
	_check("血剑命中帧=F126-128(11/12/13)", hit_frames == [11, 12, 13])
	_check("血剑命中标记初始false", _player.blood_sword_hit_done == false)
	await _idle()

	print("[SKILLTEST] TOTAL pass=%d fail=%d" % [_pass, _fail])
