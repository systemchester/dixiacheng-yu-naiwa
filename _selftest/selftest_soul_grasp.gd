extends Node2D

## 噬魂封魔斩自测：吸取视觉挂接、蓄力拉动（美术体偏移）、超时斩击、命中结算、收尾回 idle。

const PlayerScene = preload("res://actors/player.tscn")

var _pass: int = 0
var _fail: int = 0
var _player: Node = null
var _dummy: Node = null
var _main: Node = null
var _hits: Array[int] = []

func _ready() -> void:
	var packed: PackedScene = load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = _main.get_node("Actors/Player")
	_dummy = _main.get_node("Actors/Dummy")
	_dummy.struck.connect(func(damage: int) -> void: _hits.append(damage))
	await _run()
	_main.queue_free()
	get_node("/root/Music").stop()
	await get_tree().process_frame
	OS.delay_msec(250)
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[SGTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _run() -> void:
	# 目标放在前方吸取范围内（最右侧弧线 ≈300px 内）
	_player.global_position = Vector2(500.0, 400.0)
	_dummy.global_position = Vector2(720.0, 400.0)
	await get_tree().process_frame
	_player._start(&"soul_grasp")
	for i in range(4):
		await get_tree().physics_frame
	var fx: SoulGraspFx = _player.soul_grasp_fx
	_check("吸取视觉容器已挂到 Sprite", fx != null and fx.get_parent() == _player.sprite)
	_check("吸取图层齐全（鬼手+漩涡+光球+5弧线=8）", fx != null and fx._absorb_root.get_child_count() == 8)
	_check("吸取计时已启动(≈3s)", _player.soul_grasp_absorb_left > 2.8)
	_check("动作停在吸取姿势", _player.action == &"soul_grasp")

	# 按住键蓄力：dummy 美术体应被吸向身前（pull_toward 拉的是美术体，根点不动）
	Input.action_press(&"soul_grasp")
	await get_tree().create_timer(0.5).timeout
	var pulled: float = absf(_dummy.art.position.x)
	_check("蓄力中 dummy 美术体被拉近(Δ=%.0fpx)" % pulled, pulled > 20.0)
	_check("仍在吸取阶段", _player.action == &"soul_grasp" and _player.soul_grasp_absorb_left > 0.0 and _player.soul_grasp_absorb_left < 3.0)

	# 超时进入斩击：剩余时间压到 0.1s
	_player.soul_grasp_absorb_left = 0.1
	await get_tree().create_timer(0.4).timeout
	_check("超时后进入斩击/收尾", _player.soul_grasp_absorb_left == 0.0)
	_check("吸取视觉引用已回收", _player.soul_grasp_fx == null)
	_check("吸取图层已隐藏", is_instance_valid(fx) and fx._absorb_root.visible == false)

	# 命中结算（帧 11：300px / 26 伤害，覆盖吸取范围）
	await get_tree().create_timer(0.3).timeout
	_check("斩击只命中一次", _hits.size() == 1)
	if not _hits.is_empty():
		_check("斩击按当前武器结算", _hits[0] == _player._damage(26,&"soul_grasp"))

	# 播完回 idle，爆发播完后容器自毁（freed 对象 == null 为 true，用 is_instance_valid 判断）
	await get_tree().create_timer(1.2).timeout
	_check("技能结束回待机", _player.action == &"idle")
	_check("斩击爆发播完自毁", not is_instance_valid(fx))
	Input.action_release(&"soul_grasp")

	# 朝左镜像：Sprite 用 flip_h（不带动子节点），锚点必须自行翻到左侧
	_player.facing = -1
	_player._start(&"soul_grasp")
	for i in range(4):
		await get_tree().physics_frame
	var fx_left: SoulGraspFx = _player.soul_grasp_fx
	_check("朝左锚点镜像(x=%.0f<0, scale.x<0)" % (fx_left.position.x if fx_left != null else 999.0),
			fx_left != null and fx_left.position.x < 0.0 and fx_left.scale.x < 0.0)
	Input.action_release(&"soul_grasp")
	print("[SGTEST] TOTAL %d/%d" % [_pass, _pass + _fail])
