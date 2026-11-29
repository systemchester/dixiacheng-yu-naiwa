extends Node2D

## 官方十字斩特效自测：资源接入、正常叠加（图集自带alpha）、facing 翻转、同位重叠、播完自毁、技能触发。

const CrossSlashFx = preload("res://effects/cross_slash_fx.gd")

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _player = null

func _ready() -> void:
	var packed: PackedScene = load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = _main.get_node("Actors/Player")
	await _run()
	_main.queue_free()
	var music = get_node("/root/Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	await get_tree().process_frame
	OS.delay_msec(250)
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[CFXTEST] %s: %s" % [label, "PASS" if ok else "FAIL"])

func _fx_nodes() -> Array[AnimatedSprite2D]:
	var found: Array[AnimatedSprite2D] = []
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is CrossSlashFx:
			found.append(node as AnimatedSprite2D)
		for child in node.get_children():
			stack.append(child)
	return found

func _wait_for(cond: Callable, frames: int = 240) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false

func _run() -> void:
	# 1. 横斩痕：资源、时长、材质、翻转、位置
	var where := Vector2(500.0, 400.0)
	CrossSlashFx.spawn_slash(self, where, 1)
	var nodes := _fx_nodes()
	_check("横斩已生成", nodes.size() == 1)
	if nodes.size() == 1:
		var fx := nodes[0]
		_check("是 AnimatedSprite2D", fx is AnimatedSprite2D)
		_check("10 帧资源已挂", fx.sprite_frames != null and fx.sprite_frames.get_frame_count(&"slash") == 10)
		_check("18fps（与角色 cross 前 10 帧同步）", is_equal_approx(fx.sprite_frames.get_animation_speed(&"slash"), 18.0))
		_check("GPU 序列保留图集原色和透明度", fx.material is ShaderMaterial and fx.material.shader == CrossSlashFx.PixelFX.NORMAL)
		_check("原尺寸 scale=1", is_equal_approx(fx.scale.x, 1.0) and is_equal_approx(fx.scale.y, 1.0))
		_check("朝右不翻转", fx.flip_h == false)
		_check("落点正确", fx.global_position.is_equal_approx(where))
		_check("正在播放", fx.is_playing())
	# 反向翻转
	CrossSlashFx.spawn_slash(self, where, -1)
	nodes = _fx_nodes()
	var flipped_count: int = nodes.filter(func(n: AnimatedSprite2D) -> bool: return n.flip_h == true).size()
	_check("朝左翻转", nodes.size() == 2 and flipped_count == 1)
	# 2. 终结斩：十字+弧月同位重叠
	CrossSlashFx.spawn_finish(self, where, 1)
	nodes = _fx_nodes()
	_check("终结斩两个节点", nodes.size() == 4)
	var cross := _find_anim(&"finish_cross")
	var arc := _find_anim(&"finish_arc")
	_check("十字 3 帧 @9fps（每帧占2格铺满6帧）", cross != null and cross.sprite_frames.get_frame_count(&"finish_cross") == 3 and is_equal_approx(cross.sprite_frames.get_animation_speed(&"finish_cross"), 9.0))
	_check("弧月 2 帧 @6fps（每帧占3格铺满6帧）", arc != null and arc.sprite_frames.get_frame_count(&"finish_arc") == 2 and is_equal_approx(arc.sprite_frames.get_animation_speed(&"finish_arc"), 6.0))
	if cross != null and arc != null:
		_check("十字弧月同位重叠", cross.global_position.is_equal_approx(arc.global_position))
	# 3. 终结斩前冲漂移：播放中途应已向面向方向移动
	await get_tree().create_timer(0.2).timeout
	if cross != null and arc != null:
		var moved_right: bool = cross.global_position.x > where.x + 10.0 and arc.global_position.x > where.x + 10.0
		var same_drift: bool = is_equal_approx(cross.global_position.x, arc.global_position.x)
		_check("终结斩播放中向右漂移", moved_right)
		_check("十字弧月漂移同步", same_drift)
	# 4. 播完自毁（横斩 0.556s / 终结 0.333s）
	await get_tree().create_timer(0.9).timeout
	_check("播完全部自毁", _fx_nodes().is_empty())
	# 4. 真技能触发：按 D 释放十字斩
	var down := InputEventKey.new()
	down.physical_keycode = KEY_L
	down.pressed = true
	_player._unhandled_input(down)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_L
	up.pressed = false
	_player._unhandled_input(up)
	var saw_slash := false
	var saw_pair := false
	for i in range(240):
		var live := _fx_nodes()
		var anims: Array = live.map(func(n: AnimatedSprite2D) -> StringName: return n.animation)
		if not saw_slash and &"slash" in anims:
			saw_slash = true
		if not saw_pair and anims.has(&"finish_cross") and anims.has(&"finish_arc"):
			saw_pair = true
		if _player.action == &"idle" and saw_pair:
			break
		await get_tree().physics_frame
	_check("触发 cross 后横斩出现", saw_slash)
	_check("终结段十字+弧月同现", saw_pair)
	var cleaned := await _wait_for(func(): return _fx_nodes().is_empty(), 240)
	_check("技能结束后特效清空", cleaned)
	var back_idle: bool = await _wait_for(func(): return _player.action == &"idle")
	_check("技能结束回待机", back_idle)
	print("[CFXTEST] TOTAL %d/%d" % [_pass, _pass + _fail])

func _find_anim(anim: StringName) -> AnimatedSprite2D:
	for node in _fx_nodes():
		if node.animation == anim:
			return node
	return null
