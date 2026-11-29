extends Node2D

## 崩山击/崩山裂地斩 动画帧序自测（动画二次修改后规格，与 selftest_slam_frames 同口径）：
##   slam：F94→F97 起跳 4 帧 → 空中保持 F66 直到落地 → 落地保持 F69 3 帧 → 回 idle。
##   earth_crush：F151×7 起手 → F95/F96/F97 起跳 → 空中 F66（上升维持 F97）→ 落地 F69。
## 同时验证 tres 帧号映射（region 对表）。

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
	print("[SLAMANIM] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _region_of(anim: StringName, idx: int) -> Rect2:
	var tex := _player.sprite.sprite_frames.get_frame_texture(anim, idx) as AtlasTexture
	return tex.region if tex != null else Rect2()

func _pose_at(action: StringName, elapsed_set: float, elevation: float, lift: float) -> int:
	# 构造「已起跳在空中」状态，直接步进一帧 _slam_motion，读回当前姿势帧
	_player._start(action)
	_player.facing = 1
	_player.slam_launched = true
	_player.elevation = elevation
	_player.lift_speed = lift
	_player.elapsed = elapsed_set
	_player._slam_motion(Vector2.ZERO, 0.016)
	return _player.sprite.frame

func _run() -> void:
	var sf: SpriteFrames = _player.sprite.sprite_frames
	# 1. tres 帧序列与帧号映射
	_check("slam 动画 6 帧", sf.get_frame_count(&"slam") == 6)
	_check("earth_crush 动画 12 帧（7 起手+3 起跳+空中+落地）", sf.get_frame_count(&"earth_crush") == 12)
	_check("slam 帧0=F94 region(710,1390,119,119)", _region_of(&"slam", 0).is_equal_approx(Rect2(710, 1390, 119, 119)))
	_check("slam 帧4=F66 region(905,745,185,145)", _region_of(&"slam", 4).is_equal_approx(Rect2(905, 745, 185, 145)))
	_check("slam 帧5=F69 region(1536,745,212,104)", _region_of(&"slam", 5).is_equal_approx(Rect2(1536, 745, 212, 104)))
	_check("earth_crush 帧7 与 slam 帧1 同为 F95（起跳首帧）", _region_of(&"earth_crush", 7).is_equal_approx(_region_of(&"slam", 1)))
	_check("earth_crush 帧0-6 同帧(F151 起手×7)", _region_of(&"earth_crush", 0).is_equal_approx(_region_of(&"earth_crush", 3)) and _region_of(&"earth_crush", 3).is_equal_approx(_region_of(&"earth_crush", 6)))
	# 2. slam 空中帧序探针（lift=0 不落地）
	_check("slam 起跳首帧=F94", _pose_at(&"slam", 0.05, 60.0, 0.0) == 0)
	_check("slam 起跳中段=F96", _pose_at(&"slam", 0.12, 60.0, 0.0) == 2)
	_check("slam 空中保持=F66", _pose_at(&"slam", 0.40, 60.0, 0.0) == 4)
	_check("slam 空中长时间仍=F66(不提前出F69)", _pose_at(&"slam", 1.20, 60.0, 0.0) == 4)
	# 3. slam 落地：F69 保持——按 1/18s 步进数 F69 占用的帧数（落地帧在内共 3 帧）
	var land_frame: int = _pose_at(&"slam", 0.50, 0.01, -50.0)
	_check("slam 落地=F69", land_frame == 5)
	var land_renders: int = 0
	for i in range(10):
		if _player.action != &"slam":
			break
		_player._slam_motion(Vector2.ZERO, 1.0 / 18.0)
		land_renders += 1
	_check("slam 落地后保持 F69 共 3 帧", land_renders == 3)
	# 4. earth_crush 探针：起手 F151×7 → 起跳 F95 → 上升维持 F97 → 下落 F66 → 落地 F69
	_check("earth_crush 起手阶段=F151", _pose_at(&"earth_crush", 0.05, 60.0, 0.0) == 0)
	_check("earth_crush 起跳首帧=F95(idx7)", _pose_at(&"earth_crush", 0.42, 60.0, 60.0) == 7)
	_check("earth_crush 上升维持=F97(idx9)", _pose_at(&"earth_crush", 0.60, 60.0, 60.0) == 9)
	_check("earth_crush 下落=F66(idx10)", _pose_at(&"earth_crush", 0.60, 60.0, -10.0) == 10)
	_check("earth_crush 落地=F69(idx11)", _pose_at(&"earth_crush", 0.50, 0.01, -50.0) == 11)
	# 5. 短按/长按前跳速度比 = 1:1.5
	_player._start(&"slam")
	_player.facing = 1
	_player.slam_launched = true
	_player.elevation = 60.0
	_player.lift_speed = 0.0
	_player.elapsed = 0.5
	_player.action_held_time = 0.0
	_player._slam_motion(Vector2.ZERO, 0.016)
	var short_speed: float = _player.velocity.x
	_player.action_held_time = 0.5
	_player._slam_motion(Vector2.ZERO, 0.016)
	var long_speed: float = _player.velocity.x
	_check("短按前跳 1 倍速", short_speed > 0.0 and is_equal_approx(short_speed, _player.walk_speed))
	_check("长按前跳 1.5 倍速", is_equal_approx(long_speed, _player.walk_speed * 1.5))
	print("[SLAMANIM] TOTAL %d/%d" % [_pass, _pass + _fail])
