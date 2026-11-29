extends Node2D

# 通过主场景检查 J 键交互、语音顺序和离开时的清理。

var _main: Node = null
var _npc = null
var _player = null
var _pass: int = 0
var _fail: int = 0

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_npc = _main.get_node("Actors/Saidoubao")
	_player = _main.get_node("Actors/Player")
	await _run()
	get_tree().quit(0 if _fail == 0 else 1)

func _tap(code: int) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()

func _frames() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame

func _check(name: String, ok: bool) -> void:
	print("[NPCTEST] %s: %s" % [name, "PASS" if ok else "FAIL"])
	if ok:
		_pass += 1
	else:
		_fail += 1

func _move_player_to(pos: Vector2) -> void:
	_player.global_position = pos
	await _frames()

func _run() -> void:
	# 1) 场景内存在 NPC，idle 动画 12 帧
	var sprite = _npc.get_node("Sprite")
	_check("NPC存在且idle 12帧", sprite.sprite_frames.get_animation_speed(&"idle") > 0.0 and sprite.sprite_frames.get_frame_count(&"idle") == 12)

	# 2) 初始：远离时不对话、不拦截（按 J 应触发奶蛙攻击）
	await _move_player_to(Vector2(358, 381))
	_tap(KEY_J)
	await _frames()
	_check("远离时J不触发对话", not _npc.talking)
	_check("远离时J可正常攻击", _player.action in [&"slash_1", &"slash_2", &"slash_3"])

	# 回到待机，避免上一动作干扰
	await _wait_idle()

	# 3) 靠近：按一次 J 开启对话，显示第 1 句，且奶蛙不出刀
	await _move_player_to(_npc.global_position + Vector2(40, 60))
	_tap(KEY_J)
	await _frames()
	_check("靠近J开启对话", _npc.talking)
	_check("首句=我是赛包豆", _npc.line_index == 0 and _npc.LINES[0] == "我是赛包豆")
	_check("对话开启时不出刀", _player.action == &"idle")

	var voice: AudioStreamPlayer = _npc.get_node("Voice")
	for i in range(3):
		_check("语音与台词 %d 同步" % (i + 1), _npc.talking and _npc.line_index == i and voice.playing and voice.stream.resource_path.ends_with("doubao%d.mp3" % (i + 1)))
		# 跳到录音末尾，由播放器自然发出 finished。
		voice.seek(maxf(0.0, voice.stream.get_length() - 0.2))
		for frame in range(180):
			await get_tree().physics_frame
			if not _npc.talking or _npc.line_index != i:
				break
	_check("三段播完收起对话", not _npc.talking and not voice.playing)
	_tap(KEY_J)
	await _frames()
	_check("重开从第一段播放", _npc.talking and _npc.line_index == 0 and voice.playing)
	_tap(KEY_J)
	await _frames()
	_check("对话中按 J 可提前换句", _npc.line_index == 1 and voice.playing and _player.action == &"idle")
	await _move_player_to(Vector2(358, 381))
	_check("走远后停止语音并收起对话", not _npc.talking and not voice.playing and _npc.line_index == 0)

	print("[NPCTEST] TOTAL pass=%d fail=%d" % [_pass, _fail])

func _wait_idle() -> void:
	for i in range(120):
		if _player.action == &"idle":
			return
		await get_tree().physics_frame
