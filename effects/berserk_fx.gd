class_name BerserkFx
extends AnimatedSprite2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 暴走（frenzy）触发特效：DNF 官方红环（effect306/b-01.img），白底减色层已反解为透明底。
## 图集 6 帧横排，每帧 303×145，10fps（原 gif 100ms/帧），播放一次后自毁。
## 调用方式与 EruptionFx 一致：BerserkFx.spawn(parent, where)，where 为角色脚下坐标。

const FRAMES: SpriteFrames = preload("res://art/fx_berserk_frames.tres")
## 原环峰值宽 284px，×2.4 ≈ 682px（用户要求在 0.8 基础上放大三倍，炸满屏幕的暴走爆发感）。
const DISPLAY_SCALE: float = 2.4
## 环地面中心在帧内约 (152, 80)，帧中心 (151.5, 72.5)；
## 偏移 = 帧中心 - 环中心，让环椭圆中心对齐角色脚底原点。
const OFFSET := Vector2(0.0, -8.0)


static func spawn(parent: Node, where: Vector2) -> BerserkFx:
	var fx: BerserkFx = BerserkFx.new()
	parent.add_child(fx)
	fx.sprite_frames = FRAMES
	fx.animation = &"berserk"
	fx.centered = true
	fx.offset = OFFSET
	fx.scale = Vector2(DISPLAY_SCALE, DISPLAY_SCALE)
	fx.z_index = 15
	fx.global_position = where
	fx.animation_finished.connect(fx.queue_free)
	PixelFX.play_clip(fx)
	FxTuner.apply(fx, &"berserk_ring", 1)
	return fx
