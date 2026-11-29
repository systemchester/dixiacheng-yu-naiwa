extends Node2D

## 暴走红环特效自测：资源接入、缩放对齐、播放自毁。

const BerserkFx = preload("res://effects/berserk_fx.gd")

var _pass: int = 0
var _fail: int = 0

func _ready() -> void:
	await _run()
	get_tree().quit(0 if _fail == 0 else 1)

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[BRKTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _fx_children() -> Array[BerserkFx]:
	var found: Array[BerserkFx] = []
	for child in get_children():
		if child is BerserkFx:
			found.append(child as BerserkFx)
	return found

func _run() -> void:
	var fx: BerserkFx = BerserkFx.spawn(self, Vector2(120.0, 200.0))
	_check("节点是 AnimatedSprite2D", fx is AnimatedSprite2D)
	_check("6 帧资源已挂", fx.sprite_frames != null and fx.sprite_frames.get_frame_count(&"berserk") == 6)
	_check("10fps（原gif 100ms/帧）", is_equal_approx(fx.sprite_frames.get_animation_speed(&"berserk"), 10.0))
	_check("单次播放不循环", fx.sprite_frames.get_animation_loop(&"berserk") == false)
	_check("缩放跟随脚本常量", is_equal_approx(fx.scale.x, BerserkFx.DISPLAY_SCALE) and is_equal_approx(fx.scale.y, BerserkFx.DISPLAY_SCALE))
	_check("环中心对齐脚底偏移 -8", is_equal_approx(fx.offset.y, -8.0))
	_check("落点正确", fx.global_position.is_equal_approx(Vector2(120.0, 200.0)))
	_check("正在播放", fx.is_playing())

	await get_tree().create_timer(0.25).timeout
	_check("帧已推进", fx != null and fx.frame > 0)

	await get_tree().create_timer(0.6).timeout
	_check("播完自毁（0.6s 动画后）", _fx_children().is_empty())
	print("[BRKTEST] TOTAL %d/%d" % [_pass, _pass + _fail])
