extends Control

const FONT = preload("res://arena/ui_font.tres")
const WINDOW = preload("res://art/ui/iron/window.tres")
const RAIL = preload("res://art/ui/iron/rail.tres")
const BTN_NORMAL = preload("res://art/ui/enter_normal.png")
const BTN_HOT = preload("res://art/ui/enter_hover.png")
const FIGHTER_FRAMES: SpriteFrames = preload("res://art/fighter_frames.tres")
const PlayerScript = preload("res://actors/player.gd")
const MonsterMotion := preload("res://world/monster_motion.gd")
const PxHelper := preload("res://effects/px_fx_helper.gd")

const GOLD := Color("#f3ce88")
const LIGHT := Color("#fff3dd")
const MUTED := Color("#b7c0cc")
const CYAN := Color("#74e5ff")
const CRIMSON := Color("#ff684a")
const GREEN := Color("#7ce89e")

const STAGE_RECT := Rect2(14.0, 52.0, 484.0, 428.0)
const PANEL_RECT := Rect2(508.0, 52.0, 438.0, 428.0)
const PREVIEW_ORIGIN := Vector2(228.0, 326.0)

const ROW_Y0 := 62.0
const ROW_H := 26.8
const CTRL_M_X := 654.0
const CTRL_P_X := 906.0
const BTN_W := 26.0
const BTN_H := 20.0

var clip_host: Control
var preview_world: Node2D
var preview_fx_layer: Node2D
var sprite: AnimatedSprite2D
var mob_sprite: Sprite2D
var mob_motion: MonsterMotion

var fx_index := 0
var cfg: Dictionary = {}
var drift_val := Vector2(10.0, 6.0)
var reach_val := 124.0
var life_val := 0.28
var anim_speed := 0.65
var view_scale := 1.0
var facing := 1
var playing := true
var looping := true

var _frame_clock := 0.0
var _cur_frame := 0
var _fired_this_cycle := false
var _selected_row := 0
var _hover_id := ""
var _dragging_anchor := false
var _toast := ""
var _toast_left := 0.0
var _px_pool: Array[String] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_px_pool = PxHelper.ordered_ids()

	clip_host = Control.new()
	clip_host.position = STAGE_RECT.position + Vector2(6.0, 6.0)
	clip_host.size = Vector2(STAGE_RECT.size.x - 12.0, 332.0)
	clip_host.clip_contents = true
	clip_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_host.z_index = 8
	add_child(clip_host)

	preview_world = Node2D.new()
	preview_world.position = PREVIEW_ORIGIN - clip_host.position
	clip_host.add_child(preview_world)

	preview_fx_layer = Node2D.new()
	preview_fx_layer.z_index = 15
	preview_world.add_child(preview_fx_layer)

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = FIGHTER_FRAMES
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(0.0, -154.0)
	sprite.z_index = 10
	sprite.pause()
	preview_world.add_child(sprite)

	mob_sprite = Sprite2D.new()
	mob_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mob_sprite.scale = Vector2.ONE * 1.45
	mob_sprite.z_index = 10
	mob_sprite.visible = false
	preview_world.add_child(mob_sprite)
	mob_motion = MonsterMotion.new(mob_sprite, "bone_ronin")

	_load_fx(0)
	set_process(true)

func _entry() -> Dictionary:
	return FxTuner.CATALOG[fx_index]

func _current_fx_id() -> StringName:
	return _entry().id

func _current_pose() -> StringName:
	return cfg.get("pose", _entry().pose)

func _load_fx(idx: int) -> void:
	fx_index = posmod(idx, FxTuner.CATALOG.size())
	var item := _entry()
	var fx_id: StringName = item.id
	cfg = FxTuner.default_cfg(fx_id)
	# Keep px_id empty when auto-mapped from style/icon so variant switching updates smoothly
	if fx_id in [&"slash_fx", &"flash_fx", &"enemy_slash", &"enemy_burst"]:
		cfg["px_id"] = ""
	var pose: StringName = item.pose
	if fx_id == &"slash_fx":
		cfg["px_palette"] = "gold"
		cfg["light"] = 0.74
		var anchor: Array = PlayerScript.BLADE_ANCHORS.get(pose, [Vector2(64.0, -52.0), Vector2(10.0, 6.0)])
		var tune: Dictionary = PlayerScript.BLADE_TUNING.get(pose, {})
		cfg["offset"] = anchor[0]
		drift_val = anchor[1]
		life_val = float(tune.get("life", 0.28))
		cfg["scale"] = float(tune.get("scale", 1.0))
		cfg["rot_deg"] = float(tune.get("rot", 0.0))
		var hits: Array = PlayerScript.HITS.get(pose, [])
		reach_val = float(hits[0][1]) * 0.88 if not hits.is_empty() else 128.0
		cfg["trigger_frame"] = PlayerScript.swing_frame(pose, hits[0][0]) if not hits.is_empty() else cfg.trigger_frame
		cfg["variant"] = int(SlashFx.style_for_action(pose))
	else:
		drift_val = Vector2.ZERO
		reach_val = 128.0
		life_val = 0.28
	if Journey.debug_fx_overrides.has(fx_id):
		var saved: Dictionary = Journey.debug_fx_overrides[fx_id]
		for k in saved.keys():
			cfg[k] = saved[k]
		if saved.has("drift"): drift_val = saved["drift"]
		if saved.has("reach"): reach_val = float(saved["reach"])
		if saved.has("life"): life_val = float(saved["life"])
	elif fx_id == &"slash_fx" and Journey.debug_slash_overrides.has(pose):
		var scfg: Dictionary = Journey.debug_slash_overrides[pose]
		for k in ["offset", "scale", "rot_deg", "trigger_frame", "px_id", "px_palette", "start_time", "light", "alpha", "speed", "tint", "tint_mix", "tint_idx"]:
			if scfg.has(k):
				cfg[k] = scfg[k]
		if scfg.has("style"):
			cfg["variant"] = int(scfg["style"])
		drift_val = scfg.get("drift", drift_val)
		reach_val = float(scfg.get("reach", reach_val))
		life_val = float(scfg.get("life", life_val))
	_reset_playback(true)

func _sync_pose_defaults_if_slash() -> void:
	if _current_fx_id() != &"slash_fx":
		return
	var pose := _current_pose()
	var anchor: Array = PlayerScript.BLADE_ANCHORS.get(pose, [Vector2(68.0, -66.0), Vector2(10.0, 6.0)])
	var tune: Dictionary = PlayerScript.BLADE_TUNING.get(pose, {})
	cfg["offset"] = anchor[0]
	drift_val = anchor[1]
	life_val = float(tune.get("life", 0.28))
	cfg["scale"] = float(tune.get("scale", 1.0))
	cfg["rot_deg"] = float(tune.get("rot", 0.0))
	var hits: Array = PlayerScript.HITS.get(pose, [])
	reach_val = float(hits[0][1]) * 0.88 if not hits.is_empty() else 128.0
	cfg["trigger_frame"] = PlayerScript.swing_frame(pose, int(hits[0][0])) if not hits.is_empty() else mini(2, maxi(0, _frame_count() - 1))
	cfg["variant"] = int(SlashFx.style_for_action(pose))
	cfg["px_id"] = ""
	if Journey.debug_slash_overrides.has(pose):
		var scfg: Dictionary = Journey.debug_slash_overrides[pose]
		for k in ["offset", "scale", "rot_deg", "trigger_frame", "px_id", "px_palette", "start_time", "light", "alpha", "speed", "tint", "tint_mix", "tint_idx"]:
			if scfg.has(k):
				cfg[k] = scfg[k]
		if scfg.has("style"):
			cfg["variant"] = int(scfg["style"])
		drift_val = scfg.get("drift", drift_val)
		reach_val = float(scfg.get("reach", reach_val))
		life_val = float(scfg.get("life", life_val))

func _using_monster() -> bool:
	return FxTuner.is_monster_pose(_current_pose())

func _monster_clip() -> StringName:
	match _current_pose():
		&"mob_heavy", &"warden_heavy":
			return &"heavy"
		&"mob_cast":
			return &"cast"
		&"warden_idle":
			return &"idle"
		&"warden_walk":
			return &"walk"
		&"warden_hurt":
			return &"hurt"
		&"warden_death":
			return &"death"
		_:
			return &"attack"

func _anim_name() -> StringName:
	return FxTuner.resolve_anim(FIGHTER_FRAMES, _current_pose())

func _frame_count() -> int:
	if _using_monster() and mob_motion != null:
		var clip := _monster_clip()
		if mob_motion.has_clip(clip):
			return maxi(1, mob_motion.clips.get_frame_count(clip))
		return maxi(1, mob_motion.clips.get_frame_count(&"attack"))
	return maxi(1, FIGHTER_FRAMES.get_frame_count(_anim_name()))

func _anim_fps() -> float:
	if _using_monster() and mob_motion != null:
		var clip := _monster_clip()
		var use_clip := clip if mob_motion.has_clip(clip) else &"attack"
		return maxf(4.0, float(mob_motion.clips.get_animation_speed(use_clip)))
	return maxf(4.0, float(FIGHTER_FRAMES.get_animation_speed(_anim_name())))

var _mob_species := ""

func _monster_species_for_pose() -> String:
	var pose := _current_pose()
	if String(pose).begins_with("warden_"):
		return "chain_warden"
	match pose:
		&"mob_heavy":
			return "borodin"
		&"mob_cast":
			return "cap_hexer"
		_:
			return "bone_ronin"

func _ensure_monster_rig() -> void:
	var sp := _monster_species_for_pose()
	if _mob_species == sp and mob_motion != null:
		return
	_mob_species = sp
	mob_motion = MonsterMotion.new(mob_sprite, sp)
	mob_motion.pose(&"idle", 0.0)
	if sp == "chain_warden":
		mob_sprite.scale = Vector2.ONE * 0.58
	elif mob_sprite.texture != null:
		var fit := clampf(122.0 / maxf(float(mob_sprite.texture.get_height()), 32.0), 0.32, 1.8)
		mob_sprite.scale = Vector2.ONE * fit

func _apply_actor_frame() -> void:
	if _using_monster():
		_ensure_monster_rig()
	var count := _frame_count()
	var idx := clampi(_cur_frame, 0, count - 1)
	if _using_monster():
		sprite.visible = false
		mob_sprite.visible = true
		mob_sprite.flip_h = facing > 0
		var clip := _monster_clip()
		if not mob_motion.has_clip(clip):
			clip = &"attack"
		var phase := float(idx) / float(maxi(1, count - 1))
		mob_motion.pose(clip, phase)
	else:
		mob_sprite.visible = false
		sprite.visible = true
		sprite.animation = _anim_name()
		sprite.flip_h = facing < 0
		sprite.frame = idx

func _reset_playback(fire_if_zero := false) -> void:
	_clear_active_fx()
	_cur_frame = 0
	_frame_clock = 0.0
	_fired_this_cycle = false
	_apply_actor_frame()
	var trig := clampi(int(cfg.get("trigger_frame", 0)), 0, _frame_count() - 1)
	if fire_if_zero and trig == 0:
		_spawn_preview_fx()
		_fired_this_cycle = true
	queue_redraw()

func _clear_active_fx() -> void:
	for parent_node: Node in [preview_fx_layer, sprite, mob_sprite]:
		for ch in parent_node.get_children():
			ch.queue_free()

func _spawn_preview_fx() -> void:
	_clear_active_fx()
	var full_cfg := cfg.duplicate(true)
	full_cfg["drift"] = drift_val
	full_cfg["reach"] = reach_val
	full_cfg["life"] = life_val
	var effect := FxTuner.spawn_preview(_current_fx_id(), preview_fx_layer, sprite, Vector2.ZERO, facing, full_cfg)
	if effect is SlashFx and playing:
		effect.set_playback_rate(anim_speed)

func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left = maxf(0.0, _toast_left - delta)
	preview_world.scale = Vector2.ONE * view_scale
	if playing:
		var count := _frame_count()
		var fps := _anim_fps() * anim_speed
		_frame_clock += delta * fps
		var next_f := int(floor(_frame_clock))
		if next_f >= count:
			if looping:
				_frame_clock = 0.0
				_cur_frame = 0
				_fired_this_cycle = false
			else:
				_cur_frame = count - 1
				playing = false
		else:
			_cur_frame = next_f
		_apply_actor_frame()
		var trig := clampi(int(cfg.get("trigger_frame", 0)), 0, count - 1)
		if not _fired_this_cycle and _cur_frame >= trig:
			_fired_this_cycle = true
			_spawn_preview_fx()
	queue_redraw()

func _default_px_for_current() -> String:
	var fx_id := _current_fx_id()
	var v := int(cfg.get("variant", 0))
	match fx_id:
		&"slash_fx":
			return SlashFx.default_effect_for_style(clampi(v, 0, 7) as SlashFx.Style)
		&"flash_fx":
			var icons := [0, 2, 5, 6]
			return FlashFx.default_effect_for_icon(icons[clampi(v, 0, icons.size() - 1)], 1.35)
		&"enemy_slash":
			return "melee/heavy-cleave" if v == 1 else "melee/claw-swipe"
		&"enemy_burst":
			return "impacts/ground-slam"
		_:
			return ""

func _row_minus_rect(r: int) -> Rect2:
	return Rect2(CTRL_M_X, ROW_Y0 + float(r) * ROW_H + 3.0, BTN_W, BTN_H)

func _row_plus_rect(r: int) -> Rect2:
	return Rect2(CTRL_P_X, ROW_Y0 + float(r) * ROW_H + 3.0, BTN_W, BTN_H)

func _stage_buttons() -> Array[Dictionary]:
	var y := 436.0
	return [
		{"id": "step_prev", "label": "<帧", "rect": Rect2(22.0, y, 48.0, 30.0)},
		{"id": "play_pause", "label": "暂停" if playing else "播放", "rect": Rect2(74.0, y, 54.0, 30.0)},
		{"id": "step_next", "label": "帧>", "rect": Rect2(132.0, y, 48.0, 30.0)},
		{"id": "toggle_loop", "label": "循环:" + ("开" if looping else "关"), "rect": Rect2(184.0, y, 72.0, 30.0)},
		{"id": "facing_btn", "label": "朝向:" + ("右" if facing > 0 else "左"), "rect": Rect2(260.0, y, 68.0, 30.0)},
		{"id": "zoom_btn", "label": "视角:%.2fx" % view_scale, "rect": Rect2(332.0, y, 80.0, 30.0)},
		{"id": "replay_fx", "label": "重放 R", "rect": Rect2(416.0, y, 72.0, 30.0)},
	]

func _bottom_buttons() -> Array[Dictionary]:
	var y := 490.0
	return [
		{"id": "apply", "label": "应用到游戏", "rect": Rect2(18.0, y, 166.0, 40.0), "primary": true},
		{"id": "copy", "label": "复制参数配置", "rect": Rect2(196.0, y, 166.0, 40.0), "primary": false},
		{"id": "reset", "label": "重置当前特效", "rect": Rect2(374.0, y, 160.0, 40.0), "primary": false},
		{"id": "reset_all", "label": "清空全部覆写", "rect": Rect2(546.0, y, 160.0, 40.0), "primary": false},
		{"id": "back", "label": "返回登录(Esc)", "rect": Rect2(764.0, y, 180.0, 40.0), "primary": false},
	]

func _rows_data() -> Array[Dictionary]:
	var item := _entry()
	var vars: Array = item.variants
	var var_idx := clampi(int(cfg.get("variant", 0)), 0, maxi(0, vars.size() - 1))
	var px_id := String(cfg.get("px_id", ""))
	var def_px := _default_px_for_current()
	var px_label := ""
	if px_id.is_empty():
		px_label = "默认:%s" % def_px if not def_px.is_empty() else "保持原版 DNF 特效"
	else:
		var pos_idx := _px_pool.find(px_id) + 1
		px_label = "%s (%d/%d)" % [px_id, pos_idx, _px_pool.size()]
	var pal_id := String(cfg.get("px_palette", ""))
	var pal_name := "原版原生配色"
	for p: Dictionary in PxHelper.PALETTE_PRESETS:
		if p.id == pal_id:
			pal_name = p.name
			break
	var off: Vector2 = cfg.get("offset", Vector2.ZERO)
	var is_slash := _current_fx_id() == &"slash_fx"
	var metric_label := "挥砍范围" if is_slash else "辉光强度"
	var metric_val := "%.0f px" % reach_val if is_slash else "%.1fx" % float(cfg.get("light", 1.0))
	var st_val := float(cfg.get("start_time", -1.0))
	var st_text := "自动裁剪" if st_val < 0.0 else "%.2fs" % st_val
	var pose_txt := String(_current_pose())
	if _using_monster():
		pose_txt = "怪物:%s" % pose_txt
	elif _current_pose() != _anim_name():
		pose_txt = "%s (%s)" % [_current_pose(), _anim_name()]

	return [
		{"label": "调参目标 (%d/%d)" % [fx_index + 1, FxTuner.CATALOG.size()], "val": item.name},
		{"label": "动作 / 怪物预设", "val": pose_txt},
		{"label": "原版 PixelFX 效果", "val": px_label},
		{"label": "PixelFX 原版色盘", "val": pal_name},
		{"label": "子样式 / 变体", "val": vars[var_idx] if not vars.is_empty() else "默认"},
		{"label": metric_label, "val": metric_val},
		{"label": "锚点 X (左右)", "val": "%.0f px" % off.x},
		{"label": "锚点 Y (上下)", "val": "%.0f px" % off.y},
		{"label": "整体缩放倍率", "val": "%.2fx" % float(cfg.get("scale", 1.0))},
		{"label": "旋转角度", "val": "%.0f°" % float(cfg.get("rot_deg", 0.0))},
		{"label": "特效播放速度", "val": "%.2fx" % float(cfg.get("speed", 1.0))},
		{"label": "起始时间跳过", "val": st_text},
		{"label": "透明度 (Alpha)", "val": "%.0f%%" % (float(cfg.get("alpha", 1.0)) * 100.0)},
		{"label": "触发帧数", "val": "第 %d / %d 帧" % [clampi(int(cfg.get("trigger_frame", 0)), 0, _frame_count() - 1), _frame_count() - 1]},
		{"label": "动作播放倍速", "val": "%.2fx" % anim_speed},
	]

func _cycle_px_effect(dir: int, jump_category: bool) -> void:
	var cur := String(cfg.get("px_id", ""))
	if _px_pool.is_empty():
		return
	var idx := -1 if cur.is_empty() else _px_pool.find(cur)
	if jump_category and idx >= 0:
		var cur_cat := cur.get_slice("/", 0)
		var n := _px_pool.size()
		for step in range(1, n + 1):
			var candidate_idx := posmod(idx + dir * step, n)
			if _px_pool[candidate_idx].get_slice("/", 0) != cur_cat:
				cfg["px_id"] = _px_pool[candidate_idx]
				return
		return
	var total := _px_pool.size() + 1
	var slot := posmod((0 if idx < 0 else idx + 1) + dir, total)
	cfg["px_id"] = "" if slot == 0 else _px_pool[slot - 1]

func _adjust_row(row: int, dir: int, step_mul := 1.0) -> void:
	var item := _entry()
	var vars: Array = item.variants
	var off: Vector2 = cfg.get("offset", Vector2.ZERO)
	match row:
		0:
			_load_fx(fx_index + dir)
			return
		1:
			var p_idx := FxTuner.POSE_LIST.find(_current_pose())
			p_idx = posmod((0 if p_idx < 0 else p_idx) + dir, FxTuner.POSE_LIST.size())
			cfg["pose"] = FxTuner.POSE_LIST[p_idx]
			_sync_pose_defaults_if_slash()
			_reset_playback(true)
			return
		2:
			_cycle_px_effect(dir, step_mul > 1.5)
		3:
			var cur_pal := String(cfg.get("px_palette", ""))
			var p_idx := 0
			for i in PxHelper.PALETTE_PRESETS.size():
				if PxHelper.PALETTE_PRESETS[i].id == cur_pal:
					p_idx = i
					break
			p_idx = posmod(p_idx + dir, PxHelper.PALETTE_PRESETS.size())
			cfg["px_palette"] = String(PxHelper.PALETTE_PRESETS[p_idx].id)
		4:
			if not vars.is_empty():
				cfg["variant"] = posmod(int(cfg.get("variant", 0)) + dir, vars.size())
		5:
			if _current_fx_id() == &"slash_fx":
				reach_val = clampf(reach_val + float(dir) * 5.0 * step_mul, 60.0, 380.0)
			else:
				cfg["light"] = snappedf(clampf(float(cfg.get("light", 1.0)) + float(dir) * 0.2 * step_mul, 0.0, 3.0), 0.1)
		6:
			off.x = clampf(off.x + float(dir) * 2.0 * step_mul, -260.0, 340.0)
			cfg["offset"] = off
		7:
			off.y = clampf(off.y + float(dir) * 2.0 * step_mul, -320.0, 120.0)
			cfg["offset"] = off
		8:
			cfg["scale"] = snappedf(clampf(float(cfg.get("scale", 1.0)) + float(dir) * 0.05 * step_mul, 0.25, 3.00), 0.05)
		9:
			cfg["rot_deg"] = clampf(float(cfg.get("rot_deg", 0.0)) + float(dir) * 5.0 * step_mul, -180.0, 180.0)
		10:
			cfg["speed"] = snappedf(clampf(float(cfg.get("speed", 1.0)) + float(dir) * 0.10 * step_mul, 0.20, 3.00), 0.05)
		11:
			var st := float(cfg.get("start_time", -1.0))
			if st < 0.0:
				st = 0.0 if dir > 0 else -1.0
			else:
				st = snappedf(st + float(dir) * 0.03 * step_mul, 0.01)
				if st < 0.0:
					st = -1.0
			cfg["start_time"] = clampf(st, -1.0, 1.2)
		12:
			cfg["alpha"] = snappedf(clampf(float(cfg.get("alpha", 1.0)) + float(dir) * 0.05 * step_mul, 0.10, 1.00), 0.05)
		13:
			cfg["trigger_frame"] = clampi(int(cfg.get("trigger_frame", 0)) + dir, 0, _frame_count() - 1)
		14:
			anim_speed = snappedf(clampf(anim_speed + float(dir) * 0.10, 0.15, 1.50), 0.05)
	_spawn_preview_fx()
	queue_redraw()

func apply_current_override() -> void:
	var fx_id := _current_fx_id()
	var save_cfg := cfg.duplicate(true)
	save_cfg["drift"] = drift_val
	save_cfg["reach"] = reach_val
	save_cfg["life"] = life_val
	PxFxHelper.prepare_override(save_cfg)
	if fx_id == &"slash_fx":
		var pose := _current_pose()
		Journey.clear_fx_override(&"slash_fx")
		Journey.debug_slash_overrides[pose] = {
			"offset": save_cfg.get("offset", Vector2(64.0, -52.0)),
			"drift": drift_val,
			"reach": reach_val,
			"style": int(save_cfg.get("variant", 0)),
			"scale": float(save_cfg.get("scale", 1.0)),
			"rot_deg": float(save_cfg.get("rot_deg", 0.0)),
			"life": life_val / maxf(float(save_cfg.get("speed", 1.0)), 0.2),
			"alpha": float(save_cfg.get("alpha", 1.0)),
			"tint": save_cfg.get("tint", Color.WHITE),
			"tint_mix": float(save_cfg.get("tint_mix", 0.0)),
			"trigger_frame": int(save_cfg.get("trigger_frame", 2)),
			"px_id": String(save_cfg.get("px_id", "")),
			"px_palette": String(save_cfg.get("px_palette", "")),
			"start_time": float(save_cfg.get("start_time", -1.0)),
			"light": float(save_cfg.get("light", 1.0)),
		}
	else:
		Journey.set_fx_override(fx_id, save_cfg)
	_show_toast("已应用「%s」原版 PixelFX 配置到实战！" % _entry().name)

func _copy_snippet() -> void:
	var off: Vector2 = cfg.get("offset", Vector2.ZERO)
	var txt := '"%s": {"pose": "%s", "px_id": "%s", "px_palette": "%s", "offset": Vector2(%.1f, %.1f), "scale": %.2f, "rot_deg": %.1f, "speed": %.2f, "start_time": %.2f, "light": %.2f, "alpha": %.2f, "variant": %d, "trigger_frame": %d}' % [
		_current_fx_id(), _current_pose(), String(cfg.get("px_id", "")), String(cfg.get("px_palette", "")),
		off.x, off.y,
		float(cfg.get("scale", 1.0)), float(cfg.get("rot_deg", 0.0)),
		float(cfg.get("speed", 1.0)), float(cfg.get("start_time", -1.0)),
		float(cfg.get("light", 1.0)), float(cfg.get("alpha", 1.0)),
		int(cfg.get("variant", 0)), int(cfg.get("trigger_frame", 0)),
	]
	DisplayServer.clipboard_set(txt)
	print("[FX_DEBUG_EXPORT] " + txt)
	_show_toast("已复制「%s」PixelFX 参数配置到剪贴板" % _entry().name)

func _reset_current_fx() -> void:
	var fx_id := _current_fx_id()
	Journey.clear_fx_override(fx_id)
	if fx_id == &"slash_fx":
		Journey.debug_slash_overrides.erase(_current_pose())
	_load_fx(fx_index)
	_show_toast("已恢复「%s」默认参数" % _entry().name)

func _reset_all_fx() -> void:
	Journey.clear_all_fx_overrides()
	_load_fx(fx_index)
	_show_toast("已清空全部 %d 项特效自定义覆写" % FxTuner.CATALOG.size())

func _show_toast(msg: String) -> void:
	_toast = msg
	_toast_left = 2.6
	queue_redraw()

func _input(event: InputEvent) -> void:
	if Journey.changing:
		return
	if event is InputEventMouseMotion:
		var pos: Vector2 = (make_input_local(event) as InputEventMouseMotion).position
		if _dragging_anchor:
			_set_anchor_from_stage(pos)
			return
		_update_hover(pos)
		return
	if event is InputEventMouseButton:
		var mb := make_input_local(event) as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if not mb.pressed:
			if _dragging_anchor:
				_dragging_anchor = false
				_spawn_preview_fx()
			return
		var pos := mb.position
		get_viewport().set_input_as_handled()
		_handle_click(pos)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var step_mul := 5.0 if event.shift_pressed else 1.0
		if event.is_action_pressed("ui_cancel"):
			Journey.go(Journey.LOGIN)
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
			_selected_row = posmod(_selected_row - 1, _rows_data().size())
			queue_redraw()
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
			_selected_row = posmod(_selected_row + 1, _rows_data().size())
			queue_redraw()
		elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
			_adjust_row(_selected_row, -1, step_mul)
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
			_adjust_row(_selected_row, 1, step_mul)
		elif event.keycode == KEY_SPACE:
			playing = not playing
			queue_redraw()
		elif event.keycode == KEY_R:
			playing = true
			_reset_playback(true)
			_spawn_preview_fx()

func _set_anchor_from_stage(pos: Vector2) -> void:
	var rel := (pos - PREVIEW_ORIGIN) / maxf(view_scale, 0.1)
	var off := Vector2(clampf(roundf(rel.x * float(facing)), -260.0, 340.0), clampf(roundf(rel.y), -320.0, 120.0))
	cfg["offset"] = off
	_spawn_preview_fx()
	queue_redraw()

func _handle_click(pos: Vector2) -> void:
	for b: Dictionary in _bottom_buttons():
		if (b.rect as Rect2).has_point(pos):
			match String(b.id):
				"apply": apply_current_override()
				"copy": _copy_snippet()
				"reset": _reset_current_fx()
				"reset_all": _reset_all_fx()
				"back": Journey.go(Journey.LOGIN)
			return
	for b: Dictionary in _stage_buttons():
		if (b.rect as Rect2).has_point(pos):
			match String(b.id):
				"step_prev":
					playing = false
					_cur_frame = posmod(_cur_frame - 1, _frame_count())
					_apply_actor_frame()
					_spawn_preview_fx()
				"play_pause":
					playing = not playing
				"step_next":
					playing = false
					_cur_frame = (_cur_frame + 1) % _frame_count()
					_apply_actor_frame()
					_spawn_preview_fx()
				"toggle_loop":
					looping = not looping
				"facing_btn":
					facing = -facing
					_apply_actor_frame()
					_spawn_preview_fx()
				"zoom_btn":
					view_scale = 0.65 if is_equal_approx(view_scale, 1.0) else 1.0
				"replay_fx":
					playing = true
					_reset_playback(true)
					_spawn_preview_fx()
			queue_redraw()
			return
	var count := _frame_count()
	var strip_rect := Rect2(22.0, 398.0, 468.0, 28.0)
	if strip_rect.has_point(pos):
		playing = false
		var f := clampi(int(floor((pos.x - strip_rect.position.x) / strip_rect.size.x * float(count))), 0, count - 1)
		_cur_frame = f
		_apply_actor_frame()
		_spawn_preview_fx()
		queue_redraw()
		return
	if Rect2(STAGE_RECT.position, Vector2(STAGE_RECT.size.x, 340.0)).has_point(pos):
		_dragging_anchor = true
		_set_anchor_from_stage(pos)
		return
	var shift_mul := 5.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	for r in _rows_data().size():
		if _row_minus_rect(r).has_point(pos):
			_selected_row = r
			_adjust_row(r, -1, shift_mul)
			return
		if _row_plus_rect(r).has_point(pos):
			_selected_row = r
			_adjust_row(r, 1, shift_mul)
			return
		var row_band := Rect2(PANEL_RECT.position.x + 10.0, ROW_Y0 + float(r) * ROW_H, PANEL_RECT.size.x - 20.0, ROW_H - 2.0)
		if row_band.has_point(pos):
			_selected_row = r
			queue_redraw()
			return

func _update_hover(pos: Vector2) -> void:
	var nxt := ""
	for b: Dictionary in _bottom_buttons() + _stage_buttons():
		if (b.rect as Rect2).has_point(pos):
			nxt = String(b.id)
			break
	if nxt.is_empty():
		for r in _rows_data().size():
			if _row_minus_rect(r).has_point(pos): nxt = "m%d" % r; break
			if _row_plus_rect(r).has_point(pos): nxt = "p%d" % r; break
	if nxt != _hover_id:
		_hover_id = nxt
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color("#0d121a"))
	draw_string(FONT, Vector2(18, 30), "调试工坊 · 原版 PixelFX 全参工坊 (244库)", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, LIGHT)
	draw_string(FONT, Vector2(0, 29), "拖拽准星调锚点 · ←→ 选特效/调参数 (Shift+←→ 按类别跨步) · 应用即进实战", HORIZONTAL_ALIGNMENT_RIGHT, 944.0, 12, MUTED)

	draw_style_box(WINDOW, STAGE_RECT)
	draw_rect(Rect2(STAGE_RECT.position + Vector2(6, 6), Vector2(STAGE_RECT.size.x - 12, 332.0)), Color("#151c28"))
	for gx in range(34, 480, 40):
		draw_line(Vector2(gx, 60), Vector2(gx, 386), Color("#ffffff0f"), 1.0)
	for gy in range(84, 386, 40):
		draw_line(Vector2(22, gy), Vector2(490, gy), Color("#ffffff0f"), 1.0)
	draw_line(Vector2(24, PREVIEW_ORIGIN.y), Vector2(488, PREVIEW_ORIGIN.y), Color(GOLD, 0.38), 1.5)
	draw_line(Vector2(PREVIEW_ORIGIN.x, 76), Vector2(PREVIEW_ORIGIN.x, 382), Color(GOLD, 0.28), 1.0)
	draw_circle(PREVIEW_ORIGIN, 4.0, GOLD)

	var off: Vector2 = cfg.get("offset", Vector2.ZERO)
	var anchor_screen := PREVIEW_ORIGIN + Vector2(off.x * float(facing), off.y) * view_scale
	draw_line(anchor_screen - Vector2(10, 0), anchor_screen + Vector2(10, 0), CYAN, 1.8)
	draw_line(anchor_screen - Vector2(0, 10), anchor_screen + Vector2(0, 10), CYAN, 1.8)
	draw_arc(anchor_screen, 6.0, 0.0, TAU, 16, CYAN, 1.4, true)
	var active_mark := " · [已覆写]" if (Journey.debug_fx_overrides.has(_current_fx_id()) or (_current_fx_id() == &"slash_fx" and Journey.debug_slash_overrides.has(_current_pose()))) else ""
	draw_string(FONT, Vector2(24, 78), "%s%s   帧 %d/%d   锚点(%.0f, %.0f)" % [_entry().name, active_mark, _cur_frame, _frame_count() - 1, off.x, off.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CYAN)

	var count := _frame_count()
	var strip := Rect2(22.0, 398.0, 468.0, 28.0)
	var cell_w := strip.size.x / float(count)
	var trig := clampi(int(cfg.get("trigger_frame", 0)), 0, count - 1)
	for f in count:
		var cr := Rect2(strip.position.x + float(f) * cell_w + 1.0, strip.position.y, cell_w - 2.0, strip.size.y)
		var is_cur := f == _cur_frame
		var is_trig := f == trig
		draw_rect(cr, Color("#3a4b66") if is_cur else Color("#1c2432"))
		if is_trig:
			draw_rect(cr, CRIMSON, false, 2.0)
		elif is_cur:
			draw_rect(cr, GOLD, false, 1.5)
		if count <= 18 or is_cur or is_trig or f % 3 == 0:
			draw_string(FONT, cr.position + Vector2(0, 19), "%d" % f, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 11, LIGHT if is_cur else MUTED)

	for b: Dictionary in _stage_buttons():
		_draw_chip(b.rect, String(b.label), _hover_id == String(b.id), GREEN if (String(b.id) == "toggle_loop" and looping) else LIGHT)

	draw_style_box(WINDOW, PANEL_RECT)
	var rows := _rows_data()
	for r in rows.size():
		var ry := ROW_Y0 + float(r) * ROW_H
		var active := r == _selected_row
		if active:
			draw_style_box(RAIL, Rect2(PANEL_RECT.position.x + 10.0, ry, PANEL_RECT.size.x - 20.0, ROW_H - 2.0))
		draw_string(FONT, Vector2(PANEL_RECT.position.x + 20.0, ry + 17.5), rows[r].label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, LIGHT if active else MUTED)
		_draw_chip(_row_minus_rect(r), "<", _hover_id == "m%d" % r)
		draw_string(FONT, Vector2(CTRL_M_X + BTN_W + 4.0, ry + 17.5), String(rows[r].val), HORIZONTAL_ALIGNMENT_CENTER, CTRL_P_X - CTRL_M_X - BTN_W - 8.0, 11, GOLD)
		_draw_chip(_row_plus_rect(r), ">", _hover_id == "p%d" % r)

	for b: Dictionary in _bottom_buttons():
		var hot: bool = _hover_id == String(b.id)
		draw_texture_rect(BTN_HOT if (hot or bool(b.primary)) else BTN_NORMAL, b.rect, false)
		draw_string(FONT, (b.rect as Rect2).position + Vector2(0, 26), String(b.label), HORIZONTAL_ALIGNMENT_CENTER, (b.rect as Rect2).size.x, 14, LIGHT if hot else GOLD)

	if _toast_left > 0.0:
		var tw := Rect2(200.0, 10.0, 560.0, 32.0)
		draw_rect(tw, Color("#17271ee6"))
		draw_rect(tw, GREEN, false, 1.5)
		draw_string(FONT, tw.position + Vector2(0, 22), _toast, HORIZONTAL_ALIGNMENT_CENTER, tw.size.x, 14, GREEN)

func _draw_chip(rect: Rect2, label: String, hot: bool, ink: Color = LIGHT) -> void:
	draw_rect(rect, Color("#3a2a24" if hot else "#1c2330"))
	draw_rect(rect, GOLD if hot else Color("#5e6b7c"), false, 1.4)
	draw_string(FONT, rect.position + Vector2(0, rect.size.y * 0.68), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, LIGHT if hot else ink)
