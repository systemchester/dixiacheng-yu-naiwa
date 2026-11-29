extends SceneTree

# 银光落刃前冲自测：向前移动一个奶蛙宽度（121px），空中逐步推进、落地恰好走满。
# 覆盖：常量值、朝向正负、空中中途位置、落地位移、recovery 阶段不再移动。

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("[SILADV] PASS ", message)
	else:
		failures += 1
		print("[SILADV] FAIL ", message)

func _frames(n: int) -> void:
	for i in range(n): await physics_frame

func _finish() -> void:
	print("[SILADV] TOTAL checks=%d pass=%d fail=%d" % [checks, checks - failures, failures])
	quit(1 if failures > 0 else 0)

func _run() -> void:
	await process_frame
	change_scene_to_file("res://arena/main.tscn")
	await scene_changed
	await _frames(2)
	var p = current_scene.get_node("Actors/Player")
	if p == null:
		_expect(false, "练习场玩家存在")
		_finish()
		return
	_expect(true, "练习场玩家存在")

	_expect(is_equal_approx(p.SILVER_ADVANCE, 121.0), "前冲距离常量 = 一个奶蛙宽度 121px")

	# --- 朝右前冲 ---
	p.facing = 1
	p.elevation = 80.0
	p.lift_speed = -50.0
	p.pending = &""
	p._start(&"idle")
	await _frames(2)
	var x0: float = p.global_position.x
	p.elevation = 80.0
	p.lift_speed = -50.0
	p._start(&"silver_fall")
	await _frames(3)  # 立刻开始下落（2026-11-24 去掉前摇），3 帧时 elevation≈60、推进约 1/4 身位
	var mid: float = p.global_position.x
	_expect(mid > x0 + 3.0 and mid < x0 + 118.0, "朝右：空中逐步推进 (x0=%.1f mid=%.1f)" % [x0, mid])
	var guard := 0
	while p.elevation > 0.0 and guard < 200:
		await physics_frame
		guard += 1
	await _frames(1)
	var landed: float = p.global_position.x
	_expect(absf(landed - (x0 + 121.0)) <= 2.0, "朝右：落地恰好前冲 121px (实际 %.1f)" % [landed - x0])

	# 落地硬直期间不应继续移动
	await _frames(6)
	_expect(absf(p.global_position.x - landed) <= 1.0, "落地硬直期间位置不再变化")

	# --- 朝左前冲 ---
	p.facing = -1
	p.elevation = 80.0
	p.lift_speed = -50.0
	p.pending = &""
	p._start(&"idle")
	await _frames(2)
	var x1: float = p.global_position.x
	p.elevation = 80.0
	p.lift_speed = -50.0
	p._start(&"silver_fall")
	guard = 0
	while p.elevation > 0.0 and guard < 200:
		await physics_frame
		guard += 1
	await _frames(1)
	_expect(absf(p.global_position.x - (x1 - 121.0)) <= 2.0, "朝左：落地恰好后退 121px (实际 %.1f)" % [x1 - p.global_position.x])

	# --- 动画仍为 F104 / 落地 F69（回归上一需求）---
	p.facing = 1
	p.elevation = 80.0
	p.lift_speed = -50.0
	p._start(&"idle")
	await _frames(2)
	p.elevation = 80.0
	p.lift_speed = -50.0
	p._start(&"silver_fall")
	await _frames(2)
	_expect(p.sprite.animation == &"air_cut" and p.sprite.frame == 2, "空中仍定格 F104")
	guard = 0
	while p.elevation > 0.0 and guard < 200:
		await physics_frame
		guard += 1
	_expect(p.sprite.animation == &"slam", "落地切回 slam 末帧")

	# --- 落地椭圆冲击波特效（blast-back 5 帧序列，文件名序 0→4，key_black 反向叠）---
	var tex: Texture2D = load("res://art/fx_silver_wave_seq.png")
	_expect(tex != null and tex.get_size() == Vector2(1015, 65), "冲击波图集 5 帧横排 1015x65")
	var frames: SpriteFrames = load("res://art/fx_silver_wave_frames.tres")
	_expect(frames != null and frames.get_frame_count(&"blast") == 5, "blast 动画 5 帧")
	_expect(frames != null and not frames.get_animation_loop(&"blast"), "blast 非循环")
	_expect(frames != null and is_equal_approx(frames.get_animation_speed(&"blast"), 10.0), "blast 10fps 原速")
	await _frames(1)
	var wave: Node = null
	for child in p.get_tree().current_scene.get_children():
		if child is SilverWaveFx: wave = child
	_expect(wave != null, "落地后场景中出现椭圆冲击波特效")
	if wave != null:
		_expect(wave.z_index == 30, "冲击波 z_index=30 高于角色与常规特效")
		_expect(wave.material is ShaderMaterial and wave.material.shader == preload("res://effects/pixel_sequence.gdshader"),
			"key_black 反解后 Normal 直通（无需混合材质）")
		_expect(wave.global_position.distance_to(Vector2(p.global_position.x, wave.global_position.y)) < 40.0,
			"冲击波中心在落点 (wave=%s player_x=%.1f)" % [wave.global_position, p.global_position.x])
		var wave_x: float = wave.global_position.x
		await _frames(35)  # 5帧@10fps=0.5s 播完自毁，0.58s 后应消失
		var still_alive := false
		for child in p.get_tree().current_scene.get_children():
			if child is SilverWaveFx and is_instance_valid(child) and child.global_position.x == wave_x: still_alive = true
		_expect(not still_alive, "序列播完后自毁")

	# --- 下落为线性加速运动 ---
	p.facing = 1
	p.pending = &""
	p._start(&"idle")
	await _frames(2)
	p.elevation = 80.0
	p._start(&"silver_fall")
	await _frames(2)  # 立刻下落：2 帧后仍在空中（elevation≈68），随后测帧位移递增
	var gaps: Array[float] = []
	for i in range(4):
		var e0: float = p.elevation
		await physics_frame
		gaps.append(e0 - p.elevation)
	_expect(gaps[3] > gaps[0] + 0.3, "下落逐帧加速（帧位移 %s 递增）" % [gaps])
	guard = 0
	while p.elevation > 0.0 and guard < 200:
		await physics_frame
		guard += 1
	_expect(p.elevation <= 0.0, "加速下落后正常落地")

	_finish()
