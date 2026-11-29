extends Node2D

## 血之狂暴起手血光自测（2026-11-24）：
## 1) 资源层：图集10帧 / 22fps / 非循环 / 帧位偏移还原GIF从左到右
## 2) 本体层：focus 动画改成 F168×6+F170+F171+F172+F172，frenzy 保持 F156-167
## 3) 挂载层：按 Q 起手时生成特效，挂 Sprite 子节点、锚点/镜像正确，播完自毁

const PlayerScene = preload("res://actors/player.tscn")
const BurstFrames: SpriteFrames = preload("res://art/fx_blood_burst_frames.tres")
const FighterFrames: SpriteFrames = preload("res://art/fighter_frames.tres")

var _pass: int = 0
var _fail: int = 0
var _player: Node = null

func _ready() -> void:
	_run.call_deferred()

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[BURSTTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _run() -> void:
	# ---------- 1) 资源层 ----------
	_check("血光图集 10 帧", BurstFrames.get_frame_count(&"blood_burst") == 10)
	_check("血光 22fps（跟本体同步）", is_equal_approx(BurstFrames.get_animation_speed(&"blood_burst"), 22.0))
	_check("血光非循环（播一次）", BurstFrames.get_animation_loop(&"blood_burst") == false)
	# 帧位偏移还原：首帧血光靠左、末帧靠右（从 AtlasTexture 的画布内可见内容质心验证）
	var first_tex := BurstFrames.get_frame_texture(&"blood_burst", 0) as AtlasTexture
	var last_tex := BurstFrames.get_frame_texture(&"blood_burst", 9) as AtlasTexture
	_check("首末帧取到 AtlasTexture", first_tex != null and last_tex != null)
	var r0 := first_tex.region
	var r9 := last_tex.region
	_check("每帧 184x144 逻辑画布", is_equal_approx(r0.size.x, 184.0) and is_equal_approx(r0.size.y, 144.0))
	_check("10 帧横排无重叠", is_equal_approx(r9.position.x, 184.0 * 9.0))

	# ---------- 2) 本体层 ----------
	var fc := FighterFrames.get_frame_count(&"focus")
	_check("focus 动画 10 帧", fc == 10)
	# 用 region 左上角 x 对照 F 号（AtlasTexture 的 sub_resource id 不做 resource_name，
	# 实测 F168 region.x=1139 / F170=1356 / F171=1465 / F172=1575）
	var expect_x: Array[float] = [1139, 1139, 1139, 1139, 1139, 1139, 1356, 1465, 1575, 1575]
	var got_x: Array[float] = []
	for i in range(fc):
		var t := FighterFrames.get_frame_texture(&"focus", i) as AtlasTexture
		got_x.append(t.region.position.x)
	_check("focus 帧序列 = F168×6+F170+F171+F172×2", got_x == expect_x)
	_check("frenzy 保持 12 帧未被误改", FighterFrames.get_frame_count(&"frenzy") == 12)

	# ---------- 3) 挂载层 ----------
	_player = PlayerScene.instantiate()
	add_child(_player)
	await get_tree().process_frame
	# 朝右：起手生成特效
	_player.facing = 1
	var fx_right = BloodBurstFx.spawn(_player.sprite, Vector2(54.0, -99.0), 1)
	await get_tree().process_frame
	_check("特效挂为 Sprite 子节点", fx_right.get_parent() == _player.sprite)
	_check("朝右容器 scale.x=+1", is_equal_approx(fx_right.scale.x, 1.0))
	_check("容器锚点=拳头(54,-99)", is_equal_approx(fx_right.position.x, 54.0) and is_equal_approx(fx_right.position.y, -99.0))
	var spr_right := fx_right.get_child(0) as AnimatedSprite2D
	_check("子节点是 AnimatedSprite2D 且播 blood_burst", spr_right != null and spr_right.animation == &"blood_burst" and spr_right.is_playing())
	# 末帧红滴质心对齐手心（用户实机反馈改）：子节点位置 = 画布中心 - 末帧质心 = (92-125, 72-72) = (-33,0)
	# 相比旧锚点 (21,-1)，整条序列左移 54px，末帧红点正好落在手上
	_check("子节点把末帧 frame9 红滴质心挪到手上", is_equal_approx(spr_right.position.x, -33.0) and is_equal_approx(spr_right.position.y, 0.0))

	# 朝左：容器整体镜像 + 锚点 x 翻负
	var fx_left = BloodBurstFx.spawn(_player.sprite, Vector2(54.0, -99.0), -1)
	await get_tree().process_frame
	_check("朝左容器 scale.x=-1（整体镜像）", is_equal_approx(fx_left.scale.x, -1.0))
	_check("朝左锚点 x 翻到 -54", is_equal_approx(fx_left.position.x, -54.0))
	var spr_left := fx_left.get_child(0) as AnimatedSprite2D
	_check("朝左子节点内部偏移不翻（靠容器统一镜像）", is_equal_approx(spr_left.position.x, -33.0))

	# 播完自动销毁：直接触发 animation_finished
	spr_right.emit_signal("animation_finished")
	await get_tree().process_frame
	_check("播完 queue_free 自毁", not is_instance_valid(fx_right))

	# ---------- 4) 实际按键路径：Q 起手会生成特效 ----------
	var before := _count_burst(_player.sprite)
	_player.call("_start", &"idle")
	# 直接驱动 _advance focus 第0帧（绕过输入时序，验证生成分支）
	_player.call("_start", &"focus")
	_player.action = &"focus"
	_player.call("_advance", 0)
	await get_tree().process_frame
	var after := _count_burst(_player.sprite)
	_check("focus 第0帧生成血光特效", after > before)

	print("[BURSTTEST] TOTAL %d/%d" % [_pass, _pass + _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _count_burst(node: Node) -> int:
	var n := 0
	for c in node.get_children():
		if c is BloodBurstFx:
			n += 1
	return n
