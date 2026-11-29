extends Node2D

# 崩山裂地斩落地岩浆特效自测：
# 断言：资源段数/循环、基底末帧保持、血柱 1.6s 起 0.05s 一根共 30 根、
#       伤害回调 0.1s 一次共 15 次、抛石全程持续、3.1s 整体结束、
#       player 落地接线（earth_crush 出岩浆不出旧气浪 / slam 反之）。

const EarthLavaFx = preload("res://effects/earth_lava_fx.gd")
const SlamLandFx = preload("res://effects/slam_land_fx.gd")

var _pass := 0
var _fail := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[LAVAFX] PASS ", label)
	else:
		_fail += 1
		print("[LAVAFX] FAIL ", label)


class StubTarget extends Node2D:
	var hits: Array = []
	func receive_hit(damage: int, _dir: int, _launch: float = 0.0, _bleed: bool = false) -> void:
		hits.append(damage)


func _ready() -> void:
	# ---- 1) 资源结构 ----
	var bf: SpriteFrames = EarthLavaFx.BASE_FRAMES
	var rf: SpriteFrames = EarthLavaFx.ROCK_FRAMES
	var p1: SpriteFrames = EarthLavaFx.PILLAR1_FRAMES
	var p2: SpriteFrames = EarthLavaFx.PILLAR2_FRAMES
	_check("base 11帧@10fps不循环", bf.get_frame_count(&"default") == 11 \
		and is_equal_approx(bf.get_animation_speed(&"default"), 10.0) and not bf.get_animation_loop(&"default"))
	_check("rock 5帧循环", rf.get_frame_count(&"default") == 5 and rf.get_animation_loop(&"default"))
	_check("pillar1 7帧不循环", p1.get_frame_count(&"default") == 7 and not p1.get_animation_loop(&"default"))
	_check("pillar2 7帧不循环", p2.get_frame_count(&"default") == 7 and not p2.get_animation_loop(&"default"))

	# ---- 2) 时间轴驱动（手动 _tick，隔离真实时钟） ----
	var calls: Array = []
	var fx := EarthLavaFx.spawn(self, Vector2.ZERO, 1, Callable(func(origin: Vector2) -> void: calls.append(origin)))
	fx.set_process(false)  # 停真实时钟，全程手动驱动
	var base_node: AnimatedSprite2D = null
	for c in fx.get_children():
		if c is AnimatedSprite2D and c.sprite_frames == bf:
			base_node = c
	_check("基底子节点存在且在播", base_node != null and base_node.is_playing())

	var rock_counts := {}
	var pillar_at_155 := -1
	var pillar_at_165 := -1
	var dmg_at_165 := -1
	for i in range(320):
		fx._tick(0.01)  # t 0→3.20
		var tt: float = fx.t
		if pillar_at_155 < 0 and tt >= 1.55:
			pillar_at_155 = fx._pillar_spawned
		if pillar_at_165 < 0 and tt >= 1.65:
			pillar_at_165 = fx._pillar_spawned
			dmg_at_165 = fx._damage_ticks
		if tt >= 1.05 and tt < 1.55:
			rock_counts["mid"] = fx._count_rocks()
	rock_counts["end"] = fx._count_rocks()
	_check("基底播完前无血柱(1.55s=0)", pillar_at_155 == 0)
	_check("血柱1.6s准时开始(1.65s≥1)", pillar_at_165 >= 1)
	_check("伤害节拍同步(1.65s=1跳)", dmg_at_165 == 1)
	_check("血柱共30根", fx._pillar_spawned == 30)
	_check("伤害共15跳", fx._damage_ticks == 15)
	_check("每次伤害回调1个原点", calls.size() == 15 and calls[0] == fx.global_position)
	_check("抛石中段持续存在", rock_counts.get("mid", 0) > 0)
	_check("抛石持续到结束段", rock_counts.get("end", 0) > 0)
	_check("3.1s整体结束自毁", fx.is_queued_for_deletion())

	# ---- 3) player 落地接线 ----
	var packed := load("res://arena/main.tscn") as PackedScene
	var main := packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var p = main.get_node("Actors/Player")
	var stub := StubTarget.new()
	stub.add_to_group(&"fighter_targets")
	main.add_child(stub)

	# earth_crush 落地 → 出岩浆 + 不出旧气浪
	p._start(&"earth_crush")
	p.slam_launched = true
	p.elevation = 0.001
	p.lift_speed = -1000.0
	p.slam_land_hold = 0.0
	p.elapsed = 0.5
	var lava_before := _count_fx(EarthLavaFx)
	var slamfx_before := _count_fx(SlamLandFx)
	p._slam_motion(Vector2.ZERO, 0.016)
	var lava_after := _count_fx(EarthLavaFx)
	var slamfx_after := _count_fx(SlamLandFx)
	_check("崩山裂地斩落地出岩浆", lava_after == lava_before + 1)
	_check("崩山裂地斩落地不出旧气浪", slamfx_after == slamfx_before)
	var lava_fx: EarthLavaFx = _last_fx(EarthLavaFx)
	_check("岩浆伤害回调已绑定", lava_fx != null and lava_fx.damage_cb.is_valid())
	# 回调真实结算：stub 摆到伤害原点旁（strike_area 按水平距离判定），应收到 _damage(8)
	stub.global_position = lava_fx.global_position + Vector2(60.0, 0.0)
	lava_fx.damage_cb.call(lava_fx.global_position)
	print("[LAVAFX] DEBUG stub_hits=", stub.hits, " expect=", p._damage(8), " stub_pos=", stub.global_position, " origin=", lava_fx.global_position)
	_check("血柱伤害经strike_area落地", stub.hits.size() == 1 and stub.hits[0] == p._damage(8))

	# slam 落地 → 出旧气浪 + 不出岩浆
	p._start(&"slam")
	p.slam_launched = true
	p.elevation = 0.001
	p.lift_speed = -1000.0
	p.slam_land_hold = 0.0
	p.elapsed = 0.3
	var lava_b2 := _count_fx(EarthLavaFx)
	var slamfx_b2 := _count_fx(SlamLandFx)
	p._slam_motion(Vector2.ZERO, 0.016)
	print("[LAVAFX] DEBUG slam action=", p.action, " launched=", p.slam_launched, " hold=", p.slam_land_hold, " slamfx=", slamfx_b2, "->", _count_fx(SlamLandFx))
	# SlamLandFx.spawn 一次生成翼+角两个实例 → 计数 +2
	_check("崩山击落地出旧气浪", _count_fx(SlamLandFx) == slamfx_b2 + 2)
	_check("崩山击落地不出岩浆", _count_fx(EarthLavaFx) == lava_b2)

	print("[LAVAFX] TOTAL pass=%d fail=%d" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _count_fx(kind) -> int:
	var n := 0
	for c in get_tree().current_scene.get_children():
		if is_instance_valid(c) and c.get_script() == kind:
			n += 1
	return n


func _last_fx(kind) -> Node:
	var found: Node = null
	for c in get_tree().current_scene.get_children():
		if is_instance_valid(c) and c.get_script() == kind:
			found = c
	return found
