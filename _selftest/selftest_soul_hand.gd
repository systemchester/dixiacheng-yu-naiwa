extends Node2D

## 噬魂之手自测：视觉挂接、蓄力定格与吸住重拉、超时喷出、星芒/喷流特效、命中结算、收尾回 idle。

const SoulHandFxScript = preload("res://effects/soul_hand_fx.gd")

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
	print("[SHTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _run() -> void:
	# 目标放在前方拉人范围内（命中距离 130px 内）
	_player.global_position = Vector2(500.0, 400.0)
	_dummy.global_position = Vector2(600.0, 400.0)
	await get_tree().process_frame
	_player._start(&"soul_hand")
	for i in range(4):
		await get_tree().physics_frame
	var fx: SoulHandFxScript = _player.soul_hand_fx
	_check("吸取视觉容器已挂到 Sprite", fx != null and fx.get_parent() == _player.sprite)
	_check("吸取图层=1（粒子循环）", fx != null and fx._absorb_root.get_child_count() == 1)
	_check("吸取计时已启动(≈1s)", _player.soul_hand_absorb_left > 0.8)
	_check("动作停在吸取姿势", _player.action == &"soul_hand")

	# 按住键蓄力：dummy 美术体应被固定按在拳头处（根点 600、玩家 500 → ahead=100 → 偏移 = 100-54 = 46px，间距恰为拳头 54px）
	Input.action_press(&"soul_hand")
	await get_tree().create_timer(0.5).timeout
	var pulled: float = absf(_dummy.art.position.x)
	_check("吸住位置=拳头(偏移%.0fpx≈46, 间距54px)" % pulled, absf(pulled - 46.0) < 3.0)
	_check("仍在吸取阶段", _player.action == &"soul_hand" and _player.soul_hand_absorb_left > 0.0 and _player.soul_hand_absorb_left < 1.0)
	_check("吸取命中一次，应用已装备武器加成", _hits == [_player._damage(18,&"soul_hand")])

	# 超时进入喷出：剩余时间压到 0.1s
	_player.soul_hand_absorb_left = 0.1
	await get_tree().create_timer(0.4).timeout
	_check("超时后进入喷出/收尾", _player.soul_hand_absorb_left == 0.0)
	_check("吸取视觉引用已回收", _player.soul_hand_fx == null)
	_check("吸取图层已隐藏", is_instance_valid(fx) and fx._absorb_root.visible == false)
	_check("喷出图层已建（星芒+三叠=4）", is_instance_valid(fx) and fx._spit_root != null and fx._spit_root.get_child_count() == 4)
	if is_instance_valid(fx):
		var released_at := fx.global_transform
		_player.position.x += 18
		_player.facing = -1
		await get_tree().process_frame
		_check("收招移动转身后喷流保持原来的位置和朝向", fx.global_transform.is_equal_approx(released_at))

	# 喷流播完自毁 + 回 idle
	await get_tree().create_timer(1.0).timeout
	_check("技能结束回待机", _player.action == &"idle")
	_check("喷出特效播完自毁", not is_instance_valid(fx))
	Input.action_release(&"soul_hand")

	# 朝左镜像：Sprite 用 flip_h（不带动子节点），锚点必须自行翻到左侧
	_player.facing = -1
	_player._start(&"soul_hand")
	for i in range(4):
		await get_tree().physics_frame
	var fx_left: SoulHandFxScript = _player.soul_hand_fx
	_check("朝左锚点镜像(x=%.0f<0, scale.x<0)" % (fx_left.position.x if fx_left != null else 999.0),
			fx_left != null and fx_left.position.x < 0.0 and fx_left.scale.x < 0.0)
	Input.action_release(&"soul_hand")
	print("[SHTEST] TOTAL %d/%d" % [_pass, _pass + _fail])
