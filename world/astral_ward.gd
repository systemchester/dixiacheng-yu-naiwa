extends "res://world/dungeon_cover.gd"

const FONT := preload("res://arena/ui_font.tres")
const RADIUS := Vector2(140,49)
const DURABILITY := 36
const LIGHT := Color("#c6c1ff")
const RUNE := Color("#9387ef")
var powered := true
var age := 0.0
var circle := Node2D.new()

func _ready() -> void:
	hp = DURABILITY
	super._ready()
	circle.z_index = -4
	add_child(circle)
	circle.draw.connect(_draw_circle)
	broken.connect(disarm)
	set_process(true)

func protects(feet: Vector2, height: float) -> bool:
	return powered and hp > 0 and height < 42 and not is_queued_for_deletion() and ((feet-global_position)/RADIUS).length_squared() <= 1.0

func disarm() -> void:
	powered = false
	circle.hide()
	set_process(hp <= 0)
	queue_redraw()

func strike(amount: int, direction: int = 0) -> void:
	if powered and amount > 0:
		super.strike(amount,direction)

func _process(delta: float) -> void:
	if hp <= 0:
		circle.hide()
		super._process(delta)
		return
	age = fmod(age+delta,TAU)
	splinters = maxf(0.0,splinters-delta)
	queue_redraw()

func _draw_circle() -> void:
	circle.draw_set_transform(Vector2.ZERO,0,Vector2(1,RADIUS.y/RADIUS.x))
	circle.draw_circle(Vector2.ZERO,RADIUS.x,Color("#846dec24"))
	circle.draw_arc(Vector2.ZERO,RADIUS.x,0,TAU,80,Color("#b7adf9af"),2,true)
	circle.draw_dashed_line(Vector2(-22,0),Vector2(22,0),Color("#d2bfff"),2,5)
	for i in 8:
		var direction := Vector2.from_angle(i*TAU/8)
		var at := direction*(RADIUS.x-6)
		var tangent := direction.orthogonal()*4
		circle.draw_colored_polygon(PackedVector2Array([at+direction*5,at+tangent,at-direction*5,at-tangent]),LIGHT)

func _draw() -> void:
	if hp <= 0:
		var t := clampf(1.0-splinters/0.22,0,1)
		for i in 8:
			var dir := Vector2.from_angle(i*TAU/8.0)
			var tip := Vector2(0,-36)+dir*(5+38*t)+Vector2.DOWN*16*t*t
			draw_line(tip-dir*8,tip,Color(LIGHT,1-t),3,true)
		return
	var dark := Color("#353241")
	var lift := sin(age*2)*2.0 if powered else 0.0
	draw_texture_rect(preload("res://art/field_props/ward.webp"),Rect2(-26,-60+lift,52,63),false,Color.WHITE if powered else Color("#878090"))
	if powered:
		draw_string_outline(FONT,Vector2(-42,-69),"护阵星晶",HORIZONTAL_ALIGNMENT_CENTER,84,13,4,dark)
		draw_string(FONT,Vector2(-42,-69),"护阵星晶",HORIZONTAL_ALIGNMENT_CENTER,84,13,LIGHT)
		draw_rect(Rect2(-20,-65,40,4),dark)
		draw_rect(Rect2(-19,-64,38*hp/float(DURABILITY),2),LIGHT)
