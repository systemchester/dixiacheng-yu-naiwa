extends Node2D

const HALF := Vector2(30,13)
const FOAM := Color("#b0f7eb")
var splash := 0.0
var water_floor := Rect2()

func _ready() -> void:
	z_index = -3
	set_physics_process(false)

func flush() -> void:
	splash = 0.44
	set_physics_process(true)
	queue_redraw()

func _physics_process(delta: float) -> void:
	splash = maxf(0,splash-delta)
	set_physics_process(splash>0)
	queue_redraw()

func _draw() -> void:
	# Pools sit on the traversable floor, beneath both the hunters and the grate.
	for i in 11:
		var center := water_floor.position+water_floor.size*Vector2((i+0.5)/11.0,0.50+0.29*sin(i*2.2))
		var radius := Vector2(32+14*(i%4),6+3*(i%3))
		draw_texture_rect(preload("res://art/field_props/puddle.webp"),Rect2(center-radius,radius*2),false,Color(0.78,0.94,1,0.45))
	draw_texture_rect(preload("res://art/field_props/grate.webp"),Rect2(-35,-14,70,26),false)
	if splash <= 0: return
	var t := 1-splash/0.44
	for i in 13:
		var side := sin(i*2.4)
		var at := Vector2(side*(14+24*t),cos(i*2.4)*7-43*sin(t*PI)*(0.55+0.45*absf(side)))
		draw_line(at,at+Vector2(side*3,6),Color(FOAM,1-t),2,true)
