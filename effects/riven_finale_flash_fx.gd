class_name RivenFinaleFlashFx
extends Node2D

## 二觉末尾爆炸·全屏闪光演出（2026-11-25，参考 DNF 觉醒爆闪截图：暗底+刺目放射白光）。
## ① 黑幕压屏：CanvasLayer 黑 ColorRect，alpha 0→0.5→0（同层号后加入者在上面 → 盖住
##    HUD，全屏电影化压暗；0.55s 放开）。
## ② 放射光环：素材 000.png 为黑底假透明（alpha 全 255），走加法混合
##    CanvasItemMaterial.BLEND_MODE_ADD——黑+任何色=任何色，黑底自动消失白线浮出
##    （用户"反向叠"口径，免抠图）。放大 0.8→3.6x + 淡入淡出，微暖金 modulate 贴二觉主题。
## ③ 全屏白闪 spike：0.85 峰值瞬亮 0.18s 速收。
## ④ 大震屏：复用 scene.shake(9.0, 0.35)（combat_feedback 相机偏移方案）。
## 光环在暗幕之上（layer 2 > 暗幕 layer 1）——爆闪必须穿透压屏，参考图即此叠法。
## 时间轴自管（spawn 由 player._awaken2_motion elapsed=2.3s 龙卷结束帧触发一次）：
##   0.000-0.200s  压暗到 0.5
##   0.067s        (stage345 帧50 星爆) 光环起爆 + 白闪 + 大震屏
##   0.200-0.550s  放开暗幕
##   0.620s        自毁

const HALO: Texture2D = preload("res://art/fx_riven_finale_halo.png")
const DIM_LAYER := 1
const HALO_LAYER := 2
const DIM_PEAK := 0.5
const DIM_RISE := 0.2
const DIM_FALL_END := 0.55
const FLASH_T := 0.067          # stage345 帧50（星爆）= spawn+0.067s
const HALO_TIME := 0.45         # 光环全程
const HALO_SCALE_FROM := 0.8
const HALO_SCALE_TO := 3.6
const FLASH_PEAK := 0.85
const FLASH_TAIL := 0.18
const SHAKE_STRENGTH := 9.0
const SHAKE_TIME := 0.35
const LIFE := 0.62

var _elapsed := 0.0
var _center := Vector2.ZERO
var _flashed := false
var _dim: ColorRect
var _white: ColorRect
var _halo: Sprite2D

var _speed := 1.0
var _facing := 1

## 挂场景根；center 为爆炸点世界坐标（Player 脚上偏上，光环以此为中心）；speed 为倍速。
static func spawn(parent: Node, center: Vector2, speed := 1.0, facing := 1) -> RivenFinaleFlashFx:
	var fx := RivenFinaleFlashFx.new()
	fx._center = center
	fx._facing = facing
	fx._speed = maxf(speed, 0.01)
	parent.add_child(fx)
	return fx

func _ready() -> void:
	var dim_layer := CanvasLayer.new()
	dim_layer.layer = DIM_LAYER
	add_child(dim_layer)
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.0, 0.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim_layer.add_child(_dim)

	var halo_layer := CanvasLayer.new()
	halo_layer.layer = HALO_LAYER
	add_child(halo_layer)
	_halo = Sprite2D.new()
	_halo.texture = HALO
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = mat
	_halo.visible = false
	halo_layer.add_child(_halo)
	_white = ColorRect.new()
	_white.color = Color(1.0, 0.98, 0.92, 0.0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo_layer.add_child(_white)
	var cfg: Dictionary = FxTuner.get_override(&"awaken2_finale")
	if not cfg.is_empty():
		_speed *= clampf(float(cfg.get("speed", 1.0)), 0.2, 3.0)
		var base: Vector2 = FxTuner.entry_for(&"awaken2_finale").offset
		var offset: Vector2 = cfg.get("offset", base) - base
		_center += Vector2(offset.x * _facing, offset.y)
		FxTuner.apply_tint_recursive(_halo, cfg)
		_halo.rotation += deg_to_rad(float(cfg.get("rot_deg", 0.0)))

func _process(delta: float) -> void:
	_elapsed += delta * _speed
	if _elapsed < DIM_RISE:
		_dim.color.a = DIM_PEAK * _elapsed / DIM_RISE
	elif _elapsed < DIM_FALL_END:
		_dim.color.a = DIM_PEAK * (1.0 - (_elapsed - DIM_RISE) / (DIM_FALL_END - DIM_RISE))
	else:
		_dim.color.a = 0.0
	if not _flashed and _elapsed >= FLASH_T:
		_flashed = true
		_burst()
	if _flashed:
		# CanvasLayer draws in viewport space. Follow the world point through zoom and shake.
		_halo.position = get_canvas_transform() * _center
	if _elapsed >= LIFE:
		queue_free()

func _burst() -> void:
	_halo.visible = true
	_halo.scale = Vector2.ONE * HALO_SCALE_FROM
	_halo.modulate = Color(1.0, 0.96, 0.82, 0.0)
	var tw := create_tween()
	tw.set_speed_scale(_speed)
	tw.set_parallel(true)
	tw.tween_property(_halo, "scale", Vector2.ONE * HALO_SCALE_TO, HALO_TIME) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_halo, "modulate:a", 1.0, 0.08)
	tw.chain().tween_property(_halo, "modulate:a", 0.0, HALO_TIME - 0.08)
	var twf := create_tween()
	twf.set_speed_scale(_speed)
	twf.tween_property(_white, "color:a", FLASH_PEAK, 0.02)
	twf.tween_property(_white, "color:a", 0.0, FLASH_TAIL)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("shake"):
		scene.shake(SHAKE_STRENGTH, SHAKE_TIME / _speed)
