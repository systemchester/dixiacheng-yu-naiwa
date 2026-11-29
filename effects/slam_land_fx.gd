class_name SlamLandFx
extends AnimatedSprite2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 崩山击落地特效：官方 gif 抠白转透明，角组（上半边）+ 翼组（下半边）同锚点上下拼合成完整形状。
## - 翼组 fx_slam_wing.png：gif1(描边层)+gif2(实心层) 已按 alpha 互相关峰值帧偏移(14,11)预合成
## - 角组 fx_slam_horn.png：gif3(描边层)+gif4(实心层) 已按峰值帧偏移(4,11)预合成
## - 组内"坐标相同"叠合在转换脚本里完成；组间上下间距用 HORN_OFFSET(上)/WING_OFFSET(下) 微调
## 转换脚本：tools/convert_official_slam_gifs.py（18/18 PASS，源 gif 留档 art/fx_official_gif_src/）
## 混合模式 Normal（图集自带 alpha）：红色保持原亮度，不随暗背景变暗（2026-11-21 十字斩反馈同款结论）。
## 用法：SlamLandFx.spawn(parent, player_pos, facing)，player_pos 为角色脚点世界坐标。

const WING_FRAMES: SpriteFrames = preload("res://art/fx_slam_wing_frames.tres")
const HORN_FRAMES: SpriteFrames = preload("res://art/fx_slam_horn_frames.tres")

## 刀中段相对角色脚点的偏移（落地 F69 姿势下）。x 沿面向方向自动镜像。
## 数值为估放进游戏前的初值：游戏内截图后嫌高/低改 y，偏前/偏后改 x。
const BLADE_MID_OFFSET := Vector2(85.0, -58.0)
## 角组（上半边）画布中心相对刀中段锚点的偏移。2026-11-21 反馈：上下对调+靠拢重叠（间距 50px）。
const HORN_OFFSET := Vector2(0.0, -25.0)
## 翼组（下半边）画布中心相对刀中段锚点的偏移。与角组重叠约 70px，合成紧凑花瓣团。
const WING_OFFSET := Vector2(0.0, 25.0)
## 气浪沿刀锋方向铺开，保留上下两层的拼合高度。
const DISPLAY_SCALE := Vector2(1.20, 1.0)
const FX_Z_INDEX := 15


static func spawn(parent: Node, player_pos: Vector2, facing: int) -> void:
	var mid := player_pos + Vector2(BLADE_MID_OFFSET.x * float(facing), BLADE_MID_OFFSET.y)
	_spawn_one(parent, WING_FRAMES, &"wing", mid + Vector2(WING_OFFSET.x * float(facing), WING_OFFSET.y), facing)
	_spawn_one(parent, HORN_FRAMES, &"horn", mid + Vector2(HORN_OFFSET.x * float(facing), HORN_OFFSET.y), facing)


static func _spawn_one(parent: Node, frames: SpriteFrames, anim: StringName, where: Vector2, facing: int) -> void:
	var fx: SlamLandFx = SlamLandFx.new()
	parent.add_child(fx)
	fx.sprite_frames = frames
	fx.animation = anim
	fx.centered = true
	fx.flip_h = facing < 0
	fx.scale = DISPLAY_SCALE
	fx.z_index = FX_Z_INDEX
	fx.global_position = where
	fx.animation_finished.connect(fx.queue_free)
	PixelFX.play_clip(fx)
	FxTuner.apply(fx, &"slam_land", facing)
