extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_digits_%d.cfg" % OS.get_process_id())
	route.room = 1
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	var field = current_scene
	var hud = field.hud
	var mobs := get_nodes_in_group("fighter_targets")
	var feet: Vector2 = mobs[0].to_global(Vector2.ZERO)

	# ① 普通伤害 → 橙红贴图数字
	hud.popups.clear()
	hud.record_hit(123, feet)
	var popup: Dictionary = hud.popups.back()
	var valid: bool = popup.has("digits") and popup.digits.size() == 3
	for tex in popup.digits:
		valid = valid and is_instance_valid(tex) and tex.get_width() > 0 and tex.get_height() > 0
	_expect(valid, "record_hit 生成 3 张有效数字贴图")
	_expect(popup.digits[0] == hud.DNF_DIGITS.orange[1] and popup.digits[2] == hud.DNF_DIGITS.orange[3],
		"数字位映射正确（1→orange_1, 3→orange_3）")
	_expect(popup.font_size == hud.DNF_DIGIT_HEIGHT and popup.extent.x > 0.0,
		"贴图 popup 行高与宽度有效")

	# ② 技巧判定 → 青蓝组 + 技巧词后缀
	hud.popups.clear()
	hud.record_hit(456, feet, Combat.Technique.COUNTER)
	popup = hud.popups.back()
	_expect(popup.has("digits") and popup.digits[0] == hud.DNF_DIGITS.cyan[4],
		"破招判定走青蓝组（4→cyan_4）")
	_expect(popup.suffix == "破招", "技巧词作为文字后缀保留")

	# ③ 纯文字 popup 不受影响
	hud.popups.clear()
	hud.show_number(Vector2(300,200),"21")
	popup = hud.popups.back()
	_expect(not popup.has("digits") and popup.text == "21", "show_number 文字路径不受影响")

	# ④ 非数字串拒绝进贴图路径（防误用）
	hud.popups.clear()
	hud.show_world_digits(feet,"12a3")
	_expect(hud.popups.is_empty(), "非数字串不进贴图路径")

	# ⑤ 同点连击排开互不遮挡
	hud.popups.clear()
	for i in 3:
		hud.record_hit(77, feet)
	var rects: Array[Rect2] = []
	var separate := true
	for entry in hud.popups:
		var rect := Rect2(entry.p, entry.extent)
		for previous in rects:
			if rect.intersects(previous): separate = false
		rects.append(rect)
	_expect(separate and hud.popups.size() == 3, "同位置三连击数字互不遮挡")

	# ⑥ 源码断言：record_hit 不再走文字路径（防回归）
	var source := FileAccess.get_file_as_string("res://arena/hud.gd")
	var start := source.find("func record_hit")
	var end := source.find("func ", start + 10)
	var body := source.substr(start, end - start)
	_expect(not body.contains("show_world_number"), "record_hit 函数体不含 show_world_number（防回归文字路径）")

	quit(failures)
