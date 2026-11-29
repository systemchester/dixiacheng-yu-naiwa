class_name AwakenMarkFx
extends AnimatedSprite2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 觉醒挂刀「敌人标记」特效：挂刀 buff 期间攻击命中敌人时，反向叠（key_black + Normal）
## 的红色爆闪循环叠在敌人身上。循环播放，单次最长 15 秒；重复命中刷新剩余时间。
## 挂为敌人子节点跟随移动；到时自我销毁。
## 用法：AwakenMarkFx.apply(target)——combat.gd 命中路径调用，重复 apply 只刷新计时。

const MARK_FRAMES: SpriteFrames = preload("res://art/fx_awaken_mark_frames.tres")
## 单次标记最长持续时间（秒）：循环特效但不超过 15s（用户 2026-11-22 拍板）。
const MAX_HOLD := 15.0
## 特效中心相对敌人脚点的高度偏移：按敌人 hit_height 元数据的一半估放，游戏内微调。
const HEIGHT_RATIO := 0.5
## 相对敌人内部绘制层级：叠在敌人精灵之上（敌人 sprite 多为 z=0）。
const MARK_Z := 5

var _left: float = MAX_HOLD


static func apply(target: Node2D) -> void:
	if target == null or not target is Node2D:
		return
	# 已有标记 → 只刷新剩余时间（循环不断，重新计 15s）
	for child in target.get_children():
		if child is AwakenMarkFx:
			(child as AwakenMarkFx)._left = MAX_HOLD
			return
	var fx: AwakenMarkFx = AwakenMarkFx.new()
	target.add_child(fx)
	var height := float(target.get_meta("hit_height", 128.0))
	fx.position = Vector2(0.0, -height * HEIGHT_RATIO)
	fx.z_index = MARK_Z
	FxTuner.apply(fx, &"awaken_mark", 1)


func _ready() -> void:
	sprite_frames = MARK_FRAMES
	animation = &"default"
	centered = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	PixelFX.play_clip(self,&"default")


func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	if _left == 0.0:
		queue_free()
