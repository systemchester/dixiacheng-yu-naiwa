class_name AwakenSlashFx
extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 觉醒拔刀砸地段复合特效（用户 2026-11-22 逐帧绑定）：
##   蓄力段 F135x3（本体动画 index 0~2）：刀位置 正向叠 change-n(3帧) + 反向叠 change-d(3帧)
##   劈砍段 F138~140（本体动画 index 5~7）：面前 正向叠 slash-n(3帧) + 反向叠 slash-d(4帧)
## n 组源已透明底、d 组 key_black 反解，均 Normal 渲染；帧率 18fps 与本体同步。
## d 层（黑影）在下、n 层（亮纹）在上；各层播完自毁（slash-d 4 帧比本体窗口长一拍自然收尾）。
## 用法：
##   AwakenSlashFx.spawn_change(sprite, facing)  挂 sprite 子节点，位置=背后刀位
##   AwakenSlashFx.spawn_slash(sprite, facing)   挂 sprite 子节点，位置=面前劈砍

const CHANGE_N_FRAMES: SpriteFrames = preload("res://art/fx_awaken_change_n_frames.tres")
const CHANGE_D_FRAMES: SpriteFrames = preload("res://art/fx_awaken_change_d_frames.tres")
const SLASH_N_FRAMES: SpriteFrames = preload("res://art/fx_awaken_slash_n_frames.tres")
const SLASH_D_FRAMES: SpriteFrames = preload("res://art/fx_awaken_slash_d_frames.tres")

## 劈砍段面前偏移（相对 sprite 原点=脚点）：沿用 _spawn_slash 的面前惯例（78, -104）。
const SLASH_OFFSET := Vector2(78.0, -104.0)
const SCOOP_OFFSET := Vector2(100.0, -78.0)
## 蓄力段位置=背后刀位：引用 AwakenBladeFx 的刀偏移，与刀本体完全重合。
const CHANGE_OFFSET := Vector2(-30.0, -70.0)  # 与 AwakenBladeFx.BLADE_OFFSET 保持一致（游戏内同步调）
const Z_DARK := 14
const Z_NORMAL := 15


## 蓄力段（F135 窗口）：刀位置正/反双叠，各 3 帧 @18fps。
static func spawn_change(parent: Node2D, facing: int, blade_offset := CHANGE_OFFSET) -> void:
	_spawn_pair(parent, CHANGE_D_FRAMES, CHANGE_N_FRAMES, blade_offset, facing, false, &"awaken_change")


## 劈砍段（F138 首帧触发）：面前正/反双叠，n 3 帧 + d 4 帧同起，d 晚收一拍。
static func spawn_slash(parent: Node2D, facing: int, rising := false) -> void:
	_spawn_pair(parent, SLASH_D_FRAMES, SLASH_N_FRAMES, SCOOP_OFFSET if rising else SLASH_OFFSET, facing, rising, &"awaken_slash")


static func _spawn_pair(parent: Node2D, dark_frames: SpriteFrames, normal_frames: SpriteFrames, offset: Vector2, facing: int, rising := false, fx_id: StringName = &"awaken_slash") -> void:
	if parent == null:
		return
	var flip := facing < 0
	# d 层（黑影）在下、n 层（亮纹）在上；x 偏移按面向镜像
	var where := Vector2(offset.x * float(facing), offset.y)
	_layer(parent, dark_frames, where, flip, Z_DARK, rising, facing, fx_id)
	_layer(parent, normal_frames, where, flip, Z_NORMAL, rising, facing, fx_id)


static func _layer(parent: Node2D, frames: SpriteFrames, where: Vector2, flip: bool, z: int, rising: bool, facing: int = 1, fx_id: StringName = &"awaken_slash") -> void:
	var fx: AnimatedSprite2D = AnimatedSprite2D.new()
	parent.add_child(fx)
	fx.sprite_frames = frames
	fx.animation = &"default"
	fx.centered = true
	fx.flip_h = flip
	fx.flip_v = rising
	fx.z_index = z
	fx.position = where
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.animation_finished.connect(fx.queue_free)
	PixelFX.play_clip(fx,&"default")
	FxTuner.apply(fx, fx_id, facing)
