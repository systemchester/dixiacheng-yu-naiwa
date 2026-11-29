extends Node

const LESSONS := [
	{"title":"跑攻追刺","actions":[&"quick_pair",&"dash_thrust",&"rise"],
		"hints":["对准木桩，疾跑按 J 斩中","再点 J，让突刺命中","点 Z，把木桩挑空"]},
	{"title":"挑空抛投","actions":[&"rise",&"soul_hand",&"soul_hand"],
		"hints":["靠近木桩，按 Z 挑空","按住 F，抓稳浮空木桩","松开 F，抛出木桩"]},
	{"title":"空中追斩","actions":[&"rise",&"jump",&"air_cut",&"air_cut"],
		"hints":["按 Z 挑空木桩","立即按 空格 追跳","空中点 J，斩中木桩","再点 J 追斩；越过木桩后按反方向 + J"]},
	{"title":"拔刀接抓","actions":[&"draw_slash",&"rise",&"wave_grab",&"wave_grab"],
		"hints":["贴近木桩，按 7 横斩","刀光命中时点 Z 上挑","按住 H 点 Z，接住木桩","点 A 或 D 选方向，等波轮抛出"]},
	{"title":"三刀低空追击","actions":[&"slash_1",&"slash_2",&"slash_3",&"jump",&"air_cut"],
		"hints":["贴近木桩，点 J 出第一刀","再点 J，让第二刀命中","点 J，用第三刀挑空","按 空格 低跳追击","立即点 J，空斩命中木桩"]},
	{"title":"满月反抛","actions":[&"moon_slash",&"full_moon",&"wave_grab",&"wave_grab"],"reverse_throw":true,
		"hints":["贴近木桩，点 6，回挑时再点 6","再点 6，让满月斩挑空","按住 H 点 Z，接住浮空木桩","点 %s，把木桩抛向身后"]},
	{"title":"捞斩砸地","actions":[&"basic_hit",&"scoop",&"overhead"],
		"hints":["贴近木桩，点 J 命中","点 2，用捞斩挑空木桩","趁浮空点 1，把木桩劈回地面"]},
	{"title":"捞斩接抓","actions":[&"basic_hit",&"scoop",&"soul_hand",&"soul_hand"],
		"hints":["贴近木桩，点 J 命中","点 2 挑起木桩","立即按住 F，抓稳木桩","松开 F，抛出木桩"]},
	{"title":"怒气追斩","actions":[&"basic_hit",&"eruption",&"jump",&"air_cut"],
		"hints":["贴近木桩，点 J 命中","点 U，等最后一段挑空","点 空格 追跳","空中点 J，斩中木桩"]},
	{"title":"聚敌反抛","actions":[&"soul_grasp",&"soul_grasp",&"wave_grab",&"wave_grab"],"reverse_throw":true,
		"hints":["朝向木桩按住 E，把它吸到身前","松 E，让终结斩命中","按住 H 点 Z，抓住木桩","点 %s，把木桩抛向身后"]},
]
@onready var player = $"../Actors/Player"
@onready var dummy = $"../Actors/Dummy"
@onready var hud = $"../Interface/HUD"
var lesson := -1
var step := 0
var wait_for_start := true
var saved_attack_clock := 0.0
var free_armor := false
var waiting_for_next_cut := false
var previous_action: StringName
var grip_facing := 1

func _ready() -> void:
	previous_action = player.action
	player.action_changed.connect(_action_changed)
	dummy.driven_landing.connect(_on_driven_landing)
	set_physics_process(false)

func _unhandled_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo or event.physical_keycode not in [KEY_F6,KEY_F7]: return
	if Journey.changing or hud.help_open: return
	get_viewport().set_input_as_handled()
	if event.physical_keycode == KEY_F7:
		if lesson < 0:
			free_armor = not free_armor
			_restore_free_dummy()
		return
	if lesson < 0:
		saved_attack_clock = dummy.attack_clock
		dummy.attack_clock = INF
		dummy.training_armor = false
		dummy.attack_sway_enabled = true
		if dummy.telegraph > 0: dummy._cancel_telegraph()
	lesson += -1 if event.shift_pressed else 1
	if lesson < -1: lesson = LESSONS.size()-1
	if lesson == LESSONS.size(): lesson = -1
	step = 0
	wait_for_start = true
	if lesson < 0:
		dummy.attack_clock = saved_attack_clock
		_restore_free_dummy()
	else:
		_show_prompt()
	set_physics_process(lesson >= 0)

func _restore_free_dummy() -> void:
	dummy.training_armor = free_armor
	dummy.attack_sway_enabled = not free_armor
	hud.objective = "霸体木桩　·　P 反击，招架轻击后可抓取" if free_armor else ""

func _show_prompt(feedback := "") -> void:
	var drill: Dictionary = LESSONS[lesson]
	if step == drill.actions.size():
		hud.objective = "%s完成　·　再练一次，或按 F6 换招" % drill.title
	else:
		var hint: String = drill.hints[step]
		if drill.get("reverse_throw",false) and step == drill.actions.size()-1:
			hint = hint % ("A" if grip_facing > 0 else "D")
		if not feedback.is_empty(): hint = feedback + " · " + hint
		hud.objective = "%s　%d/%d　%s" % [drill.title,step+1,drill.actions.size(),hint]

func _matches(action: StringName, expected: StringName) -> bool:
	if expected == &"basic_hit": return action in [&"slash_1",&"dual_1"]
	return expected == action

func _action_changed(action: StringName) -> void:
	waiting_for_next_cut = false
	var previous := previous_action
	previous_action = action
	if lesson < 0: return
	var actions: Array = LESSONS[lesson].actions
	if _matches(action,actions[0]):
		wait_for_start = false
		step = 0
		_show_prompt()
	elif not wait_for_start and step < actions.size() and not _matches(action,actions[step]):
		var feedback := "连段中断"
		if _matches(previous,actions[step]):
			feedback = "未命中"
			match previous:
				&"scoop": feedback = "捞斩未挑起"
				&"overhead": feedback = "下斩未砸落木桩"
				&"eruption": feedback = "末段未挑起"
				&"soul_hand": feedback = "未抓稳或未抛出"
		elif action in [&"idle",&"run"]: feedback = "收招前接下一招"
		_retry(feedback)

func _retry(feedback: String) -> void:
	wait_for_start = true
	step = 0
	_show_prompt(feedback)

func _physics_process(_delta: float) -> void:
	var actions: Array = LESSONS[lesson].actions
	if wait_for_start or step >= actions.size() or not _matches(player.action,actions[step]): return
	if waiting_for_next_cut:
		if player.air_contact: return
		waiting_for_next_cut = false
	match player.action:
		&"quick_pair",&"dash_thrust",&"draw_slash",&"slash_1",&"dual_1",&"slash_2":
			if not player.cut_connected: return
		&"rise",&"air_cut",&"air_return",&"slash_3",&"moon_slash",&"full_moon",&"scoop",&"eruption":
			if not player.air_contact or not dummy.airborne: return
		&"jump":
			if player.elevation <= 0 or not dummy.airborne: return
		&"soul_grasp":
			if step == 0:
				var feet: Vector2 = dummy.global_position+Vector2(dummy.pull_x,0)
				if not dummy.pull_active or feet.distance_to(player.global_position)>player.SOUL_GRASP_HOLD_GAP+8: return
			elif not player.cut_connected: return
		&"soul_hand":
			if step == 0 or actions[step-1] != &"soul_hand":
				if player.absorb_target != dummy or not dummy.pull_active: return
			elif not player.throw_released or dummy.pull_active or is_zero_approx(dummy.spit_speed):
				return
		&"wave_grab":
			if step == 0 or actions[step-1] != &"wave_grab":
				if player.wave_victim != dummy or not dummy.pull_active: return
				grip_facing = player.facing
			elif not player.throw_released or dummy.pull_active or is_zero_approx(dummy.spit_speed):
				return
			elif LESSONS[lesson].get("reverse_throw",false) and signf(dummy.spit_speed) == grip_facing:
				_retry("这次向前抛了")
				return
		_: return
	step += 1
	waiting_for_next_cut = player.action == &"air_cut" and step < actions.size() and actions[step] == &"air_cut"
	_show_prompt()

func _on_driven_landing(_at: Vector2) -> void:
	if lesson < 0 or wait_for_start or player.action != &"overhead": return
	var actions: Array = LESSONS[lesson].actions
	if step < actions.size() and actions[step] == &"overhead":
		step += 1
		_show_prompt()
