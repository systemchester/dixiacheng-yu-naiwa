extends "res://world/menu.gd"

const THRONE := preload("res://art/tower/molten_throne.webp")
const TOWN_BUTTON := Rect2(164,389,186,48)
const RESTART_BUTTON := Rect2(364,389,198,48)
const PRIMARY_BUTTON := Rect2(576,389,220,48)
const RESTART_ID := 30

func _draw() -> void:
	draw_texture_rect(THRONE if Journey.is_tower_boss_floor else TOWER_HALL,Rect2(0,0,960,540),false)
	draw_rect(Rect2(0,0,960,540),Color("#100f1b88"))
	draw_style_box(WINDOW,Rect2(128,60,704,420))
	_text(Vector2(169,113),"无尽之塔   /   挑战结算",20,GOLD)
	_text(Vector2(166,192),"突破 %d 层" % Journey.tower_cleared,54)
	_text(Vector2(171,239),"已到西门   ·   继续挑战可登上第 %d 层" % (Journey.tower_floor+1) if Journey.won else "倒在第 %d 层" % Journey.tower_floor,21,PALE)
	draw_line(Vector2(169,261),Vector2(785,261),Color("#8a7256"),1)
	_text(Vector2(171,301),"个人最高   %d 层" % Journey.tower_best,22,GOLD)
	_text(Vector2(171,342),"击败 %d 只     金币 +%d     用时 %s" % [Journey.kills,Journey.picked_gold,Journey.format_time(roundi(Journey.run_seconds*100))],19)
	_button(TOWN_BUTTON,"返回街区  Esc",false,hover == BACK_ID)
	if Journey.won: _button(RESTART_BUTTON,"从首层再战  R",false,hover == RESTART_ID)
	_button(PRIMARY_BUTTON,"继续挑战  J" if Journey.won else "从首层再战  J",true,hover == ENTER_ID)

func _primary_action() -> void:
	if Journey.won: Journey.advance_tower_floor()
	else: Journey.start_tower()

func _input(event: InputEvent) -> void:
	if Journey.changing: return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var point: Vector2 = make_input_local(event).position
		hover = -1
		if TOWN_BUTTON.has_point(point): hover = BACK_ID
		if Journey.won and RESTART_BUTTON.has_point(point): hover = RESTART_ID
		if PRIMARY_BUTTON.has_point(point): hover = ENTER_ID
		queue_redraw()
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if hover == BACK_ID: Journey.return_from_expedition()
			elif hover == RESTART_ID: Journey.start_tower()
			elif hover == ENTER_ID: _primary_action()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ui_cancel"): Journey.return_from_expedition()
		elif event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"): _primary_action()
		elif Journey.won and event.physical_keycode == KEY_R: Journey.start_tower()
