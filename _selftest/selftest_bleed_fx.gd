extends Node2D

## 出血异常特效自测（2026-11-24）：
## 1) 资源层：两套动画 5/7 帧、15fps、非循环、纹理真透明来源
## 2) 挂接层：命中出血首跳即放一套、每跳各放一次、显式关闭出血不放
## 3) 表现层：随机两套、挂 Body 子节点、颈部换算、朝向镜像、播完自毁

const DummyScene = preload("res://arena/dummy.tscn")
const Frames: SpriteFrames = preload("res://art/fx_bleed_frames.tres")
const BleedFxScript = preload("res://effects/bleed_fx.gd")

var _pass: int = 0
var _fail: int = 0
var _dummy: Node = null

func _ready() -> void:
	_run.call_deferred()

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[BLEEDFX] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _fxs() -> Array:
	var out: Array = []
	if _dummy == null or _dummy.art == null:
		return out
	for child in _dummy.art.get_children():
		if child.get_script() == BleedFxScript:
			out.append(child)
	return out

func _run() -> void:
	# ---------- 1) 资源层 ----------
	_check("bleed_1 存在且 5 帧", Frames.has_animation(&"bleed_1") and Frames.get_frame_count(&"bleed_1") == 5)
	_check("bleed_2 存在且 7 帧", Frames.has_animation(&"bleed_2") and Frames.get_frame_count(&"bleed_2") == 7)
	_check("bleed_1 15fps", is_equal_approx(Frames.get_animation_speed(&"bleed_1"), 15.0))
	_check("bleed_2 15fps", is_equal_approx(Frames.get_animation_speed(&"bleed_2"), 15.0))
	_check("两套均非循环", not Frames.get_animation_loop(&"bleed_1") and not Frames.get_animation_loop(&"bleed_2"))
	var t0 := Frames.get_frame_texture(&"bleed_1", 0)
	var t6 := Frames.get_frame_texture(&"bleed_2", 6)
	_check("两套出血使用同一图集的独立区域", t0 is AtlasTexture and t6 is AtlasTexture and t0.atlas == t6.atlas and t0.region != t6.region)
	var enemy_script := load("res://world/enemy.gd") as GDScript
	_check("敌人继承 dummy（挂接覆盖地下城）", enemy_script != null and enemy_script.get_base_script() == load("res://arena/dummy.gd"))

	# ---------- 2) 挂接层 ----------
	_dummy = DummyScene.instantiate()
	add_child(_dummy)
	await get_tree().process_frame

	_check("无出血基线为 0 个特效", _fxs().is_empty())
	_dummy.receive_hit(10, 1, 0.0, false)
	_check("显式关闭出血不放特效", _fxs().is_empty())

	_dummy.receive_hit(12, 1)
	var spawned := _fxs()
	_check("命中出血首跳放 1 套", spawned.size() == 1)
	if spawned.is_empty():
		print("[BLEEDFX] TOTAL %d/%d" % [_pass, _pass + _fail])
		get_tree().quit(1)
		return
	var fx = spawned[0]
	_check("随机选中两套之一", fx.chosen_animation == &"bleed_1" or fx.chosen_animation == &"bleed_2")
	_check("挂为 Body 子节点", fx.get_parent() == _dummy.art)
	# 颈部换算：art.scale=1.65（dummy.tscn），hit_height=138，NECK_RATIO=0.8
	_check("颈部锚点=(-138*0.8/1.65)", is_equal_approx(fx.position.y, -138.0 * 0.8 / 1.65) and is_equal_approx(fx.position.x, 0.0))
	_check("朝向容器 scale.x = sway_dir", is_equal_approx(fx.scale.x, float(_dummy.sway_dir)))
	_check("z_index=12 盖住身体", fx.z_index == 12)
	var spr := fx.get_child(0) as AnimatedSprite2D
	_check("子节点 AnimatedSprite2D 播放选中动画", spr != null and spr.animation == fx.chosen_animation and spr.is_playing())

	# 播完自动销毁
	if spr != null:
		spr.emit_signal("animation_finished")
		await get_tree().process_frame
	_check("播完自动销毁", not is_instance_valid(fx))

	# 每跳各放一次：直接触发三次跳伤，每次都应新增一套
	var counts: Array[int] = []
	for i in range(3):
		_dummy._bleed_hit()
		counts.append(_fxs().size())
		for f in _fxs():
			f.queue_free()
		await get_tree().process_frame
	_check("每跳各放 1 套（3 跳→1,1,1）", counts == [1, 1, 1])

	# 随机覆盖：40 次 spawn 两套都应出现
	var seen: Dictionary = {}
	var many: Array = []
	for i in range(40):
		var f = BleedFxScript.spawn(_dummy.art, 138.0, 1)
		many.append(f)
		seen[f.chosen_animation] = true
	_check("随机两套均出现", seen.size() == 2)
	# 朝左镜像
	var left = BleedFxScript.spawn(_dummy.art, 138.0, -1)
	_check("朝左容器 scale.x=-1（整体镜像）", is_equal_approx(left.scale.x, -1.0))
	many.append(left)
	for f in many:
		f.queue_free()

	print("[BLEEDFX] TOTAL %d/%d" % [_pass, _pass + _fail])
	get_tree().quit(0 if _fail == 0 else 1)
