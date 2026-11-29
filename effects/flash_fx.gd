class_name FlashFx
extends Node2D

## 一次性打击爆闪/招架/破防原版 PixelFX 特效：
## 完全使用 winkidney/pixelfx-godot 原版像素受击/招架/星爆资源播放，并保留既有 FlashFx.spawn() 接口。

const PixelFxNode := preload("res://addons/pixelfx/nodes/pixel_fx_2d.gd")
const PxHelper := preload("res://effects/px_fx_helper.gd")
const _DEFAULT_TINT := Color(1.0, 0.93, 0.72, 1.0)

var _icon_index := 5
var _facing := 1
var _target_scale := 1.0
var _life := 0.24
var _elapsed := 0.0
var _tint := _DEFAULT_TINT
var _px_id := ""
var _px_palette := ""
var _px_light := 1.0
var _px_start := -1.0
var _px_node: PixelFxNode

static func default_effect_for_icon(icon_index: int, target_scale: float) -> String:
	match icon_index:
		2:
			return "impacts/parry"
		6:
			return "impacts/crit-hit" if target_scale >= 1.15 else "impacts/ricochet"
		0, 1, 3, 4:
			return "impacts/blunt-hit"
		_:
			return "impacts/hit-spark"

func configure(icon_index: int, facing: int, target_scale: float, life: float, tint: Color) -> void:
	_icon_index = icon_index
	_facing = 1 if facing >= 0 else -1
	_target_scale = clampf(target_scale, 0.25, 3.0)
	_life = maxf(0.18, minf(0.38, life * 1.45))
	_elapsed = 0.0
	_tint = tint
	_rebuild_px()

func _rebuild_px() -> void:
	if is_instance_valid(_px_node):
		_px_node.queue_free()
		_px_node = null
	var ov: Dictionary = FxTuner.get_override(&"flash_fx")
	var id := _px_id if not _px_id.is_empty() else String(ov.get("px_id", ""))
	if id.is_empty():
		id = default_effect_for_icon(_icon_index, _target_scale)
	var pal := _px_palette
	if ov.has("px_palette"):
		pal = String(ov.get("px_palette", ""))
	elif pal.is_empty():
		pal = PxHelper.closest_palette(_tint)
	var start_t := float(ov.get("start_time", _px_start)) if ov.has("start_time") else _px_start
	var light_v := float(ov.get("light", _px_light))
	var scale_adj := _target_scale * 0.78
	_px_node = PxHelper.spawn_effect(self, id, _facing, pal, scale_adj, _life, start_t, light_v, -1, false, true)
	set_process(true)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _life:
		queue_free()
		return
	var u := clampf(_elapsed / maxf(_life, 0.01), 0.0, 1.0)
	if u > 0.72 and is_instance_valid(_px_node):
		_px_node.modulate.a = clampf((1.0 - u) / 0.28, 0.0, 1.0)

## 便捷生成器：一步完成创建、挂树、定位、播放。
static func spawn(parent: Node, icon_index: int, where: Vector2, facing: int, target_scale: float, life: float, tint: Color = _DEFAULT_TINT) -> FlashFx:
	if parent == null:
		return null
	var fx := FlashFx.new()
	parent.add_child(fx)
	fx.z_index = 20
	fx.global_position = where
	fx.configure(icon_index, facing, target_scale, life, tint)
	FxTuner.apply(fx, &"flash_fx", facing)
	return fx
