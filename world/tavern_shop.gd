extends Control

const FONT := preload("res://arena/ui_font.tres")
const FRAME := preload("res://art/ui/iron/window.tres")
const BUTTON := preload("res://art/ui/enter_normal.png")
const HOVER := preload("res://art/ui/enter_hover.png")
const GOLD := Color("#f1d29b")
const LIGHT := Color("#f3e9db")
const MUTED := Color("#b8adb1")
const BUY := Rect2(472,311,134,34)
const LEAVE := Rect2(615,311,78,34)
const COUNTER := Rect2(240,299,458,72)
@onready var player = $"../../Actors/Player"
@onready var bartender: AnimatedSprite2D = $"../../Actors/BehindCounter/Sosia"
var opened := false
var near := false
var note := ""
var clicked := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	var at_counter: bool = COUNTER.has_point(player.position) and player.elevation <= 8
	if at_counter != near:
		near = at_counter
		queue_redraw()
	# Other town overlays own the screen while paused.
	if not opened:
		visible = not get_tree().paused

func _input(event: InputEvent) -> void:
	if Journey.changing:
		return
	if not opened:
		if not get_tree().paused and near and event.is_action_pressed("attack"):
			opened = true
			get_tree().paused = true
			note = "刚回来？带瓶药再上路吧。"
			get_viewport().set_input_as_handled()
			queue_redraw()
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		opened = false
		clicked = -1
		get_tree().paused = false
	elif event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
		_buy()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var button := _button_at(make_input_local(event).position)
		if event.pressed:
			clicked = button
		else:
			if clicked == button:
				if button == 0:
					_buy()
				elif button == 1:
					opened = false
					get_tree().paused = false
			clicked = -1
	queue_redraw()

func _buy() -> void:
	if Journey.gold < Journey.POTION_PRICE:
		note = "还差 %d 金币" % (Journey.POTION_PRICE-Journey.gold)
	elif Journey.buy_potion() == OK:
		note = "已放入背包"
		$Purchase.play()
	else:
		note = "存档失败，请重试"

func _button_at(point: Vector2) -> int:
	if BUY.has_point(point): return 0
	if LEAVE.has_point(point): return 1
	return -1

func _exit_tree() -> void:
	if opened:
		get_tree().paused = false

func _text(at: Vector2, value: String, height: int, tint: Color = LIGHT) -> void:
	draw_string_outline(FONT,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,3,Color("#211921"))
	draw_string(FONT,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,tint)

func _draw() -> void:
	if not opened:
		var caption := "索西雅  [J] 买药" if near else "索西雅"
		var w := FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var baseline := bartender.get_global_transform_with_canvas().origin + Vector2(-w/2,-141)
		draw_rect(Rect2(baseline-Vector2(10,17),Vector2(w+20,23)),Color("#231c1de0"))
		_text(baseline,caption,15,GOLD)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#100d1778"))
	draw_style_box(FRAME,Rect2(236,143,488,225))
	_text(Vector2(264,178),"月光酒馆 · 索西雅",23,GOLD)
	_text(Vector2(531,176),"持有金币   %d" % Journey.gold,16,GOLD)
	draw_line(Vector2(263,188),Vector2(695,188),Color("#756450"))
	draw_rect(Rect2(269,205,65,65),Color("#251d23"))
	draw_rect(Rect2(269,205,65,65),Color("#9d8158"),false,2)
	# A stoppered red flask, with separate glass, liquid and reflection.
	var glass := PackedVector2Array([Vector2(295,216),Vector2(307,216),Vector2(307,226),Vector2(318,237),Vector2(318,252),Vector2(311,258),Vector2(290,258),Vector2(284,251),Vector2(284,237),Vector2(295,226)])
	draw_colored_polygon(glass,Color("#b0aaad"))
	draw_colored_polygon(PackedVector2Array([Vector2(287,237),Vector2(315,237),Vector2(315,250),Vector2(309,255),Vector2(292,255),Vector2(287,250)]),Color("#ab3646"))
	draw_rect(Rect2(294,213,14,5),Color("#c39261"))
	draw_rect(Rect2(290,238,3,9),Color("#ffd2be"))
	_text(Vector2(352,226),"恢复药剂",22,LIGHT)
	_text(Vector2(352,251),"恢复 %d 点生命   ·   冷却 %d 秒" % [Journey.POTION_HEAL,int(Journey.POTION_COOLDOWN)],16,MUTED)
	_text(Vector2(352,277),"副本中按 3 使用",14,MUTED)
	_text(Vector2(545,277),"背包  ×%d" % Journey.potions,16,GOLD)
	draw_line(Vector2(263,292),Vector2(695,292),Color("#62504a"))
	_text(Vector2(266,334),note,15,GOLD)
	var over := _button_at(get_local_mouse_position())
	for i in 2:
		var rect := BUY if i == 0 else LEAVE
		draw_texture_rect(HOVER if over == i else BUTTON,rect,false)
		var text := "J 购买 · %d 金币" % Journey.POTION_PRICE if i == 0 else "离开"
		var offset := FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		_text(Vector2(rect.get_center().x-offset/2,rect.position.y+22),text,15,GOLD)
