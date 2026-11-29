class_name EnemyAttackFx
extends Node2D

## 敌人攻击原版 PixelFX 统一特效：
## 使用 winkidney/pixelfx-godot 原版像素斩击/重击震波/爪击与冲锋残影，
## 可在调试工坊中自由切换不同原版 PixelFX 效果与调参。

const PixelFxNode := preload("res://addons/pixelfx/nodes/pixel_fx_2d.gd")
const PxHelper := preload("res://effects/px_fx_helper.gd")

enum Mode { SLASH, BURST }

var _mode: Mode = Mode.SLASH
var _face: int = 1
var _reach: float = 96.0
var _radii: Vector2 = Vector2(96.0, 38.0)
var _tint: Color = Color("#ff704e")
var _heavy: bool = false
var _rings: int = 2
var _life: float = 0.28
var _elapsed: float = 0.0
var _px_id: String = ""
var _px_palette: String = ""
var _px_light: float = 1.0
var _px_start: float = -1.0
var _px_node: PixelFxNode

static func spawn_melee_slash(parent: Node, origin: Vector2, face: int, reach: float, tint := Color("#ff704e"), heavy := false) -> EnemyAttackFx:
	if parent == null:
		return null
	var fx := EnemyAttackFx.new()
	fx._mode = Mode.SLASH
	fx._face = 1 if face >= 0 else -1
	fx._reach = clampf(reach, 56.0, 260.0)
	fx._tint = tint
	fx._heavy = heavy
	fx._life = 0.23 if heavy else 0.155
	fx.z_index = 18
	parent.add_child(fx)
	fx.global_position = origin
	FxTuner.apply(fx, &"enemy_slash", fx._face)
	return fx

static func spawn_burst(parent: Node, where: Vector2, radii: Vector2, tint := Color("#ffd184"), rings := 2) -> EnemyAttackFx:
	if parent == null:
		return null
	var fx := EnemyAttackFx.new()
	fx._mode = Mode.BURST
	fx._radii = Vector2(maxf(radii.x, 16.0), maxf(radii.y, 10.0))
	fx._tint = tint
	fx._rings = clampi(rings, 1, 3)
	fx._life = 0.36
	fx.z_index = 14
	parent.add_child(fx)
	fx.global_position = where
	FxTuner.apply(fx, &"enemy_burst", 1)
	return fx

static func spawn_afterimage(parent: Node, body: Sprite2D, tint := Color(0.95, 0.62, 0.36, 0.42), duration := 0.22) -> void:
	if parent == null or body == null or body.texture == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = body.texture
	ghost.offset = body.offset
	ghost.flip_h = body.flip_h
	ghost.region_enabled = body.region_enabled
	ghost.region_rect = body.region_rect
	ghost.texture_filter = body.texture_filter
	ghost.modulate = tint
	ghost.top_level = true
	ghost.z_index = body.z_index - 1
	parent.add_child(ghost)
	ghost.global_transform = body.global_transform
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, maxf(duration, 0.05))
	tw.tween_callback(ghost.queue_free)

func _ready() -> void:
	var fx_key := &"enemy_burst" if _mode == Mode.BURST else &"enemy_slash"
	var ov := FxTuner.get_override(fx_key)
	var id := _px_id if not _px_id.is_empty() else String(ov.get("px_id", ""))
	if id.is_empty():
		if _mode == Mode.BURST:
			id = "impacts/ground-slam"
		else:
			id = "melee/heavy-cleave" if _heavy else "melee/claw-swipe"
	var pal := _px_palette
	if ov.has("px_palette"):
		pal = String(ov.get("px_palette", ""))
	elif pal.is_empty():
		pal = PxHelper.closest_palette(_tint)
		if pal.is_empty() and _mode == Mode.SLASH:
			pal = "ember"
	var start_t := float(ov.get("start_time", _px_start)) if ov.has("start_time") else _px_start
	var light_v := float(ov.get("light", _px_light))
	var scale_mul := clampf(_radii.x / 108.0, 0.65, 2.2) if _mode == Mode.BURST else clampf(_reach / (156.0 if _heavy else 185.0), 0.42, 1.5)
	_px_node = PxHelper.spawn_effect(self, id, _face, pal, scale_mul, _life, start_t, light_v, -1, false, true)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _life:
		queue_free()
		return
	var u := clampf(_elapsed / maxf(_life, 0.01), 0.0, 1.0)
	if u > 0.72 and is_instance_valid(_px_node):
		_px_node.modulate.a = clampf((1.0 - u) / 0.28, 0.0, 1.0)
