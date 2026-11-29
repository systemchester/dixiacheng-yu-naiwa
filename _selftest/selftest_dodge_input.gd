extends Node2D

## ↓+C 搓出后跳闪避（dodge）自测（2026-11-24 用户需求）：
## 1) 空格：普通跳被接受（pending=jump 或 action=jump），不吞键
## 2) ↓按住 + C：触发 dodge（与 K 同条件同参数），方向背向面朝
## 3) dodge CD 中 ↓+C：回落普通跳，不吞键
## 4) K 键路径回归：仍可触发 dodge
## 5) 空中 ↓+C 不误触
## 注入方式：headless 下直调 _unhandled_input（记忆坑：Input.parse_input_event 不可靠）
## 用例间用 _wait_ground() 隔离：pending 在下一物理帧被消费（player.gd 823 行），
## 跳跃会真实离地，必须等落地回 idle 再做下一步，否则状态连锁污染。

const PlayerScene := preload("res://actors/player.tscn")

var _pass: int = 0
var _fail: int = 0
var _player: CharacterBody2D = null

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[DODGEIN] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _tap(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	_player._unhandled_input(ev)

## 等玩家落地回 idle（最多 2 秒），返回是否成功。
func _wait_ground() -> bool:
	for i in range(120):
		await get_tree().physics_frame
		if str(_player.get("action")) == "idle" and is_zero_approx(float(_player.get("elevation"))):
			return true
	return false

func _jump_accepted() -> bool:
	## 普通跳请求被接受：pending 尚未被消费，或已被消费成 jump 动作。
	return _player.get("pending") == &"jump" or _player.get("action") == &"jump"

func _run() -> void:
	_player = PlayerScene.instantiate() as CharacterBody2D
	add_child(_player)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_player.call("_start", &"idle")
	_player.facing = 1

	# ---- 用例A：空格 → 普通跳请求被接受，不吞键 ----
	_tap(KEY_SPACE)
	await get_tree().physics_frame
	_check("空格 → 普通跳（pending 或 action=jump）", _jump_accepted())
	await _wait_ground()

	# ---- 用例B：↓按住 + C → dodge 立即触发 ----
	Input.action_press("move_down")
	_tap(KEY_C)
	await get_tree().physics_frame
	_check("↓+C → 触发后跳 dodge", _player.get("action") == &"dodge")
	var cd: float = _player.call("cooldown_left", &"dodge")
	_check("触发后 dodge CD 已启动(≈0.65)", cd > 0.5 and cd <= 0.66)
	_check("后跳方向：面朝右 velocity.x<0", (_player.velocity as Vector2).x < 0.0)
	Input.action_release("move_down")

	# ---- 用例C：CD 中 ↓+C → 回落普通跳，不吞键 ----
	if not await _wait_ground():
		_check("dodge 播完回 idle（前置）", false)
	# 手动注入 CD 保证确定性（等落地会消耗掉自然 CD，不依赖时序）。
	# 注意：cooldowns 是类型化字典 Dictionary[StringName,float]，set() 整体替换普通
	# 字面量会静默失败——必须 get 出引用后直改键（Dictionary 为引用类型）。
	var cds: Dictionary = _player.get("cooldowns")
	cds[&"dodge"] = 1.0
	_check("前置：注入 CD=1.0 生效", float(_player.call("cooldown_left", &"dodge")) > 0.9)
	Input.action_press("move_down")
	_tap(KEY_C)
	await get_tree().physics_frame
	_check("CD 中 ↓+C → 回落普通跳（不吞键）", _jump_accepted() and _player.get("action") != &"dodge")
	Input.action_release("move_down")
	await _wait_ground()

	# ---- 用例D：K 键路径回归（干净状态）----
	var cds2: Dictionary = _player.get("cooldowns")
	cds2[&"dodge"] = 0.0
	_tap(KEY_K)
	await get_tree().physics_frame
	if _player.get("action") != &"dodge":
		print("[DODGEIN] 诊断: action=%s pending=%s cd=%f" % [
			str(_player.get("action")), str(_player.get("pending")),
			float(_player.call("cooldown_left", &"dodge"))])
	_check("K 键仍可触发 dodge（原路径不动）", _player.get("action") == &"dodge")

	# ---- 用例E：空中 ↓+C 不误触 ----
	await _wait_ground()
	var cds3: Dictionary = _player.get("cooldowns")
	cds3[&"dodge"] = 0.0
	_player.call("_start", &"jump")
	Input.action_press("move_down")
	_tap(KEY_C)
	await get_tree().physics_frame
	_check("空中 ↓+C 不误触后跳", _player.get("action") != &"dodge")
	Input.action_release("move_down")

	print("[DODGEIN] TOTAL %d/%d" % [_pass, _pass + _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _ready() -> void:
	_run.call_deferred()
