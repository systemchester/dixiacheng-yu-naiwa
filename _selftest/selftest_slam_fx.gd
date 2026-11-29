extends Node2D

## 崩山击落地特效自测：资源接入、翼/角双节点、上下拼合、facing 镜像、锚点、播完自毁、真落地触发。

const SlamLandFx = preload("res://effects/slam_land_fx.gd")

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
	print("[SLAMFX] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _fx_nodes() -> Array[AnimatedSprite2D]:
	var found: Array[AnimatedSprite2D] = []
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is SlamLandFx:
			found.append(node as AnimatedSprite2D)
		for child in node.get_children():
			stack.append(child)
	return found

func _find_anim(anim: StringName) -> AnimatedSprite2D:
	for node in _fx_nodes():
		if node.animation == anim:
			return node
	return null

func _wait_for(cond: Callable, frames: int = 240) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _run() -> void:
	# 1. 直接 spawn：双节点、资源、上下拼合、镜像、锚点
	var player_pos: Vector2 = _player.global_position
	SlamLandFx.spawn(self, player_pos, 1)
	var nodes := _fx_nodes()
	_check("生成两个特效节点(翼+角)", nodes.size() == 2)
	var wing := _find_anim(&"wing")
	var horn := _find_anim(&"horn")
	_check("翼组存在且 6 帧 @18fps", wing != null and wing.sprite_frames.get_frame_count(&"wing") == 6 and is_equal_approx(wing.sprite_frames.get_animation_speed(&"wing"), 18.0))
	_check("角组存在且 6 帧 @18fps", horn != null and horn.sprite_frames.get_frame_count(&"horn") == 6 and is_equal_approx(horn.sprite_frames.get_animation_speed(&"horn"), 18.0))
	_check("GPU 序列使用正常混合", wing != null and wing.material is ShaderMaterial and wing.material.shader == preload("res://effects/pixel_sequence.gdshader"))
	_check("翼角同步横向展开", wing != null and horn != null and wing.scale.is_equal_approx(Vector2(1.2,1.0)) and horn.scale == wing.scale)
	_check("朝右不翻转", wing != null and horn != null and not wing.flip_h and not horn.flip_h)
	_check("正在播放", wing != null and horn != null and wing.is_playing() and horn.is_playing())
	# 锚点：角 = 脚点 + facing*85 + (0,-58-40)；翼 = 脚点 + facing*85 + (0,-58+50)
	var expect_wing := player_pos + Vector2(SlamLandFx.BLADE_MID_OFFSET.x, SlamLandFx.BLADE_MID_OFFSET.y + SlamLandFx.WING_OFFSET.y)
	var expect_horn := player_pos + Vector2(SlamLandFx.BLADE_MID_OFFSET.x, SlamLandFx.BLADE_MID_OFFSET.y + SlamLandFx.HORN_OFFSET.y)
	_check("角组落点=刀中段上方", horn != null and horn.global_position.is_equal_approx(expect_horn))
	_check("翼组落点=刀中段下方", wing != null and wing.global_position.is_equal_approx(expect_wing))
	_check("角在上翼在下(上下拼合)", wing != null and horn != null and horn.global_position.y < wing.global_position.y)
	_check("两组同轴(x 对齐)", wing != null and horn != null and is_equal_approx(wing.global_position.x, horn.global_position.x))
	# 2. 朝左镜像：x 取反、flip_h 翻转、y 不变
	SlamLandFx.spawn(self, player_pos, -1)
	nodes = _fx_nodes()
	_check("朝左也生成两个节点", nodes.size() == 4)
	var flipped: int = nodes.filter(func(n: AnimatedSprite2D) -> bool: return n.flip_h).size()
	_check("朝左全部翻转", flipped == 2)
	var wing_l := _find_anim(&"wing")
	_check("朝左 x 镜像", wing_l != null and wing_l.global_position.is_equal_approx(Vector2(2.0 * player_pos.x - expect_wing.x, expect_wing.y)))
	# 3. 播完自毁（6帧@18fps≈0.333s）
	await get_tree().create_timer(0.55).timeout
	_check("播完全部自毁", _fx_nodes().is_empty())
	# 4. 真落地触发：构造「已起跳下落中」状态，走真实 _slam_motion 落地分支
	_player._start(&"slam")
	_player.facing = 1
	_player.slam_launched = true
	_player.elevation = 1.0
	_player.lift_speed = -300.0
	_player._slam_motion(Vector2.ZERO, 0.016)
	var saw_wing := await _wait_for(func(): return _find_anim(&"wing") != null, 10)
	var saw_horn := await _wait_for(func(): return _find_anim(&"horn") != null, 10)
	_check("真实落地触发翼组", saw_wing)
	_check("真实落地触发角组", saw_horn)
	if saw_wing and saw_horn:
		var land_wing := _find_anim(&"wing")
		var land_expect: Vector2 = _player.global_position + Vector2(SlamLandFx.BLADE_MID_OFFSET.x, SlamLandFx.BLADE_MID_OFFSET.y + SlamLandFx.WING_OFFSET.y)
		_check("落地特效锚定角色脚点前方", land_wing.global_position.is_equal_approx(land_expect))
	var cleaned := await _wait_for(func(): return _fx_nodes().is_empty(), 240)
	_check("落地特效播完清空", cleaned)
	print("[SLAMFX] TOTAL %d/%d" % [_pass, _pass + _fail])
