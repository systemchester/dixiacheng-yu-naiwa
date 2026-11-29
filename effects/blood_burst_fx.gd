class_name BloodBurstFx
extends Node2D

## 血之狂暴起手血光容器：10 帧真透明特效，跟随 focus 本体一次播完自动销毁。
## 数据源 effect313 blood-start（0-9.png 真透明直通 + 0.gif 帧位），离线拼图见 tools/make_blood_burst_fx.py。
##
## 挂点语义（用户 2026-11-24 明确）：血光逻辑上跟在奶蛙左手。
## 图集每帧是 184x144 逻辑画布，血光质心由 GIF 还原：
##   frame0 质心 (71,73) → frame9 质心 (125,72)，即血从手心冒出向右上飘走。
## 锚点选择（用户 2026-11-24 实机反馈改）：以「最后一帧 frame9 红滴质心」对齐手，
##   而不是首帧。这样末帧红点正好落在手部；相对旧锚点整条序列左移 54px（125-71）。
## 容器必须整体镜像（scale.x=facing）：Sprite 的 flip_h 不带动子节点，
## 若只靠 flip_h 或只翻锚点，朝左时血光会飘向错误一侧（节点通组合原则）。

const FRAMES: SpriteFrames = preload("res://art/fx_blood_burst_frames.tres")
## 锚点质心（画布内坐标）：末帧 frame9 红滴的 gif_centroid ≈ (125.07, 71.56)。
## 对齐到容器原点（拳头），末帧红点落在手上。
const ANCHOR_CENTROID := Vector2(125.0, 72.0)
## 每帧画布中心（184x144 / 2）。
const CANVAS_CENTER := Vector2(92.0, 72.0)

var _sprite: AnimatedSprite2D
var _finished: bool = false

## 挂到 Sprite 子节点（跟随身体与跳跃高度）。
## hand_offset: 拳头在 Sprite 局部的坐标（朝右基准）；facing: 1=右 / -1=左。
static func spawn(sprite: Node2D, hand_offset: Vector2, facing: int) -> BloodBurstFx:
	var fx := BloodBurstFx.new()
	sprite.add_child(fx)
	# 容器原点放在拳头，整体按 facing 镜像；子节点内部再按末帧质心把血滴挪到手上
	fx.position = Vector2(hand_offset.x * float(facing), hand_offset.y)
	fx.scale = Vector2(float(facing), 1.0)
	fx.z_index = 16
	FxTuner.apply(fx, &"blood_burst", facing)
	return fx

func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = FRAMES
	_sprite.centered = true
	# 末帧红滴质心对齐容器原点（拳头）：position = 画布中心 - 末帧质心
	# 旧值 FRAME0_CENTROID(71,73) -> (21,-1)；现 ANCHOR_CENTROID(125,72) -> (-33,0)，整条序列左移 54px
	_sprite.position = CANVAS_CENTER - ANCHOR_CENTROID
	_sprite.animation = &"blood_burst"
	add_child(_sprite)
	preload("res://effects/pixel_fx.gd").play_clip(_sprite)
	_sprite.animation_finished.connect(_on_finished)

func _on_finished() -> void:
	if _finished:
		return
	_finished = true
	queue_free()
