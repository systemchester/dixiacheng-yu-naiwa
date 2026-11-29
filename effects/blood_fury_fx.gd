class_name BloodFuryFx
extends AnimatedSprite2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 血之狂暴（buff）身上循环飘血：DNF 官方血滴序列，白底已反解为透明底。
## 图集 8 帧，每帧 40×113，10fps 循环；作为玩家 Sprite 子节点跟随身体，
## buff 存续期间显示、结束时隐藏（显隐由 player.gd 的 _update_art 控制）。

const FRAMES: SpriteFrames = preload("res://art/fx_blood_fury_frames.tres")
## 原生高 113px，×1.3 ≈ 147px，铺满角色约 150px 的躯干；nearest 过滤下保持像素感。
const DISPLAY_SCALE: float = 1.3
## 单帧显示半高（113 × 1.3 / 2 ≈ 73.5px）。
## 飘血居中锚点下到底缘的距离，player.gd 用它把底缘对齐到当前帧的脚底线。
const DISPLAY_HALF_HEIGHT: float = 113.0 * DISPLAY_SCALE * 0.5


func _ready() -> void:
	sprite_frames = FRAMES
	animation = &"blood_fury"
	centered = true
	scale = Vector2(DISPLAY_SCALE, DISPLAY_SCALE)
	PixelFX.play_clip(self)
	FxTuner.apply(self, &"blood_fury", 1)
