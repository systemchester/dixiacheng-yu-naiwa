class_name GhostBladeFx
extends Node2D

## 鬼斩出刀刀光容器：两组真透明刀光各 6 帧，固定挂在奶蛙前方，普通（Normal）叠加。
## 素材 effect304 hardattackblade1/2，播放顺序 5,0,1,2,3,4；离线拼图见 tools/make_ghost_blade_fx.py。
##
## 组合原则（节点通）：
##   - 挂在 AnimatedSprite2D（sprite）下随身体/elevation 移动；sprite.flip_h 不带动子节点，
##     所以容器整体 scale.x=facing 镜像，锚点 x 也乘 facing（与 BloodBurstFx 同款）。
##   - 两层 Sprite2D 都是 Normal 混合（BLEND_MODE_MIX），真透明直通，不抠白不反解。
##   - 容器只负责「每层在第几帧、固定停在前方位」，不跟刀尖、不碰角色动画与伤害。

const FX1: SpriteFrames = preload("res://art/fx_ghost_blade1_frames.tres")
const FX2: SpriteFrames = preload("res://art/fx_ghost_blade2_frames.tres")
const ANIM1 := &"ghost_blade1"
const ANIM2 := &"ghost_blade2"
const FRAME_COUNT := 6

## 固定前方位（面朝右基准，局部坐标，原点=脚底中心）。
## 2026-11-24 用户拍板：特效始终处于奶蛙前方，不再逐帧跟随刀尖。
## 觉得偏了只调这一个常量：x 往前/往后，y 往上/往下。
const FRONT_OFFSET := Vector2(96.0, -78.0)

var _facing: int = 1
## 挂到 sprite 子节点（跟随身体与跳跃高度）。facing: 1=右 / -1=左。
static func spawn(sprite: Node2D, facing: int) -> GhostBladeFx:
	var fx := GhostBladeFx.new()
	sprite.add_child(fx)
	fx._facing = facing
	fx.scale = Vector2(float(facing), 1.0)
	fx.position = Vector2(FRONT_OFFSET.x * float(facing), FRONT_OFFSET.y)
	fx.z_index = 15
	FxTuner.apply(fx, &"ghost_blade", facing)
	return fx

func _ready() -> void:
	_play_layer(FX1, ANIM1)
	_play_layer(FX2, ANIM2)

func _play_layer(frames: SpriteFrames, clip: StringName) -> void:
	var layer := AnimatedSprite2D.new()
	layer.sprite_frames = frames
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(layer)
	preload("res://effects/pixel_fx.gd").play_clip(layer,clip,10.0/frames.get_animation_speed(clip))

## 出刀中允许转身（蓄力后松键前一直可读方向），同步镜像容器与前方位。
func set_facing(facing: int) -> void:
	if facing == _facing:
		return
	_facing = facing
	scale = Vector2(float(facing), 1.0)
	position = Vector2(FRONT_OFFSET.x * float(_facing), FRONT_OFFSET.y)
