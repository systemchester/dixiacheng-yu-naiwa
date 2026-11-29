extends Node2D

## 诊断：base 层挂载后的渲染属性（防错版：遍历时先查 has_animation）。

var _main: Node = null
var _player = null

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = _main.get_node("Actors/Player")
	_tap()
	await _wait_for(func(): return _player.awaken_ready_left > 0.0)
	_tap()
	var ok := await _wait_for(_has_base, 120)
	print("[DIAG] base层出现:", ok)
	if not ok:
		print("[DIAG] 120帧内未检测到5帧base层！当前 sprite 子节点：")
		for c in _player.sprite.get_children():
			var desc := "AnimatedSprite2D"
			if c is AnimatedSprite2D and c.sprite_frames != null:
				desc = "AS2D anims=%s" % str(c.sprite_frames.get_animation_names())
			print("[DIAG]   child: %s pos=%s" % [desc, c.position])
		get_tree().quit(1)
		return
	print("[DIAG] sprite: gpos=%s gscale=%s z=%d flip=%s" % [
		_player.sprite.global_position, _player.sprite.global_scale, _player.sprite.z_index, _player.sprite.flip_h])
	for c in _player.sprite.get_children():
		if c is AnimatedSprite2D and c.sprite_frames != null and c.sprite_frames.has_animation(&"default"):
			print("[DIAG] fx: frames=%d lpos=%s gpos=%s gscale=%s z=%d vis=%s playing=%s frame=%d tex_w=%d" % [
				c.sprite_frames.get_frame_count(&"default"), c.position, c.global_position,
				c.global_scale, c.z_index, c.visible, c.is_playing(), c.frame,
				0])
	await get_tree().create_timer(1.0).timeout
	print("[DIAG] === 1s 后 base 层状态 ===")
	for c in _player.sprite.get_children():
		if c is AnimatedSprite2D and c.sprite_frames != null and c.sprite_frames.has_animation(&"default") and c.sprite_frames.get_frame_count(&"default") == 5:
			print("[DIAG] base_n 仍存在: vis=%s modulate=%s gpos=%s" % [c.visible, c.modulate, c.global_position])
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

func _has_base() -> bool:
	for c in _player.sprite.get_children():
		if c is AnimatedSprite2D and c.sprite_frames != null and c.sprite_frames.has_animation(&"default") and c.sprite_frames.get_frame_count(&"default") == 5:
			return true
	return false

func _wait_for(cond: Callable, frames: int = 240) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false
