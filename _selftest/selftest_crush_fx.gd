extends Node2D

# 崩山裂地斩武器特效层自测：
# fx 资源段齐全 → 本体各阶段驱动 fx 段切换（charge/up0/up1/up2/fall/land）
# → 离开技能隐藏 → 崩山击不触发该特效层。

var _pass := 0
var _fail := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[CRUSHFX] PASS ", label)
	else:
		_fail += 1
		print("[CRUSHFX] FAIL ", label)

func _state(p, action: StringName, elapsed: float, lift: float) -> void:
	p._start(action)
	p.slam_launched = true
	p.elevation = 60.0
	p.lift_speed = lift
	p.slam_land_hold = 0.0
	p.elapsed = elapsed

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	var main := packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var p = main.get_node("Actors/Player")

	# 1) 资源段结构
	var sf: SpriteFrames = load("res://art/fx_crush_blade_frames.tres") as SpriteFrames
	_check("fx tres 段齐全", sf.has_animation(&"charge") and sf.has_animation(&"up0") \
		and sf.has_animation(&"up1") and sf.has_animation(&"up2") \
		and sf.has_animation(&"fall") and sf.has_animation(&"land"))
	_check("charge=8帧 land=7帧 up/fall=单帧", sf.get_frame_count(&"charge") == 8 \
		and sf.get_frame_count(&"land") == 7 and sf.get_frame_count(&"up0") == 1 \
		and sf.get_frame_count(&"fall") == 1)

	# 2) 准备段 → charge 可见
	_state(p, &"earth_crush", 0.1, 0.0)
	p.slam_launched = false  # prep 阶段未起跳
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("准备段 fx=charge 可见", p._crush_fx != null and p._crush_fx.visible \
		and p._crush_fx.animation == &"charge")

	# 3) 空中上升三帧 → up0/up1/up2
	_state(p, &"earth_crush", 7.0 / 18.0 + 0.02, 467.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("起跳F95 → fx=up0", p._crush_fx.visible and p._crush_fx.animation == &"up0")
	_state(p, &"earth_crush", 8.0 / 18.0 + 0.02, 467.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("F96 → fx=up1", p._crush_fx.visible and p._crush_fx.animation == &"up1")
	_state(p, &"earth_crush", 0.6, 467.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("升空维持F97 → fx=up2", p._crush_fx.visible and p._crush_fx.animation == &"up2")

	# 4) 下落 → fall
	_state(p, &"earth_crush", 0.6, -300.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("下落F66 → fx=fall", p._crush_fx.visible and p._crush_fx.animation == &"fall")

	# 5) 落地 → land；离开技能 → 隐藏
	p.elevation = 0.001
	p.lift_speed = -1000.0
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("落地 → fx=land", p._crush_fx.visible and p._crush_fx.animation == &"land")
	p._start(&"idle")
	_check("离开技能 → fx 隐藏", not p._crush_fx.visible)

	# 6) 崩山击不触发该特效层
	_state(p, &"slam", 0.5, 0.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("崩山击不亮 fx", not p._crush_fx.visible)

	print("[CRUSHFX] TOTAL pass=%d fail=%d" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)
