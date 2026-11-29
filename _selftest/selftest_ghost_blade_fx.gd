extends Node2D

## 鬼斩刀光特效自测（2026-11-24）：
## 1) 资源层：两组各 6 帧 / 10fps / 非循环 / 播放顺序 5,0,1,2,3,4 的图集横排
## 2) 本体层：ghost_slash 动画 = F135,136,137,138,139,140,140,140（8帧@10fps），蓄力保持首帧 F135
## 3) 挂载层：出刀命中生成 GhostBladeFx，两层挂 sprite、固定挂奶蛙前方、整体镜像、打断回收

const PlayerScene = preload("res://actors/player.tscn")
const Fx1Frames: SpriteFrames = preload("res://art/fx_ghost_blade1_frames.tres")
const Fx2Frames: SpriteFrames = preload("res://art/fx_ghost_blade2_frames.tres")
const FighterFrames: SpriteFrames = preload("res://art/fighter_frames.tres")
const GhostBladeFx = preload("res://effects/ghost_blade_fx.gd")

var _pass: int = 0
var _fail: int = 0
var _player: Node = null

func _ready() -> void:
	_run.call_deferred()

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[GHOSTFXTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _run() -> void:
	# ---------- 1) 资源层 ----------
	_check("特效1 6 帧", Fx1Frames.get_frame_count(&"ghost_blade1") == 6)
	_check("特效2 6 帧", Fx2Frames.get_frame_count(&"ghost_blade2") == 6)
	_check("特效1 动画名 ghost_blade1", Fx1Frames.has_animation(&"ghost_blade1"))
	_check("特效2 动画名 ghost_blade2", Fx2Frames.has_animation(&"ghost_blade2"))
	_check("特效1 10fps", is_equal_approx(Fx1Frames.get_animation_speed(&"ghost_blade1"), 10.0))
	_check("特效2 10fps", is_equal_approx(Fx2Frames.get_animation_speed(&"ghost_blade2"), 10.0))
	_check("特效1 非循环", Fx1Frames.get_animation_loop(&"ghost_blade1") == false)
	_check("特效2 非循环", Fx2Frames.get_animation_loop(&"ghost_blade2") == false)
	# 画布尺寸 189x133 / 205x149，6 帧横排无重叠
	var t10 := Fx1Frames.get_frame_texture(&"ghost_blade1", 0) as AtlasTexture
	var t15 := Fx1Frames.get_frame_texture(&"ghost_blade1", 5) as AtlasTexture
	var t20 := Fx2Frames.get_frame_texture(&"ghost_blade2", 0) as AtlasTexture
	_check("特效1 画布 189x133", is_equal_approx(t10.region.size.x, 189.0) and is_equal_approx(t10.region.size.y, 133.0))
	_check("特效2 画布 205x149", is_equal_approx(t20.region.size.x, 205.0) and is_equal_approx(t20.region.size.y, 149.0))
	_check("特效1 6帧横排无重叠", is_equal_approx(t15.region.position.x, 189.0 * 5.0))

	# ---------- 2) 本体层 ----------
	_check("ghost_slash 动画存在", FighterFrames.has_animation(&"ghost_slash"))
	_check("ghost_slash 8 帧", FighterFrames.get_frame_count(&"ghost_slash") == 8)
	_check("ghost_slash 10fps", is_equal_approx(FighterFrames.get_animation_speed(&"ghost_slash"), 10.0))
	# region.x 对照 F 号：F135=228 F136=373 F137=543 F138=670 F139=807 F140=924
	var expect_x: Array[float] = [228, 373, 543, 670, 807, 924, 924, 924]
	var got_x: Array[float] = []
	for i in range(8):
		var t := FighterFrames.get_frame_texture(&"ghost_slash", i) as AtlasTexture
		got_x.append(t.region.position.x)
	_check("ghost_slash 帧序列 = F135,136,137,138,139,140,140,140", got_x == expect_x)

	# ---------- 3) 挂载层 ----------
	_player = PlayerScene.instantiate()
	add_child(_player)
	await get_tree().process_frame

	# 直接 spawn 特效容器验证锚点与镜像（不依赖战斗时序）
	var fx := GhostBladeFx.spawn(_player.sprite, 1)
	await get_tree().process_frame
	_check("特效挂到 sprite 子节点", fx.get_parent() == _player.sprite)
	_check("两层子 Sprite2D", fx.get_child_count() == 2)
	for layer: AnimatedSprite2D in fx.get_children():
		var mat := layer.material as ShaderMaterial
		_check("普通混合的 GPU 刀光按六帧、10fps 播放", mat != null and mat.shader == preload("res://effects/pixel_sequence.gdshader") and mat.get_shader_parameter("count") == 6 and is_equal_approx(mat.get_shader_parameter("rate"),10.0))
	_check("朝右锚点固定在前方", fx.position == Vector2(96,-78) and fx.scale.x == 1.0)

	# 镜像：set_facing(-1) 后 scale.x=-1，前方位 x 取反、y 不变
	fx.set_facing(-1)
	_check("朝左 scale.x=-1", is_equal_approx(fx.scale.x, -1.0))
	_check("朝左锚点 x 取反 (-96)", is_equal_approx(fx.position.x, -96.0))
	_check("朝左锚点 y 不变", is_equal_approx(fx.position.y, -78.0))
	fx.queue_free()
	await get_tree().process_frame

	# 打断回收：进 ghost_slash 后被打断，ghost_cut_fx 应被清掉
	_player._start(&"ghost_slash")
	_player.ghost_cut_fx = GhostBladeFx.spawn(_player.sprite, 1)
	await get_tree().process_frame
	_player._start(&"down")
	await get_tree().process_frame
	_check("离开鬼斩时回收特效", _player.ghost_cut_fx == null)

	_player.queue_free()
	print("[GHOSTFXTEST] pass=%d fail=%d" % [_pass, _fail])
	get_tree().quit(1 if _fail else 0)
