class_name SoulGraspFx
extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 噬魂封魔斩视觉容器：挂在玩家 Sprite 下（跟随身体），随 facing 整体镜像。
## 吸取阶段 = 鬼手（黑底加色）+ 漩涡 + 红光球 叠在手部位置；
##            五条红弧线在手的前方从小到大排开、相邻重叠、循环播放；
## 斩击时刻 = 收掉全部吸取视觉，在角色前方播放一次斩击爆发图，播完自毁。

const GHOST_TEXTURE: Texture2D = preload("res://art/fx_soul_hand.png")
const SWIRL_FRAMES: SpriteFrames = preload("res://art/fx_soul_swirl_frames.tres")
const ORB_FRAMES: SpriteFrames = preload("res://art/fx_soul_orb_frames.tres")
const ARCS_FRAMES: SpriteFrames = preload("res://art/fx_soul_arcs_frames.tres")
const SLASH_FRAMES: SpriteFrames = preload("res://art/fx_soul_slash_frames.tres")

## 五段弧线缩放：第一段对齐鬼手图宽（63/106 ≈ 0.6），逐段放大到原始大小。
const ARC_SCALES: Array[float] = [0.6, 0.7, 0.8, 0.9, 1.0]
const ARC_STEP := 55.0          # 相邻弧线中心间距（106 宽 → 重叠约 1/3）
const ARC_Y := 0.0              # 弧线与鬼手同高
const SWIRL_SCALE := 1.0        # 漩涡 95×88
const ORB_SCALE := 1.0          # 红光球 140×140
const BURST_SCALE := 0.8        # 斩击爆发 426×310 ×0.8 ≈ 341px
const BURST_OFFSET := Vector2(90.0, -10.0)   # 斩击爆发落点（原点=拳头(54,-99)：前方约胸口高度）

var _player: Node = null            # 用于每帧同步 facing 镜像
var _base_x := 0.0                  # 锚点基准 x（Sprite 局部，朝右值）；每帧按 facing 镜像
var _absorb_root: Node2D = null     # 吸取阶段全部图层（斩击时整体隐藏）


static func spawn(parent: Node, where: Vector2, facing: int, player: Node) -> SoulGraspFx:
	var fx: SoulGraspFx = SoulGraspFx.new()
	parent.add_child(fx)
	# Sprite 用 flip_h 翻转（不带动子节点），锚点必须自行按 facing 镜像
	fx.position = Vector2(where.x * facing, where.y)
	fx.scale = Vector2(facing, 1.0)
	fx.z_index = 14
	fx._player = player
	var cfg: Dictionary = FxTuner.get_override(&"soul_grasp")
	var off: Vector2 = cfg.get("offset", where) if not cfg.is_empty() else where
	fx.position = Vector2(off.x * facing, off.y)
	fx._base_x = off.x
	FxTuner.apply(fx, &"soul_grasp", facing)
	if not cfg.is_empty():
		fx.position = Vector2(off.x * facing, off.y)
	return fx


func _ready() -> void:
	_absorb_root = Node2D.new()
	add_child(_absorb_root)
	# 鬼手：黑底已在图集里按亮度反解成透明（黑→alpha 0），正常混合；
	# 黑底特效垫底——z -15 抵消容器 +14，有效 z=-1 画到角色身体底下。
	var hand := Sprite2D.new()
	hand.texture = GHOST_TEXTURE
	hand.z_index = -15
	_absorb_root.add_child(hand)
	# 漩涡：叠在鬼手上循环
	var swirl := AnimatedSprite2D.new()
	swirl.sprite_frames = SWIRL_FRAMES
	swirl.animation = &"swirl"
	swirl.scale = Vector2.ONE * SWIRL_SCALE
	_absorb_root.add_child(swirl)
	PixelFX.play_clip(swirl)
	# 红光球：叠在鬼手上循环
	var orb := AnimatedSprite2D.new()
	orb.sprite_frames = ORB_FRAMES
	orb.animation = &"orb"
	orb.scale = Vector2.ONE * ORB_SCALE
	_absorb_root.add_child(orb)
	PixelFX.play_clip(orb)
	# 五条弧线：从小到大向右排开、相互重叠、循环
	for i in ARC_SCALES.size():
		var arc := AnimatedSprite2D.new()
		arc.sprite_frames = ARCS_FRAMES
		arc.animation = &"arcs"
		arc.scale = Vector2.ONE * ARC_SCALES[i]
		arc.position = Vector2(i * ARC_STEP, ARC_Y)
		_absorb_root.add_child(arc)
		PixelFX.play_clip(arc)


func _process(_delta: float) -> void:
	# 面朝方向镜像：内容 scale.x 翻转 + 锚点 x 翻到手的那一侧
	if _player != null:
		scale.x = _player.facing
		position.x = _base_x * _player.facing


## 斩击时刻：吸取视觉整体退场，前方播放一次斩击爆发，播完整个容器自毁。
func play_slash() -> void:
	if _absorb_root != null:
		_absorb_root.visible = false
	var burst := AnimatedSprite2D.new()
	burst.sprite_frames = SLASH_FRAMES
	burst.animation = &"slash"
	burst.scale = Vector2.ONE * BURST_SCALE
	burst.position = BURST_OFFSET
	burst.animation_finished.connect(queue_free)
	add_child(burst)
	PixelFX.play_clip(burst)


## 被打断时直接退场（不出爆发）。
func abort() -> void:
	queue_free()
