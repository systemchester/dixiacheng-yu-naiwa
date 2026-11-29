class_name FxTuner
extends RefCounted

## 全局原版 PixelFX 参数化注册表与运行时调参应用器：
## 统一托管 30 类游戏技能/打击/怪物特效 + 244 种 winkidney/pixelfx-godot 原版像素特效的绑定与实时覆写。

const OVERRIDES_META := &"dnf_fx_overrides"
const PixelFxNode := preload("res://addons/pixelfx/nodes/pixel_fx_2d.gd")
const PxHelper := preload("res://effects/px_fx_helper.gd")

const POSE_ANIM_ALIAS := {
	&"draw_slash": &"quick_pair",
	&"awaken2": &"frenzy",
	&"moon_slash": &"cut_1",
	&"full_moon": &"rise",
	&"charge_rise": &"rise",
	&"charge_finish": &"overhead",
	&"backstep_cut": &"air_return",
	&"reverse_cut": &"cut_2",
	&"dash_thrust": &"thrust",
}

const POSE_LIST: Array[StringName] = [
	&"slash_1", &"slash_2", &"slash_3",
	&"cut_1", &"cut_2", &"cut_3", &"cut_4",
	&"dual_1", &"dual_2", &"dual_3", &"dual_4",
	&"rise", &"charge_rise", &"charge_finish",
	&"slam", &"earth_crush", &"air_cut", &"air_return",
	&"thrust", &"dash_thrust", &"blood_sword",
	&"backstep_cut", &"reverse_cut", &"cross",
	&"moon_slash", &"full_moon", &"draw_slash",
	&"ghost_slash", &"focus", &"frenzy", &"eruption",
	&"soul_hand", &"soul_grasp", &"awaken", &"awaken_slash", &"awaken2",
	&"overhead", &"scoop", &"idle",
	&"mob_attack", &"mob_heavy", &"mob_cast",
	&"warden_idle", &"warden_walk", &"warden_attack", &"warden_heavy", &"warden_hurt", &"warden_death",
]

const TINT_PRESETS: Array[Dictionary] = [
	{"name": "原色默认", "color": Color.WHITE, "mix": 0.0},
	{"name": "钢金斩芒", "color": Color("#ffbe5c"), "mix": 0.85},
	{"name": "血狂绯红", "color": Color("#ff284c"), "mix": 0.90},
	{"name": "暴走炽焰", "color": Color("#ff6e28"), "mix": 0.88},
	{"name": "冰魄幽蓝", "color": Color("#55d8ff"), "mix": 0.88},
	{"name": "鬼神暗紫", "color": Color("#b46cff"), "mix": 0.88},
	{"name": "圣光翠绿", "color": Color("#6cf09b"), "mix": 0.85},
]

const CATALOG: Array[Dictionary] = [
	{"id": &"slash_fx", "name": "剑光斩击 (PixelFX)", "pose": &"slash_1", "offset": Vector2(64.0, -52.0), "trigger": 2, "slash_extra": true, "default_px": "melee/sword-slash", "variants": ["0 下劈斩", "1 上撩斩", "2 重劈裂波", "3 双刀交叉", "4 挑空上击", "5 旋风环斩", "6 突刺光束", "7 长枪横扫"]},
	{"id": &"flash_fx", "name": "打击爆闪与溅射 (PixelFX)", "pose": &"slash_1", "offset": Vector2(105.0, -64.0), "trigger": 2, "default_px": "impacts/hit-spark", "variants": ["0 钝击爆尘", "2 招架金星", "5 打击火花", "6 暴击星爆"]},
	{"id": &"draw_sweep", "name": "拔刀双层像素刀光", "pose": &"draw_slash", "offset": Vector2(0.0, -35.0), "trigger": 3, "default_px": "", "variants": ["双层全弧"]},
	{"id": &"ghost_blade", "name": "鬼斩双层鬼手刀光", "pose": &"ghost_slash", "offset": Vector2(96.0, -78.0), "trigger": 2, "default_px": "", "variants": ["双层刀光"]},
	{"id": &"cross_slash", "name": "十字斩 · 横斩痕", "pose": &"cross", "offset": Vector2(78.0, -104.0), "trigger": 0, "default_px": "", "variants": ["横斩痕"]},
	{"id": &"cross_finish", "name": "十字斩 · 终结十字", "pose": &"cross", "offset": Vector2(78.0, -104.0), "trigger": 11, "default_px": "", "variants": ["十字+弧月"]},
	{"id": &"slam_land", "name": "崩山击 · 落地角翼气浪", "pose": &"slam", "offset": Vector2(85.0, -58.0), "trigger": 5, "default_px": "", "variants": ["双拼合气浪"]},
	{"id": &"earth_lava", "name": "崩山裂地斩 · 岩浆池柱", "pose": &"earth_crush", "offset": Vector2(140.0, -35.0), "trigger": 11, "default_px": "", "variants": ["裂坑+抛石+血柱"]},
	{"id": &"crush_blade", "name": "崩山裂地斩 · 武器附魔", "pose": &"earth_crush", "offset": Vector2(96.0, -76.0), "trigger": 11, "default_px": "", "variants": ["land段", "charge段"]},
	{"id": &"eruption", "name": "怒气爆发 · 冲天血柱", "pose": &"eruption", "offset": Vector2(0.0, 0.0), "trigger": 6, "default_px": "", "variants": ["爆发火柱"]},
	{"id": &"berserk_ring", "name": "暴走 · 红环震波", "pose": &"frenzy", "offset": Vector2(0.0, 0.0), "trigger": 6, "default_px": "", "variants": ["暴走红环"]},
	{"id": &"blood_burst", "name": "血之狂暴 · 起手血光", "pose": &"focus", "offset": Vector2(54.0, -99.0), "trigger": 0, "default_px": "", "variants": ["掌心血光"]},
	{"id": &"blood_fury", "name": "血之狂暴 · 周身飘血", "pose": &"idle", "offset": Vector2(0.0, -74.0), "trigger": 0, "default_px": "", "variants": ["循环飘血"]},
	{"id": &"soul_hand", "name": "噬魂之手 · 吸取与喷流", "pose": &"soul_hand", "offset": Vector2(54.0, -99.0), "trigger": 2, "default_px": "", "variants": ["0 吸取粒子", "1 喷流爆发"]},
	{"id": &"soul_grasp", "name": "噬魂封魔斩 · 吸取爆发", "pose": &"soul_grasp", "offset": Vector2(54.0, -99.0), "trigger": 6, "default_px": "", "variants": ["0 吸取五弧", "1 斩击爆发"]},
	{"id": &"silver_wave", "name": "银光落刃 · 地面波纹", "pose": &"slam", "offset": Vector2(0.0, 0.0), "trigger": 5, "default_px": "", "variants": ["反向叠波纹"]},
	{"id": &"landing_burst", "name": "落地重击 · 金环尘浪", "pose": &"slam", "offset": Vector2(0.0, 0.0), "trigger": 5, "default_px": "", "variants": ["着色器尘环"]},
	{"id": &"awaken_blade", "name": "一觉 · 背后悬刀闪光", "pose": &"awaken", "offset": Vector2(-30.0, -70.0), "trigger": 7, "default_px": "", "variants": ["悬刀+闪光"]},
	{"id": &"awaken_change", "name": "一觉 · 拔刀蓄力刀光", "pose": &"awaken_slash", "offset": Vector2(-30.0, -70.0), "trigger": 0, "default_px": "", "variants": ["蓄力双叠"]},
	{"id": &"awaken_slash", "name": "一觉 · 劈砍与捞斩刀光", "pose": &"awaken_slash", "offset": Vector2(78.0, -104.0), "trigger": 5, "default_px": "", "variants": ["0 向下劈砍", "1 上挑捞斩"]},
	{"id": &"awaken_lava_base", "name": "一觉 · 地面裂岩熔岩", "pose": &"awaken_slash", "offset": Vector2(198.0, -46.0), "trigger": 5, "default_px": "", "variants": ["0 岩石顶破(d)", "1 熔岩基底(n)"]},
	{"id": &"awaken_lava_burst", "name": "一觉 · 砸地爆闪碎石", "pose": &"awaken_slash", "offset": Vector2(198.0, -46.0), "trigger": 7, "default_px": "", "variants": ["爆闪组"]},
	{"id": &"awaken_lava_pillar", "name": "一觉 · 冲天火柱与烟", "pose": &"awaken_slash", "offset": Vector2(198.0, -46.0), "trigger": 7, "default_px": "", "variants": ["火柱+飞石"]},
	{"id": &"awaken2_sphere", "name": "二觉 · 聚雾金球 (24帧)", "pose": &"awaken2", "offset": Vector2(0.0, -98.0), "trigger": 0, "default_px": "", "variants": ["一二阶段金球"]},
	{"id": &"awaken2_stage345", "name": "二觉 · 龙卷星爆 (52帧)", "pose": &"awaken2", "offset": Vector2(0.0, -248.0), "trigger": 0, "default_px": "", "variants": ["三四五阶段"]},
	{"id": &"awaken2_finale", "name": "二觉 · 全屏爆闪光环", "pose": &"awaken2", "offset": Vector2(0.0, -248.0), "trigger": 8, "default_px": "", "variants": ["黑幕+光环+白闪"]},
	{"id": &"enemy_slash", "name": "怪物 · 近战爪刀挥砍", "pose": &"mob_attack", "offset": Vector2(36.0, -34.0), "trigger": 3, "default_px": "melee/claw-swipe", "variants": ["0 普通挥击 (claw-swipe)", "1 首领重击 (heavy-cleave)"]},
	{"id": &"enemy_burst", "name": "怪物 · 震地冲击波", "pose": &"mob_heavy", "offset": Vector2(0.0, -10.0), "trigger": 4, "default_px": "impacts/ground-slam", "variants": ["地面冲击波 (ground-slam)"]},
	{"id": &"bleed_fx", "name": "出血异常 · 跳血泼溅", "pose": &"slash_1", "offset": Vector2(96.0, -96.0), "trigger": 2, "default_px": "", "variants": ["随机出血"]},
	{"id": &"awaken_mark", "name": "觉醒印记 · 魔眼血印", "pose": &"awaken", "offset": Vector2(88.0, -76.0), "trigger": 7, "default_px": "", "variants": ["敌人血印"]},
]

static func is_monster_pose(pose: StringName) -> bool:
	return pose in [
		&"mob_attack", &"mob_heavy", &"mob_cast",
		&"warden_idle", &"warden_walk", &"warden_attack",
		&"warden_heavy", &"warden_hurt", &"warden_death",
	]

static func resolve_anim(sf: SpriteFrames, pose: StringName) -> StringName:
	if is_monster_pose(pose):
		return &"attack"
	if sf != null and sf.has_animation(pose):
		return pose
	var alias: StringName = POSE_ANIM_ALIAS.get(pose, &"slash_1")
	if sf != null and sf.has_animation(alias):
		return alias
	return &"slash_1"

static func entry_for(fx_id: StringName) -> Dictionary:
	for item: Dictionary in CATALOG:
		if item.id == fx_id:
			return item
	return CATALOG[0]

static func default_cfg(fx_id: StringName) -> Dictionary:
	var item := entry_for(fx_id)
	return {
		"offset": item.offset,
		"scale": 1.0,
		"rot_deg": 0.0,
		"speed": 1.0,
		"alpha": 1.0,
		"tint_idx": 0,
		"tint": Color.WHITE,
		"tint_mix": 0.0,
		"variant": 0,
		"pose": item.pose,
		"trigger_frame": int(item.trigger),
		"px_id": String(item.get("default_px", "")),
		"px_palette": "",
		"start_time": -1.0,
		"light": 1.0,
	}

static func sync_engine_meta(overrides: Dictionary) -> void:
	Engine.set_meta(OVERRIDES_META, overrides)

static func get_override(fx_id: StringName) -> Dictionary:
	var all: Variant = Engine.get_meta(OVERRIDES_META, {})
	if all is Dictionary and (all as Dictionary).has(fx_id):
		return (all as Dictionary)[fx_id]
	return {}

static func apply(node: Node, fx_id: StringName, facing: int = 1, cfg_override: Dictionary = {}) -> void:
	if node == null:
		return
	var cfg: Dictionary = cfg_override if not cfg_override.is_empty() else get_override(fx_id)
	if cfg.is_empty():
		return
	var base_offset: Vector2 = entry_for(fx_id).offset
	var off: Vector2 = cfg.get("offset", base_offset)
	var delta_off := off - base_offset
	if node is Node2D:
		var n2d := node as Node2D
		n2d.position += Vector2(delta_off.x * float(facing), delta_off.y)
		var sc := clampf(float(cfg.get("scale", 1.0)), 0.25, 3.5)
		n2d.scale *= sc
		var rot := float(cfg.get("rot_deg", 0.0))
		n2d.rotation += deg_to_rad(rot * float(facing))
	if node is CanvasItem:
		var ci := node as CanvasItem
		var alpha := clampf(float(cfg.get("alpha", 1.0)), 0.05, 1.0)
		var tint_col: Color = cfg.get("tint", Color.WHITE)
		var mix_amt := clampf(float(cfg.get("tint_mix", 0.0)), 0.0, 1.0)
		var mul := Color.WHITE.lerp(tint_col, mix_amt)
		ci.modulate = Color(ci.modulate.r * mul.r, ci.modulate.g * mul.g, ci.modulate.b * mul.b, ci.modulate.a * alpha)
	# 若用户为原有 DNF 特效（如怒气爆发/十字斩等）指定了原版 PixelFX 替换效果，则自动切换为原版 PixelFX 播放
	if not (node is SlashFx or node is FlashFx or node is EnemyAttackFx):
		var px_id := String(cfg.get("px_id", ""))
		if not px_id.is_empty():
			for ch in node.get_children():
				if ch is CanvasItem:
					(ch as CanvasItem).visible = false
			var pal := String(cfg.get("px_palette", ""))
			var st := float(cfg.get("start_time", -1.0))
			var lv := float(cfg.get("light", 1.0))
			var local_facing := facing
			if node is Node2D and (node as Node2D).global_transform.determinant() < 0:
				local_facing = -local_facing
			PxHelper.spawn_effect(node, px_id, local_facing, pal, 1.0, -1.0, st, lv, -1, false, true)
	var spd := clampf(float(cfg.get("speed", 1.0)), 0.2, 3.0)
	if not is_equal_approx(spd, 1.0):
		apply_speed_recursive(node, spd)

static func apply_speed_recursive(node: Node, spd: float) -> void:
	if node == null:
		return
	if node is AnimatedSprite2D:
		(node as AnimatedSprite2D).speed_scale *= spd
	if node is PixelFxNode:
		(node as PixelFxNode).speed_scale *= spd
	if "_life" in node:
		node.set("_life", maxf(0.04, float(node.get("_life")) / spd))
	if "_speed" in node:
		node.set("_speed", float(node.get("_speed")) * spd)
	for child in node.get_children():
		apply_speed_recursive(child, spd)

static func apply_tint_recursive(node: Node, cfg: Dictionary) -> void:
	if node == null or cfg.is_empty():
		return
	var alpha := clampf(float(cfg.get("alpha", 1.0)), 0.05, 1.0)
	var tint_col: Color = cfg.get("tint", Color.WHITE)
	var mix_amt := clampf(float(cfg.get("tint_mix", 0.0)), 0.0, 1.0)
	var mul := Color.WHITE.lerp(tint_col, mix_amt)
	mul.a = alpha
	if node is CanvasItem:
		var ci := node as CanvasItem
		ci.modulate = Color(ci.modulate.r * mul.r, ci.modulate.g * mul.g, ci.modulate.b * mul.b, ci.modulate.a * mul.a)

static func spawn_preview(fx_id: StringName, stage_root: Node2D, hero_sprite: AnimatedSprite2D, origin: Vector2, facing: int, cfg: Dictionary) -> Node2D:
	var custom_px := String(cfg.get("px_id", ""))
	if fx_id == &"slash_fx":
		var pal_idx := clampi(int(cfg.get("tint_idx", 0)), 0, TINT_PRESETS.size() - 1)
		var preset: Dictionary = TINT_PRESETS[pal_idx]
		var fury := pal_idx == 2
		var frenzy := pal_idx == 3
		var colors := SlashFx.resolve_palette(fury, frenzy, preset.color, pal_idx >= 4)
		if pal_idx == 1:
			colors = SlashFx.resolve_palette(false, false, Color.WHITE, false)
		var off: Vector2 = cfg.get("offset", Vector2(64.0, -52.0))
		var drift: Vector2 = cfg.get("drift", Vector2(10.0, 6.0))
		var reach: float = float(cfg.get("reach", 132.0))
		var st := int(cfg.get("variant", 0))
		var sc := float(cfg.get("scale", 1.0))
		var rot := float(cfg.get("rot_deg", 0.0))
		var life := float(cfg.get("life", 0.28))
		var spd := clampf(float(cfg.get("speed", 1.0)), 0.2, 3.0)
		var where := Vector2(off.x * float(facing), off.y)
		var dvec := Vector2(drift.x * float(facing), drift.y)
		var fx := SlashFx.spawn(hero_sprite, cfg.get("pose", &"slash_1"), where, facing, colors, reach, st, true, dvec, sc, rot, life / spd, cfg)
		if fx != null:
			fx.modulate.a = clampf(float(cfg.get("alpha", 1.0)), 0.05, 1.0)
		return fx

	var pivot := Node2D.new()
	stage_root.add_child(pivot)
	var off: Vector2 = cfg.get("offset", Vector2.ZERO)
	pivot.position = origin + Vector2(off.x * float(facing), off.y)
	pivot.scale = Vector2.ONE * clampf(float(cfg.get("scale", 1.0)), 0.25, 3.5)
	pivot.rotation = deg_to_rad(float(cfg.get("rot_deg", 0.0)) * float(facing))
	apply_tint_recursive(pivot, cfg)
	var variant := int(cfg.get("variant", 0))
	var spd := clampf(float(cfg.get("speed", 1.0)), 0.2, 3.0)
	var pal := String(cfg.get("px_palette", ""))
	var st_time := float(cfg.get("start_time", -1.0))
	var light_v := float(cfg.get("light", 1.0))

	if fx_id not in [&"flash_fx", &"enemy_slash", &"enemy_burst"] and not custom_px.is_empty():
		var px_custom := PxHelper.spawn_effect(pivot, custom_px, facing, pal, 1.0, -1.0, st_time, light_v, -1, false, true)
		if px_custom != null and not is_equal_approx(spd, 1.0):
			px_custom.speed_scale *= spd
		return pivot

	match fx_id:
		&"flash_fx":
			var icons := [0, 2, 5, 6]
			var icon_id: int = icons[clampi(variant, 0, icons.size() - 1)]
			var ff := FlashFx.new()
			ff._px_id = custom_px
			ff._px_palette = pal
			ff._px_light = light_v
			ff._px_start = st_time
			pivot.add_child(ff)
			ff.configure(icon_id, facing, 1.35, 0.24, Color.WHITE)
		&"draw_sweep":
			var sheet := preload("res://art/pixelfx/draw_slash.png")
			for layer in 2:
				var arc := Sprite2D.new()
				arc.texture = sheet
				arc.hframes = 5
				arc.vframes = 8
				arc.centered = false
				arc.scale = Vector2(2.45 * float(facing), 1.6)
				arc.position = Vector2(0.0, -18.0 if layer == 0 else 18.0)
				arc.offset = Vector2(-104.0, -84.0)
				arc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var first := layer * 20
				arc.frame = first
				pivot.add_child(arc)
				preload("res://effects/pixel_fx.gd").grid(arc, sheet.get_size() / Vector2(5, 8), 5, first, first + 19, 20.0 / 0.34 * spd)
		&"ghost_blade":
			var gb := GhostBladeFx.spawn(pivot, facing)
			gb.position = Vector2.ZERO
		&"cross_slash":
			var cs := CrossSlashFx.spawn_slash(pivot, pivot.global_position, facing)
			cs.position = Vector2.ZERO
		&"cross_finish":
			CrossSlashFx.spawn_finish(pivot, pivot.global_position, facing)
		&"slam_land":
			SlamLandFx.spawn(pivot, Vector2.ZERO, facing)
			var children := pivot.get_children()
			if children.size() >= 2:
				(children[0] as Node2D).position = Vector2(SlamLandFx.WING_OFFSET.x * float(facing), SlamLandFx.WING_OFFSET.y)
				(children[1] as Node2D).position = Vector2(SlamLandFx.HORN_OFFSET.x * float(facing), SlamLandFx.HORN_OFFSET.y)
		&"earth_lava":
			var el := EarthLavaFx.spawn(pivot, Vector2.ZERO, facing)
			el.position = Vector2.ZERO
		&"crush_blade":
			var cb := AnimatedSprite2D.new()
			cb.sprite_frames = preload("res://art/fx_crush_blade_frames.tres")
			cb.animation = &"charge" if variant == 1 else &"land"
			cb.centered = true
			cb.flip_h = facing < 0
			pivot.add_child(cb)
			preload("res://effects/pixel_fx.gd").play_clip(cb)
		&"eruption":
			var er := EruptionFx.spawn(pivot, pivot.global_position)
			er.position = Vector2.ZERO
		&"berserk_ring":
			var bk := BerserkFx.spawn(pivot, pivot.global_position)
			bk.position = Vector2.ZERO
		&"blood_burst":
			BloodBurstFx.spawn(pivot, Vector2.ZERO, facing)
		&"blood_fury":
			var bf := BloodFuryFx.new()
			pivot.add_child(bf)
		&"soul_hand":
			var sh := SoulHandFx.spawn(pivot, Vector2.ZERO, facing, null)
			if variant == 1:
				sh.call_deferred("play_spit", 2)
		&"soul_grasp":
			var sg := SoulGraspFx.spawn(pivot, Vector2.ZERO, facing, null)
			if variant == 1:
				sg.call_deferred("play_slash")
		&"silver_wave":
			SilverWaveFx.spawn(pivot, pivot.global_position)
			for ch in pivot.get_children():
				(ch as Node2D).position = Vector2.ZERO
		&"landing_burst":
			var lb := preload("res://effects/landing_burst.gd").new()
			pivot.add_child(lb)
		&"awaken_blade":
			var ab := AwakenBladeFx.spawn(pivot)
			ab.set_facing(facing)
			ab.position = Vector2.ZERO
		&"awaken_change":
			AwakenSlashFx.spawn_change(pivot, facing)
			for ch in pivot.get_children():
				ch.position = Vector2.ZERO
		&"awaken_slash":
			AwakenSlashFx.spawn_slash(pivot, facing, variant == 1)
			for ch in pivot.get_children():
				ch.position = Vector2.ZERO
		&"awaken_lava_base":
			var base_off := Vector2(AwakenLavaFx.BASE_OFFSET.x * float(facing), AwakenLavaFx.BASE_OFFSET.y)
			if variant == 1:
				AwakenLavaFx.spawn_base_n(pivot, -base_off, facing)
			else:
				AwakenLavaFx.spawn_base_d(pivot, -base_off, facing)
		&"awaken_lava_burst":
			AwakenLavaFx.spawn_burst(pivot, Vector2.ZERO, facing)
		&"awaken_lava_pillar":
			AwakenLavaFx.spawn_pillar(pivot, Vector2.ZERO, facing, 2)
		&"awaken2_sphere":
			var rs := RivenSphereAllInOneFx.spawn(pivot, facing, spd)
			rs.position = Vector2.ZERO
		&"awaken2_stage345":
			var r3 := RivenStage345Fx.spawn(pivot, facing, spd)
			r3.position = Vector2.ZERO
		&"awaken2_finale":
			var halo := Sprite2D.new()
			halo.texture = RivenFinaleFlashFx.HALO
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			halo.material = mat
			halo.scale = Vector2.ONE * 0.65
			pivot.add_child(halo)
			var tw := halo.create_tween()
			tw.tween_property(halo, "scale", Vector2.ONE * 2.2, 0.45 / spd).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.parallel().tween_property(halo, "modulate:a", 0.0, 0.45 / spd)
			tw.tween_callback(halo.queue_free)
		&"enemy_slash":
			var es := EnemyAttackFx.new()
			es._mode = EnemyAttackFx.Mode.SLASH
			es._face = 1 if facing >= 0 else -1
			es._reach = 112.0
			es._tint = Color("#ff704e")
			es._heavy = variant == 1
			es._life = 0.34 if variant == 1 else 0.26
			es._px_id = custom_px
			es._px_palette = pal
			es._px_light = light_v
			es._px_start = st_time
			pivot.add_child(es)
		&"enemy_burst":
			var eb := EnemyAttackFx.new()
			eb._mode = EnemyAttackFx.Mode.BURST
			eb._face = 1 if facing >= 0 else -1
			eb._radii = Vector2(96.0, 38.0)
			eb._tint = Color("#ffd184")
			eb._life = 0.36
			eb._px_id = custom_px
			eb._px_palette = pal
			eb._px_light = light_v
			eb._px_start = st_time
			pivot.add_child(eb)
		&"bleed_fx":
			var bl := BleedFx.spawn(pivot, 0.0, facing)
			bl.position = Vector2.ZERO
		&"awaken_mark":
			AwakenMarkFx.apply(pivot)
			for ch in pivot.get_children():
				ch.position = Vector2.ZERO

	if not is_equal_approx(spd, 1.0):
		apply_speed_recursive(pivot, spd)
	return pivot
