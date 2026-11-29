class_name SilverWaveFx
extends AnimatedSprite2D

## 银光落刃落地冲击波：effect304/blast-back.img 黑底 5 帧序列「反向叠」——
## key_black 滤色反解成透明底（黑→alpha 0）+ Normal 渲染，口径同觉醒刀光/地火。
## 帧序按用户指定：4(暗环预备)→0(爆闪)→1→2→3(消散)，GIF 原速 10fps 非循环，播完自毁。
## 画布 203×65 各帧 bbox 中心对齐（椭圆爆心=画布中心），centered 对齐脚点。
## 拼图脚本：tools/make_silver_wave_fx.py。椭圆左右对称，无需 facing。
## 用法：SilverWaveFx.spawn(parent, player_pos)，player_pos 为角色脚点世界坐标。

const WAVE_FRAMES: SpriteFrames = preload("res://art/fx_silver_wave_frames.tres")
const WAVE_Z_INDEX := 30


static func spawn(parent: Node, player_pos: Vector2) -> void:
	var fx: SilverWaveFx = SilverWaveFx.new()
	parent.add_child(fx)
	fx.sprite_frames = WAVE_FRAMES
	fx.animation = &"blast"
	fx.centered = true
	fx.z_index = WAVE_Z_INDEX
	fx.global_position = player_pos
	fx.animation_finished.connect(fx.queue_free)
	preload("res://effects/pixel_fx.gd").play_clip(fx)
	FxTuner.apply(fx, &"silver_wave", 1)
