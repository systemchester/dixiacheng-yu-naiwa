extends "res://_selftest/journey_route.gd"

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _echoes(hero: Node) -> Array[Node]:
	return hero.get_children().filter(func(node): return node is Sprite2D and node.top_level)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	change_scene_to_file(route.TRAINING)
	await scene_changed
	var hero = current_scene.player
	var dummy = current_scene.dummy
	var start := Vector2(500,390)
	hero.position = start
	for side in [1,-1]:
		hero.facing = side
		hero.position = start
		_key(KEY_K,true)
		await _frames(2)
		_expect(hero.action == &"dodge" and (start.x-hero.position.x)*side > 4,"按 K 立即朝身后移动")
		_expect(not hero.take_hit(start.x+side*25,true) and dummy.telegraph == 0,"起跳能闪过击倒，K 不触发木桩")
		var first: Sprite2D = _echoes(hero)[0]
		var at := first.global_position
		await _frames(5)
		_expect(_echoes(hero).size() >= 3 and first.global_position.is_equal_approx(at) and first.flip_h == (side < 0),"身后留下多道定在原处的同朝向残影")
		await _frames(8)
		_expect(hero.facing == side and hero.elevation > 22 and hero.elevation <= 24.1,"经过低跳顶点且保持朝向")
		_expect(not hero.take_hit(start.x+side*25,true),"动作中段仍处于闪避保护")
		var smooth_descent := true
		var previous := Vector2(hero.position.x,hero.elevation)
		for i in 13:
			await physics_frame
			var step := Vector2(hero.position.x,hero.elevation) - previous
			# A 24 px parabola over 208 px has a maximum slope of 4*24/208.
			if step.x*side >= 0 or step.y > 0.01 or -step.y > absf(step.x)*0.47+0.01:
				smooth_descent = false
			previous += step
		_expect(smooth_descent,"后半程持续后移，下降斜率平缓到接地")
		_expect(hero.action == &"dodge" and hero.elevation > 0,"第 28 帧仍在下落")
		await _frames(2)
		_expect(hero.action == &"idle" and hero.elevation == 0 and absf((start.x-hero.position.x)*side-208) < 1 and is_equal_approx(hero.position.y,start.y),"0.48 秒后退 208 像素并落回原纵深")
		_key(KEY_K,false)
		_tap(KEY_K)
		await _frames(4)
		_expect(hero.action == &"idle","冷却中重复按键不触发")
		await _frames(23)
		_expect(_echoes(hero).is_empty(),"残影淡出并回收")
	_tap(KEY_J)
	await _frames(2)
	_tap(KEY_K)
	await _frames(2)
	_expect(hero.action == &"dodge","普通攻击可用后跳取消")
	await _frames(19)
	_expect(hero.take_hit(hero.position.x+20) and hero.action == &"hurt" and hero.elevation == 0,"后跳末段能被击中并正确落地")
	await _frames(40)
	hero.position = start
	hero.facing = 1
	var cover := preload("res://world/dungeon_cover.gd").new()
	cover.position = start - Vector2(74,0)
	current_scene.add_child(cover)
	await _frames(2)
	_tap(KEY_K)
	await _frames(18)
	_expect(hero.position.x > cover.position.x+cover.HALF.x and hero.position.x < start.x-5,"实际场景障碍拦住后跳")
	await _frames(25)
	_tap(KEY_SPACE)
	await _frames(3)
	_tap(KEY_K)
	await _frames(2)
	_expect(hero.action == &"jump","正常跳跃期间无法再次空中后跳")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[BACKSTEP] failures=",failures)
	quit(1 if failures else 0)
