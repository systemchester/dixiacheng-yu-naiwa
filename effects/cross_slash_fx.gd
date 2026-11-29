class_name CrossSlashFx
extends AnimatedSprite2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 官方十字斩特效层：白底 gif 抠白转透明后的序列帧，原尺寸叠加在角色面前。
## GPU 序列使用正常混合：红色保持原色鲜亮，不随背景变暗。
## 与崩山击落地特效（slam_land_fx）同路线——抠白转透明 + 正常叠加（2026-11-21 定案）。
## 用法：
##   CrossSlashFx.spawn_slash(parent, where, facing)   横斩痕，10帧@18fps=0.556s
##   CrossSlashFx.spawn_finish(parent, where, facing)  十字(3帧@9fps)+弧月(2帧@6fps)
##                                                     同位重叠，各 0.333s 同起同收

const SLASH_FRAMES: SpriteFrames = preload("res://art/fx_cross_slash_frames.tres")
const FINISH_CROSS_FRAMES: SpriteFrames = preload("res://art/fx_cross_finish_cross_frames.tres")
const FINISH_ARC_FRAMES: SpriteFrames = preload("res://art/fx_cross_finish_arc_frames.tres")


## 终结斩前冲漂移：十字+弧月在播放期间沿面向方向平移的距离（像素）。
## 参考视频细节待对齐——嫌冲得近调大、冲得远调小，反向时改负数。
const FINISH_DRIFT_PX := 60.0
## 漂移缓动：视频对齐后如需"先快后慢"改 EASE_OUT，"先慢后快"改 EASE_IN。
const FINISH_DRIFT_EASE := Tween.EASE_OUT
const FINISH_DRIFT_TRANS := Tween.TRANS_SINE


static func spawn_slash(parent: Node, where: Vector2, facing: int) -> CrossSlashFx:
	return _spawn(parent, SLASH_FRAMES, &"slash", where, facing)


static func spawn_finish(parent: Node, where: Vector2, facing: int) -> void:
	var drift := Vector2(FINISH_DRIFT_PX * float(facing), 0.0)
	_spawn(parent, FINISH_CROSS_FRAMES, &"finish_cross", where, facing, drift)
	_spawn(parent, FINISH_ARC_FRAMES, &"finish_arc", where, facing, drift)


static func _spawn(parent: Node, frames: SpriteFrames, anim: StringName, where: Vector2, facing: int, drift: Vector2 = Vector2.ZERO) -> CrossSlashFx:
	var fx: CrossSlashFx = CrossSlashFx.new()
	parent.add_child(fx)
	fx.sprite_frames = frames
	fx.animation = anim
	fx.centered = true
	fx.flip_h = facing < 0
	fx.z_index = 15
	fx.global_position = where
	fx.animation_finished.connect(fx.queue_free)
	PixelFX.play_clip(fx)
	if drift != Vector2.ZERO:
		# 漂移时长=动画时长（十字 3帧@9fps / 弧月 2帧@6fps 均为 0.333s），同起同收
		var duration: float = float(frames.get_frame_count(anim)) / frames.get_animation_speed(anim)
		var tween: Tween = fx.create_tween()
		tween.tween_property(fx, "global_position", where + drift, duration)\
				.set_ease(FINISH_DRIFT_EASE).set_trans(FINISH_DRIFT_TRANS)
	FxTuner.apply(fx, &"cross_slash" if anim == &"slash" else &"cross_finish", facing)
	return fx
