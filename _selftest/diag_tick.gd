extends Node2D

## 诊断：拔刀后每 0.1s 统计场景中存活特效层与 pillar_d 实例数。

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
	var t0 := Time.get_ticks_msec()
	for i in range(16):
		await get_tree().create_timer(0.1).timeout
		var pillar_d := 0
		var pillar_n := 0
		var others := 0
		for c in get_tree().current_scene.get_children():
			if c is AnimatedSprite2D and c.sprite_frames != null:
				var n := str(c.sprite_frames.resource_path)
				if "pillar_d" in n:
					pillar_d += 1
				elif "pillar_n" in n:
					pillar_n += 1
				else:
					others += 1
		print("[TICKDIAG] t=%.1fs action=%s tick_left=%d pillar_d=%d pillar_n=%d others=%d" % [
			(Time.get_ticks_msec() - t0) / 1000.0, _player.action, _player.awaken_tick_left, pillar_d, pillar_n, others])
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

func _wait_for(cond: Callable, frames: int = 240) -> bool:
	for i in range(frames):
		if cond.call():
			return true
		await get_tree().physics_frame
	return false
