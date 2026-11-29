extends "res://world/dungeon_cover.gd"

const RADIUS := Vector2(65,31)
const DURATION := 2.8
const LILAC := Color("#dcbbff")
var mist_left := 0.0

func _ready() -> void:
	super._ready()
	set_physics_process(false)

func strike(amount: int, _direction := 0) -> void:
	if amount <= 0 or hp <= 0 or is_queued_for_deletion(): return
	hp = 0
	remove_from_group("dungeon_cover")
	set_deferred("collision_layer",0)
	mist_left = DURATION
	broken.emit()
	set_physics_process(true)
	queue_redraw()

func obscures(start: Vector2, end: Vector2) -> bool:
	if mist_left<=0 or is_queued_for_deletion(): return false
	var a := (start-global_position)/RADIUS
	var b := (end-global_position)/RADIUS
	if a.length_squared()<=1 or b.length_squared()<=1: return true
	if a.is_equal_approx(b): return false
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b).length_squared()<=1

func _physics_process(delta: float) -> void:
	mist_left = maxf(0,mist_left-delta)
	if mist_left<=0: queue_free()
	queue_redraw()

func _draw() -> void:
	if hp>0:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,0.34))
		draw_circle(Vector2.ZERO,26,Color("#2b233b8a"))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(preload("res://art/field_props/mushroom.webp"),Rect2(-26,-39,52,41),false)
		return
	var age := DURATION-mist_left
	var opacity := clampf(mist_left/0.48,0,1)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,RADIUS.y/RADIUS.x))
	draw_circle(Vector2.ZERO,RADIUS.x,Color(0.49,0.33,0.68,opacity*0.20))
	draw_arc(Vector2.ZERO,RADIUS.x,0,TAU,52,Color(LILAC,opacity*0.62),1.5,true)
	draw_set_transform(Vector2.ZERO)
	for i in 13:
		var turn := 2.4*i+age*0.27
		var spread := sqrt((i+0.5)/13.0)*clampf(0.4+age*4,0,1)
		var foot := Vector2(cos(turn)*RADIUS.x,sin(turn)*RADIUS.y)*spread
		var phase := fposmod(age*0.8+i*0.31,1)
		var puff := foot+Vector2(0,-12-23*phase)
		draw_circle(puff,12+i%6,Color(0.76,0.62,0.91,0.25*opacity),true,-1,true)
		if i%3==0:
			draw_arc(puff,12+i%6,PI*1.1,PI*1.8,12,Color(LILAC,0.35*opacity),1.2,true)
		draw_circle(puff+Vector2(2,-7),1.6,Color(LILAC,0.85*opacity))
