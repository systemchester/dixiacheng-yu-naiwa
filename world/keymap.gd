extends Node
## 全局键位方案切换（F2）。
## 默认 = 站长键位（project.godot 里那套），按 F2 切到 DNF 原生键位，再按切回。
## 不持久化：每次启动都回到站长键位。
##
## 玩家脚本一行都不用改——它们全走 Input.is_action_* / event.is_action_*，
## 这里只重绑底层的 InputMap 动作映射。
##
## 【换表只改这里】DNF_BINDINGS：action -> 物理键码数组。
## 用户给定自定义映射表后，只替换本字典的内容，下面的逻辑一行不用动。
## 基线来自原始工程 DNF_Fighter 的 DNF 原生键位（方向键移动 / QWERTY+ASDFG 技能 / Z X C）。

signal scheme_changed(is_dnf: bool)

const DNF_BINDINGS: Dictionary = {
	&"move_left":   [KEY_LEFT],
	&"move_right":  [KEY_RIGHT],
	&"move_up":     [KEY_UP],
	&"move_down":   [KEY_DOWN],
	&"attack":      [KEY_X],   # 普攻 X（站长是 J）
	&"leap":        [KEY_SPACE],   # 两套方案均用空格跳跃
	&"rise":        [KEY_Z],   # 上挑 Z（与站长一致）
	&"focus":       [KEY_Q],   # 血之狂暴（与站长一致）
	&"frenzy":      [KEY_W],   # 暴走（站长是 Y）
	&"eruption":    [KEY_A],   # 怒气爆发（站长是 U）
	&"slam":        [KEY_S],   # 崩山击（站长是 I）
	&"cross":       [KEY_D],   # 十字斩（站长是 L）
	&"soul_hand":   [KEY_F],   # 噬魂之手（与站长一致）
	&"soul_grasp":  [KEY_E],   # 噬魂封魔斩（与站长一致）
	&"earth_crush": [KEY_R],   # 崩山裂地（与站长一致）
	&"awaken":      [KEY_T],   # 觉醒（与站长一致）
	&"awaken2":     [KEY_8],   # 二次觉醒（站长是 8；2026-11-24 用户拍板）
	# 下斩1 / 捞斩2 / 鬼斩4 / 地裂5 / 月光6 / 拔刀7：用户拍板保持站长键位，不参与切换。
}

var is_dnf: bool = false
var _station_events: Dictionary = {}
var _hint_keys := {}
var _hint_tokens := RegEx.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 启动快照：记下 project.godot 里站长键位的原始事件，切回时用它精确还原。
	_hint_tokens.compile("(?<![A-Za-z0-9])(?:WASD|[A-Z])(?![A-Za-z0-9])")
	_hint_keys["WASD"] = "方向键"
	for action in DNF_BINDINGS:
		_station_events[action] = InputMap.action_get_events(action).duplicate()
		for event in _station_events[action]:
			if event is InputEventKey:
				_hint_keys[_keycap(event.physical_keycode)] = _keycap(DNF_BINDINGS[action][0])
				break

func hint_text(station: String) -> String:
	if not is_dnf: return station
	var result := station
	var tokens := _hint_tokens.search_all(station)
	tokens.reverse()
	for token in tokens:
		var cap := token.get_string()
		if _hint_keys.has(cap):
			result = result.substr(0,token.get_start()) + str(_hint_keys[cap]) + result.substr(token.get_end())
	return result

func _input(event: InputEvent) -> void:
	# F2 用物理键码直接判断，不进 InputMap，因此切换本身不会被重绑影响。
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	is_dnf = not is_dnf
	for action in DNF_BINDINGS:
		InputMap.action_erase_events(action)
		if is_dnf:
			for code in DNF_BINDINGS[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = code
				InputMap.action_add_event(action, ev)
		else:
			for ev in _station_events[action]:
				InputMap.action_add_event(action, ev)
	scheme_changed.emit(is_dnf)

func hint() -> String:
	## 底栏显示用的当前方案名。
	return "DNF键位" if is_dnf else "站长键位"

func key_label(action: StringName, station_label: String) -> String:
	## HUD 技能角标用：DNF 模式返回该动作在 DNF_BINDINGS 里的键帽文字，
	## 否则返回 station_label（SLOTS 里写死的站长键帽）。
	## 不在 DNF_BINDINGS 里的动作（1/2/4/5/6/7 等）原样返回，保持站长键位。
	if not is_dnf or not DNF_BINDINGS.has(action):
		return station_label
	var codes: Array = DNF_BINDINGS[action]
	if codes.is_empty():
		return station_label
	return _keycap(codes[0])

const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const DIGITS := "0123456789"

static func _keycap(code: int) -> String:
	## 物理键码 -> 键帽文字。覆盖 DNF_BINDINGS 用到的全部键。
	if code >= KEY_A and code <= KEY_Z:
		return LETTERS[code - KEY_A]
	if code >= KEY_0 and code <= KEY_9:
		return DIGITS[code - KEY_0]
	match code:
		KEY_LEFT:  return "←"
		KEY_RIGHT: return "→"
		KEY_UP:    return "↑"
		KEY_DOWN:  return "↓"
		KEY_SPACE: return "空格"
	return "?"
