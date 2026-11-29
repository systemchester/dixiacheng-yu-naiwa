extends SceneTree

# C搓招 + 翔跃 buff + 银光落刃 F104 自测。
# 覆盖：上上+C=翔跃 / 下右+C=血狂 / 上+C=暴走；
#       整套 0.5s 超时失效；C不再跳跃、空格跳跃；
#       翔跃 20s 且起跳速度 x2；银光落刃空中 F104 落地 F69；搓招成功头顶飘字。

var checks := 0
var failures := 0
var held := {}
var route: Node

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("[BUFCMD] PASS ", message)
	else:
		failures += 1
		print("[BUFCMD] FAIL ", message)

func _key(code: Key, pressed: bool) -> void:
	if held.get(code,false) == pressed:
		return
	held[code] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)

func _frames(n: int) -> void:
	for i in range(n): await physics_frame

func _finish() -> void:
	print("[BUFCMD] TOTAL checks=%d pass=%d fail=%d" % [checks, checks-failures, failures])
	quit(1 if failures > 0 else 0)

func _enter_arena() -> Node:
	change_scene_to_file("res://arena/main.tscn")
	await scene_changed
	await _frames(2)
	return current_scene.get_node("Actors/Player")

func _clear(p) -> void:
	p.buff_left = 0.0
	p.frenzy_left = 0.0
	p.soar_left = 0.0
	p.pending = &""
	p.elevation = 0.0
	p.lift_speed = 0.0
	p._start(&"idle")
	for child in p.get_children():
		if child is Label: child.queue_free()
	await _frames(2)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")

	# --- 键位：空格跳跃，C 确认搓招 ---
	var leap_events: Array = InputMap.action_get_events(&"leap")
	var has_space: bool = false
	var has_c: bool = false
	for ev in leap_events:
		if ev is InputEventKey:
			if ev.physical_keycode == KEY_SPACE: has_space = true
			if ev.physical_keycode == KEY_C: has_c = true
	_expect(has_space, "leap 绑定空格")
	_expect(not has_c, "leap 不绑定 C")

	var p := await _enter_arena()
	_expect(p != null, "练习场玩家存在")
	if p == null:
		_finish()
		return

	# --- 上上+C = 翔跃 ---
	await _clear(p)
	_tap(KEY_W); _tap(KEY_W); _tap(KEY_C)
	await _frames(2)
	_expect(p.soar_left > 19.0, "上上+C 触发翔跃 20s")
	_expect(p.soar_left <= 20.0, "翔跃时长不超过 20s")
	var labels := _count_labels(p)
	_expect(labels > 0, "搓招成功头顶飘出招式名")

	# --- 翔跃期间起跳速度 x2 ---
	await _clear(p)
	p.soar_left = 10.0
	p.pending = &"jump"
	p._try_request(false)
	_expect(is_equal_approx(p.lift_speed,p.jump_speed*2.0),"翔跃期间起跳速度 x2")
	await _clear(p)
	p.pending = &"jump"
	p._try_request(false)
	_expect(is_equal_approx(p.lift_speed,p.jump_speed),"无翔跃起跳速度正常")

	# --- 下右+C = 血之狂暴 ---
	await _clear(p)
	_tap(KEY_S); _tap(KEY_D); _tap(KEY_C)
	await _frames(2)
	_expect(p.pending == &"focus" or p.buff_left > 0.0 or p.action == &"focus","下右+C 触发血之狂暴")

	# --- 上+C = 暴走 ---
	await _clear(p)
	_tap(KEY_W); _tap(KEY_C)
	await _frames(2)
	_expect(p.pending == &"frenzy" or p.frenzy_left > 0.0 or p.action == &"frenzy","上+C 触发暴走")

	# --- 整套超时：上 上 等 0.6s 再C，不应触发 ---
	await _clear(p)
	_tap(KEY_W); _tap(KEY_W)
	await _frames(40)  # 60fps 下约 0.66s，超过 0.5s 窗口
	_expect(p.buff_seq.is_empty(),"超过 0.5s 窗口后方向序列被清空")
	_tap(KEY_C)
	await _frames(2)
	_expect(p.soar_left <= 0.0,"整套超时后C不再触发翔跃")

	# --- C不跳跃 ---
	await _clear(p)
	_tap(KEY_C)
	await _frames(2)
	_expect(p.action != &"jump" and p.elevation <= 0.0,"C不再触发跳跃")
	_tap(KEY_SPACE)
	await _frames(2)
	_expect(p.action == &"jump","空格键触发跳跃")

	# --- 银光落刃空中 F104，落地 F69 ---
	await _clear(p)
	p.elevation = 80.0
	p.lift_speed = -50.0
	p._start(&"silver_fall")
	await _frames(2)
	_expect(p.sprite.animation == &"air_cut" and p.sprite.frame == 2,"银光落刃空中定格 F104")
	var run_guard := 0
	while p.elevation > 0 and run_guard < 200:
		await physics_frame
		run_guard += 1
	_expect(p.elevation <= 0,"银光落刃正常落地")
	# 落地那一帧 _render_pose(last_pose) -> slam 末帧
	_expect(p.sprite.animation == &"slam","银光落刃落地切回 slam 动画")

	_finish()

func _count_labels(p) -> int:
	var n := 0
	for child in p.get_children():
		if child is Label: n += 1
	return n
