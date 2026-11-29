extends Node2D
## 靠近按 J 开始对话。语音播完自动换句，也可以按 J 提前切换。

const FONT = preload("res://arena/ui_font.tres")
const INK := Color("#1e2330f0")
const BORDER := Color("#746252")
const GOLD := Color("#efbd7d")
const TEXT := Color("#f2e9dc")

# 靠近判定矩形（相对 NPC 根节点）；脚底在 y=0，待机时角色约 117px 高。
const NEAR_X := 96.0
const NEAR_Y := 66.0
# 名牌 / 气泡文字基线相对根节点高度（世界 y≈300，故气泡顶端仍在屏内）。
const TAG_Y := -131.0
const BUBBLE_Y := -171.0

@export var idle_frames: SpriteFrames
@export var display_name: String
@export var label_lift := 0.0
@export var dialogue: PackedStringArray
@export var voices: Array[AudioStream]
@export var spoken_lines: Dictionary[String,AudioStream] = {}

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var voice: AudioStreamPlayer = get_node_or_null("Voice")
var player: Node2D = null
var nearby := false
var talking := false
var line_index := 0
var errand_reply := ""

func _enter_tree() -> void:
	if idle_frames:
		$Sprite.sprite_frames = idle_frames

func _ready() -> void:
	add_to_group(&"town_speakers")
	player = get_parent().get_node_or_null("Player") as Node2D
	if voice:
		voice.finished.connect(_on_voice_finished)
	sprite.play("idle")
	queue_redraw()

func _player_near() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var delta_pos := player.global_position - global_position
	if absf(delta_pos.x) > NEAR_X or absf(delta_pos.y) > NEAR_Y:
		return false
	if talking: return true
	var distance := delta_pos.length_squared()
	for other in get_tree().get_nodes_in_group(&"town_speakers"):
		if other == self or other.get_parent() != get_parent(): continue
		var gap: Vector2 = player.global_position - other.global_position
		if absf(gap.x) > NEAR_X or absf(gap.y) > NEAR_Y: continue
		var other_distance := gap.length_squared()
		if other.talking or other_distance < distance: return false
		if other_distance == distance and other.get_index() < get_index(): return false
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if Journey.changing or get_tree().paused: return
	if event is InputEventKey and event.pressed and (event.keycode in [KEY_ENTER, KEY_KP_ENTER] or event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]):
		if TownQuests.PEOPLE.has(String(name)) and _player_near():
			var journal := get_tree().get_first_node_in_group(&"town_quest_journal")
			if journal:
				if talking: _end_dialogue()
				journal.open_for(String(name))
				get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("attack"):
		return
	if dialogue.is_empty() or not _player_near():
		return
	get_viewport().set_input_as_handled()
	if talking:
		_advance_dialogue()
	else:
		talking = true
		errand_reply = ""
		if TownQuests.record_event("talk:" + String(name)):
			errand_reply = TownQuests.REPLIES.get(String(name),"")
		_play_line(0)

func _play_line(index: int) -> void:
	line_index = index
	if voice:
		voice.stop()
		voice.stream = spoken_lines.get(_line_text())
		if voice.stream == null and index < voices.size():
			voice.stream = voices[index]
		if voice.stream:
			voice.play()
	queue_redraw()

func _line_text() -> String:
	return errand_reply if line_index == 0 and not errand_reply.is_empty() else dialogue[line_index]

func _on_voice_finished() -> void:
	_advance_dialogue()

func _advance_dialogue() -> void:
	if not talking:
		return
	if not _player_near() or line_index + 1 >= dialogue.size():
		_end_dialogue()
	else:
		_play_line(line_index + 1)

func _end_dialogue() -> void:
	if voice:
		voice.stop()
	talking = false
	line_index = 0
	queue_redraw()

func _process(_delta: float) -> void:
	var near_now := _player_near()
	if nearby != near_now:
		nearby = near_now
		queue_redraw()
	if talking and not near_now:
		_end_dialogue()

func _draw() -> void:
	draw_set_transform(Vector2.UP * label_lift)
	# 名字牌（常驻）
	var caption := display_name + ("  [J]" if nearby and not talking else "")
	if nearby and TownQuests.PEOPLE.has(String(name)):
		caption += "  Enter 委托"
	var name_w := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var name_box := Rect2(-name_w * 0.5 - 12, TAG_Y - 18, name_w + 24, 26)
	draw_rect(name_box, INK)
	draw_rect(name_box, BORDER, false, 2.0)
	draw_string(FONT, Vector2(-name_w * 0.5, TAG_Y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, TEXT)

	if not talking:
		return
	# 对话气泡（当前一句）
	var text := _line_text()
	var tw := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var bw := maxf(tw + 32.0, 108.0)
	var visible_local := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var box_left := clampf(-bw * 0.5, visible_local.position.x+5, visible_local.end.x-bw-5)
	var box := Rect2(box_left, BUBBLE_Y - 34, bw, 44)
	draw_rect(box, INK)
	draw_rect(box, GOLD, false, 2.0)
	# 指向名字牌的小尖角
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, box.end.y), Vector2(8, box.end.y), Vector2(0, box.end.y + 11),
	]), INK)
	draw_line(Vector2(-8, box.end.y), Vector2(0, box.end.y + 11), GOLD, 2.0)
	draw_line(Vector2(8, box.end.y), Vector2(0, box.end.y + 11), GOLD, 2.0)
	draw_string(FONT, Vector2(box.get_center().x-tw*0.5, BUBBLE_Y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TEXT)
