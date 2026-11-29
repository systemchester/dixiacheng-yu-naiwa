class_name SlashFx
extends Node2D

## 奶蛙剑士原版 PixelFX 斩击特效播放器：
## 完全使用 winkidney/pixelfx-godot (patch-gg/pixelfx) 原版逐像素动态特效与加法发光层，
## 支持按技能动作选择不同 PixelFX 效果、原版色盘、缩放/旋转/倍速与跟随刀刃锚点。

const PixelFxNode := preload("res://addons/pixelfx/nodes/pixel_fx_2d.gd")
const PxHelper := preload("res://effects/px_fx_helper.gd")

enum Style {
	SWEEP_DOWN,
	SWEEP_UP,
	HEAVY_CLEAVE,
	DUAL_CROSS,
	UPCUT,
	AIR_ARC,
	THRUST,
	WIDE_IAIDO,
}

const DEFAULT_CORE := Color("#fffbe2")
const DEFAULT_EDGE := Color("#ffbe5c")
const DEFAULT_WAKE := Color("#ff6f2c")
const FURY_CORE := Color("#ffe8ee")
const FURY_EDGE := Color("#ff284c")
const FURY_WAKE := Color("#8a0920")
const FRENZY_EDGE := Color("#ff7c34")
const FRENZY_WAKE := Color("#c62016")

const STYLE_EFFECTS := {
	Style.SWEEP_DOWN: "melee/sword-slash",
	Style.SWEEP_UP: "melee/sword-slash",
	Style.HEAVY_CLEAVE: "melee/heavy-cleave",
	Style.DUAL_CROSS: "melee/double-slash",
	Style.UPCUT: "melee/uppercut",
	Style.AIR_ARC: "melee/spin-slash",
	Style.THRUST: "melee/thrust",
	Style.WIDE_IAIDO: "melee/spear-sweep",
}

var _style: Style = Style.SWEEP_DOWN
var _facing: int = 1
var _reach: float = 128.0
var _life: float = 0.28
var _elapsed: float = 0.0
var _playback_rate := 1.0
var _base_pos: Vector2 = Vector2.ZERO
var _drift: Vector2 = Vector2.ZERO
var _local_coords: bool = false
var _px_id: String = "melee/sword-slash"
var _px_palette: String = ""
var _px_start: float = -1.0
var _px_light: float = 1.0
var _px_seed: int = -1
var _px_node: PixelFxNode

static func resolve_palette(fury: bool, frenzy: bool, weapon_tint: Color, has_weapon: bool) -> Dictionary:
	var core := DEFAULT_CORE
	var edge := DEFAULT_EDGE
	var wake := DEFAULT_WAKE
	var preset := "gold"
	if fury:
		core = FURY_CORE
		edge = FURY_EDGE
		wake = FURY_WAKE
		preset = "blood"
	elif frenzy:
		edge = FRENZY_EDGE
		wake = FRENZY_WAKE
		preset = "ember"
	if has_weapon:
		edge = edge.lerp(weapon_tint, 0.55 if fury else 0.72)
		wake = wake.lerp(weapon_tint.darkened(0.32), 0.50 if fury else 0.65)
		core = core.lerp(weapon_tint.lightened(0.62), 0.35)
		if not fury and not frenzy:
			preset = PxHelper.closest_palette(weapon_tint)
	return {"core": core, "edge": edge, "wake": wake, "preset": preset}

static func style_for_action(pose: StringName) -> Style:
	match pose:
		&"slash_1", &"slash_2", &"cut_1", &"cut_2", &"cut_3", &"air_cut", &"air_return", &"reverse_cut", &"charge":
			return Style.SWEEP_DOWN
		&"cross", &"moon_slash", &"draw_slash":
			return Style.WIDE_IAIDO
		&"slash_3", &"rise", &"charge_rise", &"full_moon", &"scoop":
			return Style.UPCUT
		&"cut_4", &"dual_4", &"charge_finish", &"overhead", &"slam", &"earth_crush", &"backstep_cut":
			return Style.HEAVY_CLEAVE
		&"dual_1", &"dual_2", &"dual_3", &"dual_short", &"quick_pair":
			return Style.DUAL_CROSS
		&"thrust", &"dash_thrust", &"blood_sword":
			return Style.THRUST
		_:
			return Style.SWEEP_DOWN

static func default_effect_for_style(st: Style) -> String:
	return String(STYLE_EFFECTS.get(st, "melee/sword-slash"))

static func spawn(
	parent: Node,
	pose: StringName,
	where: Vector2,
	facing: int,
	colors: Dictionary,
	reach: float = 132.0,
	style_override: int = -1,
	local_coords: bool = false,
	follow_drift: Vector2 = Vector2.ZERO,
	scale_mul: float = 1.0,
	rot_deg: float = 0.0,
	life_override: float = -1.0,
	px_override: Dictionary = {}
) -> SlashFx:
	if parent == null:
		return null
	var fx := SlashFx.new()
	fx._style = style_override as Style if style_override >= 0 else style_for_action(pose)
	fx._facing = 1 if facing >= 0 else -1
	fx._reach = clampf(reach, 60.0, 420.0)
	fx._base_pos = where
	fx._drift = follow_drift
	fx._local_coords = local_coords
	var default_life := 0.34 if fx._style in [Style.HEAVY_CLEAVE, Style.WIDE_IAIDO] else (0.26 if fx._style == Style.DUAL_CROSS else 0.28)
	fx._life = life_override if life_override > 0.0 else default_life

	fx._px_id = String(px_override.get("px_id", ""))
	if fx._px_id.is_empty():
		fx._px_id = default_effect_for_style(fx._style)
	if px_override.has("px_palette"):
		fx._px_palette = String(px_override.get("px_palette", ""))
	else:
		fx._px_palette = String(colors.get("preset", ""))
	fx._px_start = float(px_override.get("start_time", -1.0))
	fx._px_light = float(px_override.get("light", 0.74))
	fx._px_seed = int(px_override.get("seed", -1))

	var base_tilt := 0.0
	if rot_deg == 0.0 and px_override.get("px_id", "") == "":
		if fx._style == Style.SWEEP_UP:
			base_tilt = -24.0
	fx.scale = Vector2.ONE * clampf(scale_mul, 0.25, 3.5)
	fx.rotation = deg_to_rad((rot_deg + base_tilt) * float(fx._facing))
	fx.z_index = 20
	parent.add_child(fx)
	if local_coords:
		fx.position = where
	else:
		fx.global_position = where
	return fx

func _ready() -> void:
	var reach_ratio := clampf(_reach / 132.0, 0.55, 2.6)
	_px_node = PxHelper.spawn_effect(
		self,
		_px_id,
		_facing,
		_px_palette,
		reach_ratio,
		_life,
		_px_start,
		_px_light,
		_px_seed,
		false,
		true
	)

func _process(delta: float) -> void:
	_elapsed += delta * _playback_rate
	if _elapsed >= _life:
		queue_free()
		return
	var t := clampf(_elapsed / maxf(_life, 0.01), 0.0, 1.0)
	if _drift != Vector2.ZERO:
		var sweep := smoothstep(0.04, 0.62, t)
		var next_pos := _base_pos + _drift * sweep
		if _local_coords:
			position = next_pos
		else:
			global_position = next_pos
	if is_instance_valid(_px_node):
		_px_node.modulate.a = 1.0 - smoothstep(0.45, 1.0, t)

func set_playback_rate(rate: float) -> void:
	var next := maxf(0.01, rate)
	if is_instance_valid(_px_node):
		_px_node.speed_scale *= next / _playback_rate
	_playback_rate = next
