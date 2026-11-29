extends Node2D

## 血之狂暴视觉自测：飘血循环挂接、红染随 buff 开关、占位光环退役。

const PlayerScene = preload("res://actors/player.tscn")

var _pass: int = 0
var _fail: int = 0
var _player: Node = null

func _ready() -> void:
	_player = PlayerScene.instantiate()
	add_child(_player)
	await get_tree().process_frame
	await _run()
	get_tree().quit(0 if _fail == 0 else 1)

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[FURYTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _run() -> void:
	var fx: AnimatedSprite2D = _player._fury_fx
	_check("飘血节点已挂为 Sprite 子节点", fx != null and fx.get_parent() == _player.sprite)
	_check("8 帧资源已挂", fx.sprite_frames.get_frame_count(&"blood_fury") == 8)
	_check("10fps（原gif 100ms/帧）", is_equal_approx(fx.sprite_frames.get_animation_speed(&"blood_fury"), 10.0))
	_check("循环播放", fx.sprite_frames.get_animation_loop(&"blood_fury") == true)
	_check("缩放跟随脚本常量", is_equal_approx(fx.scale.x, BloodFuryFx.DISPLAY_SCALE))
	_check("占位光环已退役（Aura 常隐）", _player.aura.visible == false)

	# buff 期间：飘血可见 + 红染开启
	_player.buff_left = 5.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("buff期间飘血可见", fx.visible and fx.is_playing())
	var s: float = _player._tint_mat.get_shader_parameter("strength")
	_check("buff期间红染开启(0.55)", is_equal_approx(s, 0.55))

	# 飘血帧框底缘对齐脚底：底缘 y = fx.position.y + 显示半高，应等于脚底线
	# （margin 虚框下的可见帧下缘 + sprite.offset），与 player.gd 同一套公式
	var atlas := _player.sprite.sprite_frames.get_frame_texture(
		_player.sprite.animation, _player.sprite.frame) as AtlasTexture
	var feet_y: float = _player.sprite.offset.y + atlas.margin.position.y \
		+ atlas.region.size.y - atlas.get_size().y * 0.5
	var fx_bottom: float = fx.position.y + BloodFuryFx.DISPLAY_HALF_HEIGHT
	_check("飘血帧框底缘对齐脚底(%.1f≈%.1f)" % [fx_bottom, feet_y],
		is_equal_approx(fx_bottom, feet_y))

	# buff 结束：飘血隐藏 + 红染归零
	_player.buff_left = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("buff结束飘血隐藏", fx.visible == false)
	s = _player._tint_mat.get_shader_parameter("strength")
	_check("buff结束红染归零", is_equal_approx(s, 0.0))
	print("[FURYTEST] TOTAL %d/%d" % [_pass, _pass + _fail])
