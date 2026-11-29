extends Node2D

## 诊断：挂刀buff + X普攻命中木桩 → 追踪 mark 生成 + 识别红色放射特效来源。

var _main: Node = null
var _player = null

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = _main.get_node("Actors/Player")
	var dummy: Node2D = null
	for t in get_tree().get_nodes_in_group("fighter_targets"):
		if t != _player:
			dummy = t
	# 玩家直接放到木桩旁边
	_player.global_position = dummy.global_position + Vector2(-90.0, 0.0)
	_tap()
	await _wait_for(func(): return _player.awaken_ready_left > 0.0)
	print("[MARKDIAG] buff就绪 玩家x=%s 木桩x=%s" % [_player.global_position.x, dummy.global_position.x])
	var before_scene := _collect()
	var before_sprite := _collect_sprite()
	_tap_x()
	for i in range(30):
		await get_tree().physics_frame
		var new_scene := _diff(_collect(), before_scene)
		var new_sprite := _diff(_collect_sprite(), before_sprite)
		if new_scene.is_empty() and new_sprite.is_empty():
			continue
		print("[MARKDIAG] f%02d action=%s 新增scene=%s 新增sprite=%s" % [i, _player.action, str(new_scene), str(new_sprite)])
		before_scene = _collect()
		before_sprite = _collect_sprite()
	print("[MARKDIAG] 木桩子节点:")
	for c in dummy.get_children():
		var fc: int = -1
		if c is AnimatedSprite2D and c.sprite_frames != null and c.sprite_frames.has_animation(&"default"):
			fc = c.sprite_frames.get_frame_count(&"default")
		print("[MARKDIAG]   ", c.get_class(), " frames=", fc, " gpos=", c.global_position if c is Node2D else Vector2.ZERO)
	get_tree().quit(0)

func _tap() -> void:
	var down := InputEventKey.new()
	down.physical_keycode = 84
	down.pressed = true
	_player._unhandled_input(down)
	var up := InputEventKey.new()
	up.physical_keycode = 84
	up.pressed = false
	_player._unhandled_input(up)

func _tap_x() -> void:
	var down := InputEventKey.new()
	down.physical_keycode = 88
	down.pressed = true
	_player._unhandled_input(down)
	var up := InputEventKey.new()
	up.physical_keycode = 88
	up.pressed = false
	_player._unhandled_input(up)

func _collect() -> Dictionary:
	var d := {}
	for c in get_tree().current_scene.get_children():
		d[c.get_instance_id()] = c.get_class()
	return d

func _collect_sprite() -> Dictionary:
	var d := {}
	for c in _player.sprite.get_children():
		d[c.get_instance_id()] = c.get_class()
	return d

func _diff(cur: Dictionary, old: Dictionary) -> Array:
	var r := []
	for id in cur:
		if not old.has(id):
			r.append(cur[id])
	return r

func _wait_for(cond: Callable, frames: int = 240) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false
