extends Control

const FONT = preload("res://arena/ui_font.tres")
const RAIL = preload("res://art/ui/iron/rail.tres")
const HALL = preload("res://art/roster/hall.png")
const SELECT_RING = preload("res://art/ui/selection_ring.png")
const ENTER_NORMAL = preload("res://art/ui/enter_normal.png")
const ENTER_HOVER = preload("res://art/ui/enter_hover.png")
const NAMES := ["奶蛙剑士","霜弦游侠","余烬拳师","星灯术士"]
const STANDS := [145,368,592,815]
const FEET := 397
const ENTER := Rect2(731,480,193,43)
const GOLD := Color("#f3ce88")
const LIGHT := Color("#f2eadd")
var over_enter := false

func _input(event: InputEvent) -> void:
	if Journey.changing:
		return
	if event is InputEventMouseMotion:
		var over := ENTER.has_point(make_input_local(event).position)
		if over_enter != over:
			over_enter = over
			queue_redraw()
		return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed or not ENTER.has_point(make_input_local(event).position):
			return
	elif event is InputEventKey:
		if not event.pressed or event.echo or not (event.is_action_pressed("attack") or event.is_action_pressed("ui_accept")):
			return
	else:
		return
	get_viewport().set_input_as_handled()
	Journey.go(Journey.HOME)

func _label(at: Vector2, wording: String, px: int, ink: Color, width := -1.0) -> void:
	var alignment := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(FONT,at,wording,alignment,width,px,ink)

func _draw() -> void:
	draw_texture_rect(HALL,Rect2(0,0,960,540),false)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(960,0),Vector2(960,121),Vector2(0,121)]),
		PackedColorArray([Color("#0e1723eb"),Color("#0e172388"),Color.TRANSPARENT,Color.TRANSPARENT]))
	draw_style_box(RAIL,Rect2(26,22,206,54))
	draw_string_outline(FONT,Vector2(54,62),"角色选择",HORIZONTAL_ALIGNMENT_LEFT,-1,31,4,Color("#17202c"))
	_label(Vector2(54,62),"角色选择",31,LIGHT)
	for i in range(STANDS.size()):
		var x: int = STANDS[i]
		draw_set_transform(Vector2(x,FEET),0,Vector2(1,0.20))
		draw_circle(Vector2.ZERO,61,Color("#10152199"))
		draw_set_transform(Vector2.ZERO)
		if i == 0:
			draw_texture_rect(SELECT_RING,Rect2(x-85,FEET-16,170,32),false)
		draw_style_box(RAIL,Rect2(x-75,412,150,36))
		draw_rect(Rect2(x-75,446,150,2),GOLD if i == 0 else Color("#687786"))
		if i == 0:
			_label(Vector2(x-75,437),NAMES[i],18,GOLD,150)
		else:
			draw_arc(Vector2(x-50,428),4,PI,TAU,12,Color("#b8bac2"),2)
			draw_rect(Rect2(x-55,428,10,8),Color("#b8bac2"))
			_label(Vector2(x-40,437),NAMES[i],17,Color("#d7dbe0"),101)
	draw_style_box(RAIL,Rect2(0,467,960,73))
	draw_rect(Rect2(0,467,960,1),Color("#b49b75"))
	_label(Vector2(38,510),"已选  ·  " + NAMES[0],19,LIGHT)
	draw_texture_rect(ENTER_HOVER if over_enter else ENTER_NORMAL,ENTER,false)
	_label(ENTER.position+Vector2(0,28),"进入游戏   J / ↵",18,LIGHT if over_enter else GOLD,ENTER.size.x)
