extends "res://_selftest/journey_route.gd"

## F2 键位方案切换自测：默认站长、F2→DNF、再按→站长。
## 直接查 InputMap 实际绑定，不依赖按键注入时序。

func _codes(action: StringName) -> Array[int]:
	var out: Array[int] = []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			out.append((e as InputEventKey).physical_keycode)
	return out

func _has(action: StringName, code: Key) -> bool:
	return _codes(action).has(code)

func _run() -> void:
	await process_frame
	var km := root.get_node("Keymap")
	if not _expect(km != null, "Keymap autoload 已加载"): return
	_expect(not km.is_dnf, "默认使用站长键位")

	# 记录站长启动快照：用户可能在本机编辑器改过 project.godot（如 leap 空格→C），
	# 切回时必须精确还原到「启动时的真值」，而不是断言里写死的某个键。
	var leap_at_start := _codes(&"leap")

	# 站长默认绑定（来自 project.godot）
	_expect(_has(&"move_left", KEY_A) and _has(&"attack", KEY_J), "站长：A 移动 / J 普攻")
	_expect(_has(&"frenzy", KEY_Y) and _has(&"cross", KEY_L), "站长：Y 暴走 / L 十字斩")

	# 切到 DNF
	km.toggle()
	_expect(km.is_dnf, "切换后进入 DNF 键位")
	_expect(_has(&"move_left", KEY_LEFT) and not _has(&"move_left", KEY_A), "DNF：方向键移动，A 不再是移动")
	_expect(_has(&"attack", KEY_X) and not _has(&"attack", KEY_J), "DNF：X 普攻，J 不再是普攻")
	_expect(_has(&"leap", KEY_SPACE) and not _has(&"leap", KEY_C), "DNF：空格跳跃，C 确认搓招")
	_expect(_has(&"rise", KEY_Z) and _has(&"focus", KEY_Q), "DNF：Z 上挑 / Q 血狂")
	_expect(_has(&"eruption", KEY_A) and _has(&"slam", KEY_S), "DNF：A 怒气爆发 / S 崩山击")
	_expect(_has(&"cross", KEY_D) and _has(&"frenzy", KEY_W), "DNF：D 十字斩 / W 暴走")
	_expect(_has(&"soul_hand", KEY_F) and _has(&"soul_grasp", KEY_E) and _has(&"earth_crush", KEY_R), "DNF：F 噬魂之手 / E 封魔斩 / R 裂地")
	_expect(_codes(&"move_left").size() == 1, "切换后每个动作只保留一套绑定（无残留）")

	# 1/2/4/5/6/7 六个新技能保持站长键位，不参与切换
	_expect(_has(&"overhead", KEY_1) and _has(&"scoop", KEY_2), "DNF：下斩1 / 捞斩2 保持站长键位")
	_expect(_has(&"ghost_slash", KEY_4) and _has(&"earth_wave", KEY_5), "DNF：鬼斩4 / 地裂5 保持站长键位")
	_expect(_has(&"moon_slash", KEY_6) and _has(&"draw_slash", KEY_7), "DNF：月光6 / 拔刀7 保持站长键位")

	# HUD 技能角标键位标签跟随切换
	_expect(km.key_label(&"attack","J") == "X", "角标：普攻 J→X")
	_expect(km.key_label(&"frenzy","Y") == "W", "角标：暴走 Y→W")
	_expect(km.key_label(&"eruption","U") == "A", "角标：怒气爆发 U→A")
	_expect(km.key_label(&"cross","L") == "D", "角标：十字斩 L→D")
	_expect(km.key_label(&"overhead","1") == "1", "角标：下斩1 不变")
	_expect(km.key_label(&"ghost_slash","4") == "4", "角标：鬼斩4 不变")

	# 切回站长，必须精确还原到启动快照
	km.toggle()
	_expect(not km.is_dnf, "再次切换回到站长键位")
	_expect(_has(&"move_left", KEY_A) and _has(&"attack", KEY_J), "还原：A 移动 / J 普攻")
	_expect(_has(&"frenzy", KEY_Y) and _has(&"cross", KEY_L), "还原：Y 暴走 / L 十字斩")
	_expect(_codes(&"leap") == leap_at_start, "还原：跳跃键精确还原到启动快照（空格或C，随 project.godot）")
	_expect(km.key_label(&"attack","J") == "J" and km.key_label(&"cross","L") == "L", "角标还原：普攻 J / 十字斩 L")

	# 真实 F2 按键路径（注入物理键码，走 autoload 的 _input）
	_tap(KEY_F2)
	await process_frame
	_expect(km.is_dnf, "按 F2 触发切换到 DNF")
	_tap(KEY_F2)
	await process_frame
	_expect(not km.is_dnf, "再按 F2 切回站长")

	print("[KEYMAP] failures=%d" % failures)
	quit(1 if failures > 0 else 0)
