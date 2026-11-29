extends Node2D

# 觉醒(awaken)自测：T 键绑定 + throw 按键下架 + 占位动画资源 + 两段式链路
# （挂刀动画→buff→再按T拔刀砸地→buff清除；超时自动拔刀）。
# 隔离场景，实例化真实主场景注入按键，不参与游戏。

const KEY_T := 84
const AWAKEN_FRAMES := 12
const AWAKEN_SLASH_FRAMES := 8   # F135x3+136~140
const AWAKEN_FPS := 18.0
const Combat = preload("res://actors/combat.gd")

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

func _wait_for(cond: Callable, frames: int = 240) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _idle() -> void:
	await _wait_for(func(): return _player.action == &"idle")

func _check(name: String, ok: bool) -> void:
	print("[AWAKENTEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _has_physical(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == code:
			return true
	return false

func _run() -> void:
	# 1. 键位映射：awaken 绑 T(84)；throw 按键已清
	_check("awaken绑定T(84)", _has_physical("awaken", KEY_T))
	_check("throw按键已清(84不在)", not _has_physical("throw", KEY_T))
	# 2. 动画资源：awaken 12 帧；awaken_slash 换本体真帧 8 帧、18fps、不循环、纹理非空
	var frames: SpriteFrames = _player.sprite.sprite_frames
	var frame_expect := {&"awaken": AWAKEN_FRAMES, &"awaken_slash": AWAKEN_SLASH_FRAMES}
	for anim in [&"awaken", &"awaken_slash"]:
		_check("%s动画存在" % anim, frames.has_animation(anim))
		if frames.has_animation(anim):
			var got: int = frames.get_frame_count(anim)
			print("[AWAKENTEST] %s实际帧数=%d" % [anim, got])
			_check("%s帧数=%d" % [anim, frame_expect[anim]], got == frame_expect[anim])
			_check("%s速度=18fps" % anim, is_equal_approx(frames.get_animation_speed(anim), AWAKEN_FPS))
			_check("%s不循环" % anim, not frames.get_animation_loop(anim))
			var all_tex := true
			for i in range(frames.get_frame_count(anim)):
				if frames.get_frame_texture(anim, i) == null:
					all_tex = false
			_check("%s每帧纹理非空" % anim, all_tex)
	# awaken_slash 前3帧同为 F135（region 相同）
	if frames.has_animation(&"awaken_slash"):
		var r0: Rect2 = (frames.get_frame_texture(&"awaken_slash", 0) as AtlasTexture).region
		var same := true
		for i in range(1, 3):
			if (frames.get_frame_texture(&"awaken_slash", i) as AtlasTexture).region != r0:
				same = false
		_check("awaken_slash前3帧=F135(region一致)", same)
	# 3. 霸体：awaken 在 SKILLS、awaken_slash 走特判
	_check("awaken在SKILLS(霸体)", &"awaken" in _player.SKILLS)
	_player.action = &"awaken_slash"
	_check("awaken_slash动作期霸体", _player._has_armor())
	_player.action = &"idle"
	# 4. 第一段：按 T → 挂刀动画 → 播完进 buff + 背后生成觉醒刀
	await _idle()
	_tap(KEY_T)
	_check("按T触发挂刀(awaken)", await _wait_for(func(): return _player.action == &"awaken"))
	_check("挂刀播完进buff", await _wait_for(func(): return _player.awaken_ready_left > 0.0))
	await get_tree().physics_frame
	_check("挂刀后刀节点生成", _player._awaken_blade != null)
	if _player._awaken_blade != null:
		_check("刀本体纹理非空", _player._awaken_blade._blade.texture != null)
		_check("闪光帧数=5", _player._awaken_blade._flash.sprite_frames.get_frame_count(&"default") == 5)
		_check("刀画在角色身后(show_behind_parent)", _player._awaken_blade.show_behind_parent and _player._awaken_blade._blade.z_index == 0)
		_check("刀在角色背后(x*..镜像)", (_player.facing > 0 and _player._awaken_blade.position.x < 0.0) or (_player.facing < 0 and _player._awaken_blade.position.x > 0.0))
	# 5. 第二段：buff 中再按 T → 拔刀砸地 → buff 清除 + 刀离场 → 回 idle
	await _idle()
	_tap(KEY_T)
	_check("buff中按T触发拔刀(awaken_slash)", await _wait_for(func(): return _player.action == &"awaken_slash"))
	# F140 保持：本体 8 帧播完(0.444s≈27物理帧@60Hz)后仍保持动作至 slash 特效播完(0.5s≈30帧)
	var held := 0
	var drawn_frames := 0
	var drawn_once := true
	while _player.action == &"awaken_slash" and held < 120:
		if _player.sprite.frame in [3, 4, 5, 6]:
			drawn_frames += 1
			drawn_once = drawn_once and is_instance_valid(_player._awaken_blade) and not _player._awaken_blade.visible
		held += 1
		await get_tree().physics_frame
	_check("F136起刀已上手，背后悬刀收起", drawn_frames > 0 and drawn_once)
	_check("F140保持至特效播完(>=30物理帧)", held >= 30)
	_check("砸地后buff清除+刀离场", await _wait_for(func(): return _player.awaken_ready_left == 0.0 and _player.awaken_tick_left == 0 and _player._awaken_blade == null))
	await _idle()
	# 6. 超时自动拔刀：直接把 buff 剩余压到 0.05s → 自动进 awaken_slash
	_tap(KEY_T)
	await _wait_for(func(): return _player.awaken_ready_left > 0.0)
	_player.awaken_ready_left = 0.05
	_check("超时自动拔刀", await _wait_for(func(): return _player.action == &"awaken_slash", 120))
	_check("超时拔刀后刀离场", await _wait_for(func(): return _player._awaken_blade == null))
	await _idle()
	# 7. 敌人标记特效：资源 + apply 刷新 + combat 集成 + 超时销毁
	var mark_frames: SpriteFrames = load("res://art/fx_awaken_mark_frames.tres")
	_check("标记资源4帧", mark_frames.get_frame_count(&"default") == 4)
	_check("标记循环播放", mark_frames.get_animation_loop(&"default"))
	var dummy: Node2D = null
	for t in get_tree().get_nodes_in_group("fighter_targets"):
		if t != _player and t is Node2D:
			dummy = t
			break
	_check("场景存在受击目标", dummy != null)
	if dummy != null:
		AwakenMarkFx.apply(dummy)
		var fx: AwakenMarkFx = _find_mark(dummy)
		_check("apply后敌人获得标记", fx != null)
		if fx != null:
			_check("标记初始剩余15s", is_equal_approx(fx._left, AwakenMarkFx.MAX_HOLD))
			fx._left = 3.0
			AwakenMarkFx.apply(dummy)
			_check("重复apply刷新计时", is_equal_approx(_find_mark(dummy)._left, AwakenMarkFx.MAX_HOLD))
		Combat.strike(get_tree(), dummy.global_position + Vector2(10.0, 0.0), 1, 40.0, 0.0, 1, 0.0, true)
		_check("strike(mark_fx=true)命中叠标记", _find_mark(dummy) != null)
		for c in dummy.get_children():
			if c is AwakenMarkFx:
				c.queue_free()
		await get_tree().process_frame
		Combat.strike(get_tree(), dummy.global_position + Vector2(10.0, 0.0), 1, 40.0, 0.0, 1, 0.0, false)
		_check("strike不带mark不叠标记", _find_mark(dummy) == null)
	# 8. 拔刀段复合特效资源：change n/d 各 3 帧、slash n 3 帧 d 4 帧，均 18fps 不循环
	var expect_fx := {
		"res://art/fx_awaken_change_n_frames.tres": 3,
		"res://art/fx_awaken_change_d_frames.tres": 3,
		"res://art/fx_awaken_slash_n_frames.tres": 3,
		"res://art/fx_awaken_slash_d_frames.tres": 4,
	}
	for path in expect_fx:
		var sfr: SpriteFrames = load(path)
		_check("%s帧数=%d" % [path.get_file(), expect_fx[path]], sfr.get_frame_count(&"default") == expect_fx[path])
		_check("%s不循环18fps" % path.get_file(), not sfr.get_animation_loop(&"default") and is_equal_approx(sfr.get_animation_speed(&"default"), 18.0))
	# spawn 行为：两层 AnimatedSprite2D 直接挂 sprite 下（d 下 n 上），播完自毁。
	# AwakenSlashFx 是纯 static 命名空间类（无实例节点），用新增子节点 diff 断言。
	var _snap_sprites := func() -> Array:
		var arr: Array = []
		for c in _player.sprite.get_children():
			if c is AnimatedSprite2D:
				arr.append(c)
		return arr
	var before: Array = _snap_sprites.call()
	AwakenSlashFx.spawn_change(_player.sprite, 1)
	var new_nodes: Array = []
	for c in _player.sprite.get_children():
		if c is AnimatedSprite2D and not before.has(c):
			new_nodes.append(c)
	_check("spawn_change生成两层", new_nodes.size() == 2)
	if new_nodes.size() >= 2:
		var z0: int = (new_nodes[-2] as AnimatedSprite2D).z_index
		var z1: int = (new_nodes[-1] as AnimatedSprite2D).z_index
		_check("蓄力段d层在下n层在上", z0 == AwakenSlashFx.Z_DARK and z1 == AwakenSlashFx.Z_NORMAL)
	var pending: Array = new_nodes.duplicate()
	var all_gone := func() -> bool:
		for n in pending:
			if is_instance_valid(n):
				return false
		return true
	_check("蓄力段播完自毁", await _wait_for(all_gone, 60))
	AwakenSlashFx.spawn_slash(_player.sprite, -1)
	var new_nodes2: Array = []
	for c in _player.sprite.get_children():
		if c is AnimatedSprite2D and not before.has(c):
			new_nodes2.append(c)
	_check("spawn_slash生成两层", new_nodes2.size() == 2)
	if new_nodes2.size() >= 2:
		var d0: AnimatedSprite2D = new_nodes2[-2] as AnimatedSprite2D
		var n0: AnimatedSprite2D = new_nodes2[-1] as AnimatedSprite2D
		_check("劈砍段d4帧n3帧", d0.sprite_frames.get_frame_count(&"default") == 4 and n0.sprite_frames.get_frame_count(&"default") == 3)
		_check("劈砍段朝左镜像", d0.flip_h and n0.flip_h)
	var pending2: Array = new_nodes2.duplicate()
	var all_gone2 := func() -> bool:
		for n in pending2:
			if is_instance_valid(n):
				return false
		return true
	_check("劈砍段播完自毁", await _wait_for(all_gone2, 60))
	# 9. player.gd 命中调用点传参：awaken_ready_left 判定 ≥5 处（普攻/崩山/岩浆/暴走环/怒气tick）
	var src := FileAccess.get_file_as_string("res://actors/player.gd")
	_check("player.gd命中点传buff判定(>=5处)", src.count("awaken_ready_left > 0.0") >= 5)
	# 10. 熔岩冲天迸发段：13 组图集资源齐全 + spawn 链路（基底定格/爆闪淡出/火柱底锚）
	var lava_expect := {
		"res://art/fx_awaken_lava_base_n_frames.tres": 5,
		"res://art/fx_awaken_lava_base_d_frames.tres": 12,
		"res://art/fx_awaken_lava_rocks_frames.tres": 8,
		"res://art/fx_awaken_impact_frames.tres": 4,
		"res://art/fx_awaken_pillar_d_frames.tres": 3,
		"res://art/fx_awaken_pillar_n_frames.tres": 4,
		"res://art/fx_awaken_burst_frames.tres": 1,
		"res://art/fx_awaken_lightpillar_frames.tres": 1,
		"res://art/fx_awaken_fire_frames.tres": 1,
		"res://art/fx_awaken_smoke_frames.tres": 1,
	}
	for path in lava_expect:
		var sfr2: SpriteFrames = load(path)
		_check("lava %s帧数=%d" % [path.get_file(), lava_expect[path]], sfr2 != null and sfr2.get_frame_count(&"default") == lava_expect[path])
	# 飞天石头：6 种三层合成（r0~r5 各 1 帧单帧动画）；旧 rock_n/rock_d/chips 已下线
	var fly_frames: SpriteFrames = load("res://art/fx_awaken_flyrock_frames.tres")
	var fly_ok: bool = fly_frames != null
	if fly_ok:
		for i in range(6):
			if not fly_frames.has_animation(StringName("r%d" % i)) or fly_frames.get_frame_count(StringName("r%d" % i)) != 1:
				fly_ok = false
	_check("飞天石头资源6种各1帧(r0~r5)", fly_ok)
	_check("旧rock/chips图集已下线", not FileAccess.file_exists("res://art/fx_awaken_rock_n_frames.tres") \
		and not FileAccess.file_exists("res://art/fx_awaken_rock_d_frames.tres") \
		and not FileAccess.file_exists("res://art/fx_awaken_chips_frames.tres"))
	# 检查熔岩时序和未加成的基础伤害。
	_check("冲天伤害间隔(0.2)", is_equal_approx(_player.AWAKEN_TICK_GAP, 0.2))
	_check("首段延迟=顶破剩余(5/18)", is_equal_approx(_player.AWAKEN_TICK_DELAY, 5.0 / 18.0))
	_check("砸地基础伤害=32", _player.AWAKEN_SLASH_DAMAGE == 32)
	_check("熔岩基础伤害=6", _player.AWAKEN_TICK_DAMAGE == 6)
	_check("多段16段(0.2s×16=3.2s火光窗)", _player.AWAKEN_TICKS == 16)
	_check("火柱与伤害同频(每段一根)", _player.AWAKEN_PILLAR_EVERY == 1)
	_check("整体右移一个身位(x=198)", is_equal_approx(AwakenLavaFx.BASE_OFFSET.x, 198.0))
	_check("基底在角色层下(z<0)", AwakenLavaFx.Z_BASE_D < 0 and AwakenLavaFx.Z_BASE_N < 0)
	_check("火光在角色层上(z>0)", AwakenLavaFx.Z_PILLAR > 0 and AwakenLavaFx.Z_SMOKE > 0)
	_check("Hall背景压到z=-20", _main.get_node("Hall").z_index == -20)
	# 等前序拔刀的 tick 柱阵/迸发层全部播完自毁，得到干净基线
	# （觉醒演出 18:40 加倍后总窗 0.278+16×0.2≈3.5s，清场等待必须盖过它）
	await get_tree().create_timer(4.5).timeout
	var scene_root: Node = get_tree().current_scene
	var _snap_all := func() -> int:
		var n := 0
		for c in scene_root.get_children():
			if c is AnimatedSprite2D:
				n += 1
		return n
	var b0: int = _snap_all.call()
	AwakenLavaFx.spawn_burst(scene_root, Vector2(400.0, 300.0), 1)
	await get_tree().process_frame
	var b1: int = _snap_all.call()
	_check("spawn_burst生成7个特效层(白光柱已删)", b1 - b0 == 7)
	var p0: int = _snap_all.call()
	var p0_nodes: Array = []
	for c in scene_root.get_children():
		if c is AnimatedSprite2D:
			p0_nodes.append(c)
	AwakenLavaFx.spawn_pillar(scene_root, Vector2(400.0, 300.0), 1, 1)  # rock_count=1 确定性断言
	await get_tree().process_frame
	var p1: int = _snap_all.call()
	_check("spawn_pillar生成3个特效层(火柱+烟+飞石)", p1 - p0 == 3)
	# 烟雾层级要高一些（用户 18:27 拍板）：识别柱阵新节点，断言烟雾 z 高于火柱与飞石
	var smoke_z: int = -99
	var pillar_z: int = -99
	var fly_z: int = -99
	var pillar_scale: float = 0.0
	for c in scene_root.get_children():
		if c is AnimatedSprite2D and not p0_nodes.has(c):
			if c.sprite_frames == AwakenLavaFx.PILLAR_N_FRAMES:
				smoke_z = c.z_index
			elif c.sprite_frames == AwakenLavaFx.PILLAR_D_FRAMES:
				pillar_z = c.z_index
				pillar_scale = c.scale.x
			else:
				fly_z = c.z_index
	_check("烟雾层级高于火柱与飞石", smoke_z == AwakenLavaFx.Z_SMOKE and smoke_z > pillar_z and smoke_z > fly_z)
	_check("火柱加粗1.9倍(≈600宽>基底524)", is_equal_approx(pillar_scale, AwakenLavaFx.PILLAR_THICKEN))
	# 火光每段伤害起一根柱、连续不断（用户 18:57 拍板）：手动连打 4 段 → 4 根火柱
	var q0_nodes: Array = []
	for c in scene_root.get_children():
		if c is AnimatedSprite2D:
			q0_nodes.append(c)
	_player.awaken_tick_left = 4
	_player.awaken_tick_clock = 0.0
	for i in range(4):
		_player._awaken_tick()
	var pillar_count := 0
	for c in scene_root.get_children():
		if c is AnimatedSprite2D and not q0_nodes.has(c) and c.sprite_frames == AwakenLavaFx.PILLAR_D_FRAMES:
			pillar_count += 1
	_check("4段伤害起4根火柱(每段一根连续)", pillar_count == 4)
	# spawn_base_d / spawn_base_n：挂场景根、绝对坐标（19:07 bug fix：坑不跟玩家走）
	var s0: Array = []
	for c in scene_root.get_children():
		if c is AnimatedSprite2D:
			s0.append(c)
	AwakenLavaFx.spawn_base_d(scene_root, _player.sprite.global_position, 1)
	AwakenLavaFx.spawn_base_n(scene_root, _player.sprite.global_position, 1)
	var s1: Array = []
	for c in scene_root.get_children():
		if c is AnimatedSprite2D and not s0.has(c):
			s1.append(c)
	_check("spawn_base_d+n各1层", s1.size() == 2)
	var base_z_neg := true
	for c in s1:
		if (c as AnimatedSprite2D).z_index >= 0:
			base_z_neg = false
	_check("基底z低于角色层(-6/-5)", base_z_neg)
	# 基底不跟人：生成后挪玩家 50px，基底世界坐标必须不动
	var base_a := s1[0] as AnimatedSprite2D
	var base_pos: Vector2 = base_a.global_position
	_player.position += Vector2(50.0, 0.0)
	await get_tree().physics_frame
	_check("基底不跟玩家移动(砸坑留原地)", is_equal_approx(base_a.global_position.x, base_pos.x) \
		and is_equal_approx(base_a.global_position.y, base_pos.y))
	_player.position -= Vector2(50.0, 0.0)
	print("[AWAKENTEST] 合计 PASS=%d FAIL=%d" % [_pass, _fail])


func _find_mark(target: Node2D) -> AwakenMarkFx:
	for c in target.get_children():
		if c is AwakenMarkFx:
			return c
	return null
