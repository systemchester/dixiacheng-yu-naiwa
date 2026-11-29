extends SceneTree

# 城镇走路动画自测：
# 1) walk 动画结构：12 帧 / speed 12 / 纹理来自 fighter_walk.png / region 与 margin
# 2) 锚点与 run 帧对齐：画布尺寸、水平中心、脚底
# 3) 行为：城镇普通移动=walk，城镇冲刺=run；练习场=run

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("[TOWNW] PASS ", message)
	else:
		failures += 1
		print("[TOWNW] FAIL ", message)

func _wait_scene(path: String, limit: int) -> bool:
	for i in range(limit):
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await physics_frame
	return false

func _player() -> Node:
	if current_scene == null:
		return null
	return current_scene.get_node_or_null("Actors/Player")

func _motion(p: Node, sprint: bool) -> StringName:
	p._start(&"idle")
	p._ground_motion(Vector2.RIGHT, sprint, 0.016)
	return p.action

func _finish() -> void:
	print("[TOWNW] TOTAL checks=%d pass=%d fail=%d" % [checks, checks - failures, failures])
	quit(1 if failures > 0 else 0)

func _run() -> void:
	var sf := load("res://art/fighter_frames.tres") as SpriteFrames
	_expect(sf != null, "SpriteFrames 加载成功")
	if sf == null:
		_finish()
		return

	_expect(sf.has_animation(&"walk"), "walk 动画存在")
	_expect(sf.get_frame_count(&"walk") == 12, "walk 帧数=12")
	_expect(is_equal_approx(sf.get_animation_speed(&"walk"), 12.0), "walk speed=12")

	var t0 := sf.get_frame_texture(&"walk", 0) as AtlasTexture
	_expect(t0 != null and t0.atlas != null and t0.atlas.resource_path == "res://art/fighter_walk.png", "walk 纹理来自 fighter_walk.png")
	var t11 := sf.get_frame_texture(&"walk", 11) as AtlasTexture
	_expect(t11 != null and t11.region == Rect2(1666, 324, 132, 122), "walk 末帧 region 正确")

	var run0 := sf.get_frame_texture(&"run", 0) as AtlasTexture
	if t0 != null and run0 != null:
		_expect(t0.region == Rect2(66, 68, 132, 122), "walk 首帧 region 正确")
		_expect(t0.margin == Rect2(170, 228, 316, 262), "walk 首帧 margin 正确")
		# 画布必须一致，否则 AnimatedSprite2D 居中绘制时整只角色会偏移
		_expect(t0.get_size() == run0.get_size(), "walk/run 画布一致 %s" % [t0.get_size()])
		# 基准改为 idle F0：region 121x118 被角色占满 → 中心偏移 60.5、底部偏移 118
		var idle0 := sf.get_frame_texture(&"idle", 0) as AtlasTexture
		_expect(idle0 != null, "idle 首帧纹理存在")
		if idle0 != null:
			var idle_cx: float = idle0.margin.position.x + 60.5
			var walk_cx: float = t0.margin.position.x + 69.5
			_expect(absf(idle_cx - walk_cx) <= 1.0, "walk/idle 水平中心对齐 %.1f vs %.1f" % [walk_cx, idle_cx])
			var idle_foot: float = idle0.margin.position.y + 118.0
			var walk_foot: float = t0.margin.position.y + 119.0
			_expect(absf(idle_foot - walk_foot) <= 1.0, "walk/idle 脚底对齐 %.1f vs %.1f" % [walk_foot, idle_foot])

	change_scene_to_file("res://arena/main.tscn")
	if await _wait_scene("res://arena/main.tscn", 300):
		var p := _player()
		_expect(p != null, "练习场玩家存在")
		if p != null:
			_expect(_motion(p, false) == &"run", "练习场普通移动=run")
			_expect(_motion(p, true) == &"run", "练习场冲刺=run")
	else:
		_expect(false, "练习场场景加载")

	change_scene_to_file("res://world/street.tscn")
	if await _wait_scene("res://world/street.tscn", 300):
		await physics_frame
		var p2 := _player()
		_expect(p2 != null, "城镇玩家存在")
		if p2 != null:
			_expect(_motion(p2, false) == &"walk", "城镇普通移动=walk")
			_expect(_motion(p2, true) == &"run", "城镇冲刺=run")
	else:
		_expect(false, "城镇场景加载")

	_finish()
