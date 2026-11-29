class_name PxFxHelper
extends RefCounted

## 原版 winkidney/pixelfx-godot 统一适配与目录工具：
## 管理 244 种原版像素特效的索引排序、原生色盘、打击中心锚点对齐与高速克隆播放。

const Registry := preload("res://addons/pixelfx/fx/registry.gd")
const Px := preload("res://addons/pixelfx/core/px.gd")
const PixelFxNode := preload("res://addons/pixelfx/nodes/pixel_fx_2d.gd")

const CATEGORY_ORDER: Array[String] = [
	"melee", "impacts", "fire", "lightning", "ice", "arcane",
	"shadow", "holy", "nature", "explosions", "projectiles",
	"spawn", "status", "moves", "scifi", "water",
	"weather", "pickups", "ui", "transitions", "critters",
]

const PALETTE_PRESETS: Array[Dictionary] = [
	{"id": "", "name": "原版原生配色"},
	{"id": "fire", "name": "炽焰 (fire)"},
	{"id": "blood", "name": "血狂 (blood)"},
	{"id": "ember", "name": "余烬 (ember)"},
	{"id": "lava", "name": "熔岩 (lava)"},
	{"id": "ice", "name": "寒冰 (ice)"},
	{"id": "water", "name": "流水 (water)"},
	{"id": "electric", "name": "雷霆 (electric)"},
	{"id": "volt", "name": "金电 (volt)"},
	{"id": "poison", "name": "剧毒 (poison)"},
	{"id": "holy", "name": "圣光 (holy)"},
	{"id": "heal", "name": "治愈 (heal)"},
	{"id": "arcane", "name": "奥术 (arcane)"},
	{"id": "shadow", "name": "暗影 (shadow)"},
	{"id": "gold", "name": "黄金 (gold)"},
	{"id": "earth", "name": "大地 (earth)"},
	{"id": "stone", "name": "岩石 (stone)"},
	{"id": "leaf", "name": "森风 (leaf)"},
	{"id": "metal", "name": "精钢 (metal)"},
	{"id": "bone", "name": "白骨 (bone)"},
	{"id": "neon", "name": "霓虹 (neon)"},
	{"id": "cyber", "name": "赛博 (cyber)"},
	{"id": "matrix", "name": "矩阵 (matrix)"},
	{"id": "smoke", "name": "浓烟 (smoke)"},
	{"id": "dust", "name": "尘雾 (dust)"},
]

# 每种核心战斗特效的默认节拍与重心偏移：
# anchor_shift: 把 PixelFx 内部的挥刀/爆闪重心拉回本地 (0, 0)，便于精确对齐角色刀刃与调试准星。
const TUNINGS := {
	"melee/sword-slash": {"start": 0.034, "dur": 0.34, "scale": 1.65, "shift": Vector2(-29.0, 39.0)},
	"melee/double-slash": {"start": 0.034, "dur": 0.42, "scale": 2.15, "shift": Vector2(-32.0, 20.0)},
	"melee/uppercut": {"start": 0.034, "dur": 0.38, "scale": 2.15, "shift": Vector2(-23.0, 39.0)},
	"melee/heavy-cleave": {"start": 0.275, "dur": 0.48, "scale": 2.15, "shift": Vector2(-5.0, 44.0)},
	"melee/spin-slash": {"start": 0.0, "dur": 0.40, "scale": 2.10, "shift": Vector2(0.0, 20.0)},
	"melee/thrust": {"start": 0.0, "dur": 0.32, "scale": 2.10, "shift": Vector2(-45.0, 21.0)},
	"melee/spear-sweep": {"start": 0.14, "dur": 0.45, "scale": 2.15, "shift": Vector2(-11.0, 7.0)},
	"melee/claw-swipe": {"start": 0.0, "dur": 0.36, "scale": 2.25, "shift": Vector2(-31.0, 19.0)},
	"melee/dagger-flurry": {"start": 0.0, "dur": 0.48, "scale": 2.15, "shift": Vector2(-20.0, 24.0)},
	"melee/hammer-smash": {"start": 0.20, "dur": 0.50, "scale": 2.00, "shift": Vector2(-18.0, 20.0)},
	"melee/scythe-reap": {"start": 0.12, "dur": 0.52, "scale": 2.05, "shift": Vector2(-16.0, 22.0)},
	"melee/whip-crack": {"start": 0.0, "dur": 0.45, "scale": 2.10, "shift": Vector2(-26.0, 18.0)},
	"impacts/hit-spark": {"start": 0.0, "dur": 0.28, "scale": 2.25, "shift": Vector2(0.0, 20.0)},
	"impacts/crit-hit": {"start": 0.0, "dur": 0.36, "scale": 1.95, "shift": Vector2(0.0, 26.0)},
	"impacts/parry": {"start": 0.0, "dur": 0.34, "scale": 1.95, "shift": Vector2(0.0, 30.0)},
	"impacts/blunt-hit": {"start": 0.0, "dur": 0.32, "scale": 2.10, "shift": Vector2(0.0, 22.0)},
	"impacts/bullet-impact": {"start": 0.0, "dur": 0.32, "scale": 2.10, "shift": Vector2(18.0, 20.0)},
	"impacts/ricochet": {"start": 0.0, "dur": 0.34, "scale": 2.00, "shift": Vector2(0.0, 2.0)},
	"impacts/ground-slam": {"start": 0.04, "dur": 0.56, "scale": 1.45, "shift": Vector2(0.0, 0.0)},
	"impacts/heavy-landing": {"start": 0.0, "dur": 0.45, "scale": 1.85, "shift": Vector2(0.0, 0.0)},
	"impacts/shield-block": {"start": 0.0, "dur": 0.36, "scale": 2.00, "shift": Vector2(-12.0, 24.0)},
}

static var _cached_ids: Array[String] = []
const CombatSheets := preload("res://effects/combat_fx_sheets.gd")
const INK_SHADER := preload("res://effects/combat_ink.gdshader")
const LIGHT_SHADER := preload("res://effects/combat_light.gdshader")
static var ramp_materials := {}

static func _ramp_material(preset: String, additive: bool) -> ShaderMaterial:
	var key := preset + ("_glow" if additive else "_ink")
	if not ramp_materials.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = LIGHT_SHADER if additive else INK_SHADER
		var stops: Array = Px.PAL[preset]
		var ramp := PackedColorArray()
		for i in 8:
			var at := float(i)*(stops.size()-1)/7.0
			ramp.append(Color(stops[floori(at)]).lerp(Color(stops[ceili(at)]),fmod(at,1.0)))
		paint.set_shader_parameter("ramp",ramp)
		ramp_materials[key] = paint
	return ramp_materials[key]

static func ordered_ids() -> Array[String]:
	if not _cached_ids.is_empty():
		return _cached_ids
	var buckets := {}
	for cat in CATEGORY_ORDER:
		buckets[cat] = [] as Array[String]
	for raw_id in Registry.ids():
		var sid := String(raw_id)
		var cat := sid.get_slice("/", 0)
		if not buckets.has(cat):
			buckets[cat] = [] as Array[String]
		(buckets[cat] as Array[String]).append(sid)
	for cat in CATEGORY_ORDER:
		var arr: Array[String] = buckets.get(cat, [])
		_cached_ids.append_array(arr)
	for k in buckets.keys():
		if String(k) not in CATEGORY_ORDER:
			_cached_ids.append_array(buckets[k])
	return _cached_ids

static func effect_info(px_id: String) -> Dictionary:
	return Registry.EFFECTS.get(px_id, {})

static func tuning_for(px_id: String) -> Dictionary:
	if TUNINGS.has(px_id):
		return TUNINGS[px_id]
	var info := effect_info(px_id)
	var orig_dur := clampf(float(info.get("duration", 0.9)), 0.25, 2.5)
	var size_arr: Array = info.get("size", [140, 100])
	var w := float(size_arr[0]) if size_arr.size() >= 1 else 140.0
	var sc := clampf(260.0 / maxf(w, 60.0), 1.0, 2.4)
	return {"start": 0.0, "dur": minf(orig_dur, 0.95), "scale": sc, "shift": Vector2.ZERO}

static func closest_palette(col: Color) -> String:
	if col.is_equal_approx(Color.WHITE) or (col.r > 0.92 and col.g > 0.86 and col.b > 0.62 and col.s < 0.36):
		return ""
	if col.r > 0.85 and col.g < 0.38 and col.b < 0.42:
		return "blood"
	if col.r > 0.85 and col.g >= 0.38 and col.g < 0.72 and col.b < 0.36:
		return "fire"
	if col.r > 0.85 and col.g >= 0.72 and col.b < 0.45:
		return "gold"
	if col.g > 0.72 and col.r < 0.55 and col.b < 0.65:
		return "poison"
	if col.b > 0.78 and col.r < 0.52 and col.g >= 0.62:
		return "ice"
	if col.b > 0.78 and col.r < 0.55 and col.g < 0.62:
		return "electric"
	if col.r > 0.55 and col.b > 0.72 and col.g < 0.55:
		return "arcane"
	return ""

static func spawn_effect(
	parent: Node,
	px_id: String,
	facing: int = 1,
	palette_preset: String = "",
	scale_mul: float = 1.0,
	target_duration: float = -1.0,
	start_override: float = -1.0,
	light_boost: float = 1.0,
	seed_val: int = -1,
	auto_free: bool = false,
	apply_shift: bool = true
) -> PixelFxNode:
	if parent == null or px_id.is_empty():
		return null
	var info := effect_info(px_id)
	if info.is_empty():
		return null
	var tune := tuning_for(px_id)
	var meta_dur := maxf(0.1, float(info.get("duration", 0.8)))
	var start_t := float(tune.start) if start_override < 0.0 else maxf(0.0, start_override)
	var base_dur := maxf(0.1, float(tune.dur))
	var want_dur := target_duration if target_duration > 0.0 else base_dur
	var clip_span := minf(meta_dur - start_t, maxf(0.18, want_dur * 1.45)) if not bool(info.get("loop", false)) else 0.0
	var active_span := clip_span if clip_span > 0.0 else want_dur
	var spd := clampf(active_span / maxf(want_dur, 0.08), 0.35, 4.5)

	var fx := PixelFxNode.new()
	if seed_val < 0 and CombatSheets.SHEETS.has(px_id):
		fx.baked_frames = CombatSheets.SHEETS[px_id]
		fx.baked_meta = info
	fx.effect = px_id
	fx.palette_preset = palette_preset if Px.PAL.has(palette_preset) else ""
	fx.flip = facing < 0 and fx.baked_frames != null
	fx.light = clampf(light_boost, 0.0, 3.0)
	fx.seed = seed_val
	fx.start_time = start_t
	fx.max_duration = clip_span
	fx.speed_scale = spd
	fx.free_when_done = auto_free
	fx.additive_light = true

	var px_scale := float(tune.scale) * maxf(0.15, scale_mul)
	fx.scale = Vector2.ONE * px_scale
	if facing < 0 and fx.baked_frames == null:
		# Mirror the fully drawn canvas so an asymmetric source cannot clip the left swing.
		fx.scale.x = -px_scale
	if apply_shift:
		var sh: Vector2 = tune.shift
		fx.position = Vector2(sh.x * float(facing) * px_scale, sh.y * px_scale)
	parent.add_child(fx)
	if fx.baked_frames != null:
		if not fx.palette_preset.is_empty():
			fx._color.material = _ramp_material(fx.palette_preset,false)
			fx._light.material = _ramp_material(fx.palette_preset,true)
		fx._light.self_modulate = Color(fx.light,fx.light,fx.light,1.0)
	return fx

# Workshop-only selections are prepared on Apply, before returning to the arena.
static func prepare_override(cfg: Dictionary) -> void:
	var id := String(cfg.get("px_id",""))
	if not Registry.EFFECTS.has(id) or CombatSheets.SHEETS.has(id): return
	var options := {}
	var preset := String(cfg.get("px_palette",""))
	if Px.PAL.has(preset): options.palette = Px.PAL[preset]
	var intensity := float(cfg.get("light",1.0))
	if intensity != 1.0: options.light = intensity
	var start := float(cfg.get("start_time",-1.0))
	if start < 0.0: start = float(tuning_for(id).start)
	var span := maxf(float(tuning_for(id).dur),float(cfg.get("life",0.0)))
	PixelFxNode.prebake(id,options,"",start+maxf(0.8,span*1.45))
