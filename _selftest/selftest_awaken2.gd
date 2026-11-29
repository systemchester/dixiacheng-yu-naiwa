extends Node2D

# 二次觉醒自测（2026-11-25 全阶段版）：8 键绑定 + awaken2 动作链路
# + 一二合并 allinone 24帧@30fps（尾 6 帧 alpha 1.0→0.7 渐降）
# + 三四五 stage345 52帧@30fps（普通混合 z14，从二阶段倒数第三帧帧21/0.7s 起播）。
# 隔离场景，实例化真实主场景注入按键，不参与游戏。

const KEY_8 := 56
const ALLINONE_FRAMES := 24
const STAGE345_FRAMES := 52
const ALLINONE_FPS := 30.0
const SPHERE_FORM_TIME := 12.0 / 30.0   # 特效帧12（实心金球成形）本体隐藏点
const ST345_START_TIME := 21.0 / 30.0   # 三四五起播=二阶段倒数第三帧（0.7s）
const TOTAL_TIME := 21.0 / 30.0 + 52.0 / 30.0  # 全程 ≈2.433s
const FADE_END_ALPHA := 0.7

var _main: Node = null
var _player = null
var _pass: int = 0
var _fail: int = 0

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = _main.get_node("Actors/Player")
	await _run()
	var tree := get_tree()
	_main.queue_free()
	tree.root.get_node("Music").stop()
	await tree.process_frame
	await tree.process_frame
	OS.delay_msec(300)
	await tree.process_frame
	tree.quit(0 if _fail == 0 else 1)

func _tap(code: int) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.pressed = true
	_player._unhandled_input(down)
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.pressed = false
	_player._unhandled_input(up)

func _wait_for(cond: Callable, frames: int = 300) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _idle() -> void:
	await _wait_for(func(): return _player.action == &"idle")

func _check(name: String, ok: bool) -> void:
	print("[AWAKEN2TEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _has_physical(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == code:
			return true
	return false

func _find_fx(player: Node, suffix: String) -> Node:
	for child in player.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with(suffix):
			return child
	return null

func _run() -> void:
	# 1. 键位：awaken2 绑 8(56)（InputMap + Keymap DNF_BINDINGS）
	_check("awaken2绑定8(56)", _has_physical("awaken2", KEY_8))
	_check("DNF_BINDINGS含awaken2", &"awaken2" in _player.get_node("/root/Keymap").DNF_BINDINGS)
	# 2. 机制：awaken2 在 SKILLS（霸体）+ CD 表有占位
	_check("awaken2在SKILLS(霸体)", &"awaken2" in _player.SKILLS)
	_check("awaken2有CD占位", _player.SKILL_COOLDOWNS.get(&"awaken2", 0.0) > 0.0)
	# 3. 素材：一二合并 allinone 24帧@30fps + 三四五 stage345 52帧@30fps
	var fx_frames: SpriteFrames = load("res://art/fx_riven_sphere_allinone_frames.tres")
	_check("allinone图集加载", fx_frames != null and fx_frames.has_animation(&"riven_sphere_allinone"))
	if fx_frames != null:
		_check("allinone 24帧", fx_frames.get_frame_count(&"riven_sphere_allinone") == ALLINONE_FRAMES)
		_check("allinone 30fps", is_equal_approx(fx_frames.get_animation_speed(&"riven_sphere_allinone"), ALLINONE_FPS))
		_check("allinone不循环", not fx_frames.get_animation_loop(&"riven_sphere_allinone"))
	var s345: SpriteFrames = load("res://art/fx_riven_stage345_frames.tres")
	_check("stage345图集加载", s345 != null and s345.has_animation(&"riven_stage345"))
	if s345 != null:
		_check("stage345 52帧(54格剔除末行2空帧)", s345.get_frame_count(&"riven_stage345") == STAGE345_FRAMES)
		_check("stage345 30fps(1.7333s)", is_equal_approx(s345.get_animation_speed(&"riven_stage345"), ALLINONE_FPS))
		_check("stage345不循环", not s345.get_animation_loop(&"riven_stage345"))
	_check("末尾光环素材加载", load("res://art/fx_riven_finale_halo.png") != null)
	# 4. 演出：按 8 → awaken2 动作 + 本体 frenzy + allinone 挂 Player
	await _idle()
	await get_tree().physics_frame
	var x0: float = _player.global_position.x  # 飞扑位移基准
	var f0: int = _player.facing
	var struck_max := [0]  # 数组包装（lambda 按值捕获局部标量，数组引用可写回）
	_main.get_node("Actors/Dummy").struck.connect(func(d: int): struck_max[0] = maxi(struck_max[0], d))
	_tap(KEY_8)
	var started: bool = await _wait_for(func(): return _player.action == &"awaken2")
	_check("按8进入awaken2", started)
	if started:
		_check("本体复用frenzy动画", _player.sprite.animation == &"frenzy")
		var voice_ok := false
		for child in _player.get_children():
			if child is AudioStreamPlayer2D and child.playing \
					and child.stream != null and String(child.stream.resource_path).ends_with("sfx_naiwa_daxiao.mp3"):
				voice_ok = true
				break
		_check("释放即播奶蛙音效", voice_ok)
		var fx: Node = _find_fx(_player, "riven_sphere_allinone_fx.gd")
		_check("RivenSphereAllInOneFx挂Player下", fx != null)
		if fx != null:
			_check("容器镜像跟随facing", fx.scale.x == float(_player.facing))
			# 5. 尾帧透明度渐降：帧18=1.0 → 帧23=0.7（直接驱动帧验证线性插值）
			if fx.get("_main") != null:
				var sprite: AnimatedSprite2D = fx.get("_main")
				_check("allinone 播放倍速为 0.7x", is_equal_approx(sprite.speed_scale, _player.AWAKEN2_SPEED))
				sprite.frame = 18
				fx._process(0.0)
				var a18: float = sprite.modulate.a
				sprite.frame = 23
				fx._process(0.0)
				var a23: float = sprite.modulate.a
				_check("帧18 alpha=1.0", is_equal_approx(a18, 1.0))
				_check("帧23 alpha=0.7", is_equal_approx(a23, FADE_END_ALPHA))
				_check("渐降单调递减", a23 < a18)
				sprite.frame = 0
				fx._process(0.0)
		# 6. 帧12（0.7x≈0.57s）金球成形：本体隐藏（影子保留）
		var hidden: bool = await _wait_for(func(): return _player._awaken2_body_hidden, 90)
		_check("金球成形后本体隐藏", hidden)
		if hidden:
			_check("Sprite已隐藏", not _player.sprite.visible)
		# 7. 帧21（0.7x≈1.0s，二阶段倒数第三帧）：stage345 起播，普通混合 z14 在 allinone z15 下方
		var s345_found: bool = await _wait_for(func(): return _find_fx(_player, "riven_stage345_fx.gd") != null, 120)
		var sfx: Node = _find_fx(_player, "riven_stage345_fx.gd") if s345_found else null
		_check("三四五特效按0.7x节奏起播", sfx != null)
		if sfx != null:
			var sprites: Array = []
			for node in sfx.get_children():
				if node is AnimatedSprite2D:
					sprites.append(node)
			_check("stage345一个AnimatedSprite2D", sprites.size() == 1)
			if sprites.size() == 1:
				_check("stage345 播放倍速为 0.7x", is_equal_approx(sprites[0].speed_scale, _player.AWAKEN2_SPEED))
				_check("stage345 z=14(allinone下方)", sprites[0].z_index == 14
						and String(sprites[0].sprite_frames.resource_path).ends_with("fx_riven_stage345_frames.tres"))
				_check("stage345容器2x镜像跟随facing", sfx.scale.x == float(_player.facing) * 2.0 and sfx.scale.y == 2.0)
				# 放大1倍后底部仍贴地：内容底边局部 +124×2=+248，容器 y=-248 → 底边落在地面(Player 原点=脚底)
				_check("stage345放大后底部仍贴地(y=-248)", is_equal_approx(sfx.position.y, -248.0))
			var allinone_still: Node = _find_fx(_player, "riven_sphere_allinone_fx.gd")
			_check("起播时allinone仍在(两段同屏)", allinone_still != null and not allinone_still.is_queued_for_deletion())
	# 8. 收尾：0.7x≈3.48s 回 idle，本体恢复、两段特效均自毁
	var back: bool = await _wait_for(func(): return _player.action == &"idle", 360)
	_check("播完回idle(0.7x≈3.48s)", back)
	if back:
		var clean := false
		for i in range(30):
			await get_tree().process_frame
			var allinone_left := _find_fx(_player, "riven_sphere_allinone_fx.gd") != null \
					and not _find_fx(_player, "riven_sphere_allinone_fx.gd").is_queued_for_deletion()
			var s345_left := _find_fx(_player, "riven_stage345_fx.gd") != null \
					and not _find_fx(_player, "riven_stage345_fx.gd").is_queued_for_deletion()
			if _player.sprite.visible and not allinone_left and not s345_left:
				clean = true
				break
		_check("本体恢复可见+两段特效自毁", clean)
		# 9. 龙卷飞扑位移：4阶段螺旋段前扑≈240px，奶蛙显形在位移后的位置
		var moved: float = (_player.global_position.x - x0) * float(f0)
		_check("龙卷飞扑位移≈240(ease-out收势)", moved > 100.0 and moved <= 245.0)
		# 10. 末尾全屏闪光：帧48 挂 scene，fx 内部时间轴(0.7x≈0.89s)后自毁
		var finale_now := _find_fx(get_tree().current_scene, "riven_finale_flash_fx.gd") != null
		_check("末尾闪光fx在收尾段挂scene", finale_now)
		if finale_now:
			var finale := _find_fx(get_tree().current_scene, "riven_finale_flash_fx.gd") as RivenFinaleFlashFx
			var expected: Vector2 = _player.global_position + Vector2(_player.facing * 2.0, -250.0)
			_check("末尾光环锁定星爆画面的亮心", finale._center.distance_to(expected) < 1.0)
			var camera := get_viewport().get_camera_2d()
			var zoom_before := camera.zoom
			camera.zoom = Vector2(1.23, 1.23)
			camera.force_update_scroll()
			finale._process(0.0)
			var projected := finale.get_canvas_transform() * finale._center
			_check("相机缩放后光环仍对齐世界爆心", finale._halo.position.distance_to(projected) < 1.0)
			camera.zoom = zoom_before
		var finale_gone: bool = await _wait_for(func(): return _find_fx(get_tree().current_scene, "riven_finale_flash_fx.gd") == null, 120)
		_check("末尾闪光fx播完自毁", finale_gone)
		# 11. 伤害段：末尾爆炸帧50 全屏一次平衡后高爆发大招伤害（dummy 无血量走 struck 信号，取峰值）
		var expect_awaken2_dmg: int = _player._damage(_player.AWAKEN2_HIT_DAMAGE, &"awaken2")
		_check("二觉基础伤害已平衡(%d)" % _player.AWAKEN2_HIT_DAMAGE, _player.AWAKEN2_HIT_DAMAGE == 210)
		_check("末尾爆炸全屏高爆发伤害到账", struck_max[0] >= expect_awaken2_dmg)
	# 9. CD：arena 无 dungeon_cooldowns，只验证动作结束状态干净
	_check("收尾状态干净", _player.pending == &"")
	print("[AWAKEN2TEST] TOTAL: PASS=%d FAIL=%d" % [_pass, _fail])
