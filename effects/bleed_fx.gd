class_name BleedFx
extends Node2D

## 出血异常·跳血特效：每一跳随机选一套（出血1 / 出血2），15fps 一次播完自动销毁。
## 挂点：敌人 Body（Sprite2D）子节点，颈部高度按 hit_height 换算，跟随移动/跳跃/摇晃。
## 朝向：容器整体按 facing 镜像（Sprite2D.flip_h 不带动子节点，只翻容器才生效）。
## 素材：art/bleed_fx/bleed1_0..4.png（5帧）、bleed2_0..6.png（7帧），真透明逐帧原样导入，不拼图。

const FRAMES: SpriteFrames = preload("res://art/fx_bleed_frames.tres")
const ANIM_BLEED_1: StringName = &"bleed_1"
const ANIM_BLEED_2: StringName = &"bleed_2"
## 颈部高度占身高的比例（世界坐标，脚底为 0）。贴太高会飘过头，实测可调。
const NECK_RATIO := 0.80
## 颈部水平偏移（世界像素，经 facing 镜像）；0 = 正中。
const NECK_SHIFT := 0.0
const Z_INDEX := 12

## 本实例实际选中的动画，供自测取证。
var chosen_animation: StringName = &""
var _sprite: AnimatedSprite2D
var _finished := false

## art: 敌人 Body；hit_height: 元数据身高；facing: 受击方向（1 / -1）。
static func spawn(art: Node2D, hit_height: float, facing: int, wound := Vector2.INF) -> BleedFx:
	var fx := BleedFx.new()
	art.add_child(fx)
	var art_scale: Vector2 = art.scale
	# 子节点坐标会被 art.scale 再放大一次，先除掉才是世界像素语义。
	fx.position = wound if wound.is_finite() else Vector2(
		NECK_SHIFT * float(facing) / maxf(art_scale.x, 0.01),
		-hit_height * NECK_RATIO / maxf(art_scale.y, 0.01)
	)
	fx.scale = Vector2(float(facing), 1.0)
	fx.z_index = Z_INDEX
	FxTuner.apply(fx, &"bleed_fx", facing)
	return fx

func _ready() -> void:
	chosen_animation = ANIM_BLEED_1 if randi() % 2 == 0 else ANIM_BLEED_2
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = FRAMES
	_sprite.centered = true
	_sprite.animation = chosen_animation
	add_child(_sprite)
	preload("res://effects/pixel_fx.gd").play_clip(_sprite)
	_sprite.animation_finished.connect(_on_finished)

func _on_finished() -> void:
	if _finished:
		return
	_finished = true
	queue_free()
