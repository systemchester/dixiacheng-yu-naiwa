class_name EruptionFx
extends AnimatedSprite2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 怒气爆发特效：图集 6 列 × 2 行，每帧 512×512，共 12 帧透明底序列帧。
## 调用方式保持不变：EruptionFx.spawn(parent, where)，where 为角色脚下坐标。

const FRAMES: SpriteFrames = preload("res://art/fx_eruption_frames.tres")
## 单帧 512px 压到约 230px，和角色约 150px 的身高相称；要改大小只动这里。
const DISPLAY_SCALE: float = 0.8
## 图集里特效下沿约在 y=500，纹理中心是 y=256，偏移 -244 让脚下对齐角色原点。
const OFFSET := Vector2(0.0, 256.0 - 500.0)


static func spawn(parent: Node, where: Vector2) -> EruptionFx:
	var fx: EruptionFx = EruptionFx.new()
	parent.add_child(fx)
	fx.sprite_frames = FRAMES
	fx.animation = &"eruption"
	fx.centered = true
	fx.offset = OFFSET
	fx.scale = Vector2(DISPLAY_SCALE, DISPLAY_SCALE)
	fx.z_index = 15
	fx.global_position = where
	fx.animation_finished.connect(fx.queue_free)
	PixelFX.play_clip(fx)
	FxTuner.apply(fx, &"eruption", 1)
	return fx
