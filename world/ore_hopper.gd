extends Node2D

signal unlatched
signal landed
enum State { LOADED, FALLING, EMPTY }
const Evasion := preload("res://world/trap_evasion.gd")
const WARNING := 0.85
const DAMAGE := 26
const BRASS := Color("#ffc77d")
const RADIUS := Vector2(59,27)
var radius := RADIUS
var trip: Vector2
var state := State.LOADED
var enabled := true
var tied_to_fence := false
var elapsed := 0.0

func _ready() -> void:
	z_index = -3
	set_physics_process(false)

func on_axle_moved(before: float, after: float) -> void:
	if not enabled or state != State.LOADED or before == after: return
	if minf(before,after) > trip.x or maxf(before,after) < trip.x: return
	release_latch()

func release_latch() -> void:
	if not enabled or state != State.LOADED: return
	state = State.FALLING
	add_to_group(Evasion.WARNING_GROUP)
	set_physics_process(true)
	unlatched.emit()
	queue_redraw()

func contains(feet: Vector2) -> bool:
	return ((feet-global_position)/RADIUS).length_squared() <= 1.0

func warning_age() -> float:
	return elapsed

func disarm(emptied := false) -> void:
	enabled = false
	if is_in_group(Evasion.WARNING_GROUP): remove_from_group(Evasion.WARNING_GROUP)
	if emptied or state == State.FALLING: state = State.EMPTY
	elapsed = WARNING+0.32
	set_physics_process(false)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if Journey.changing or is_queued_for_deletion(): return
	elapsed += delta
	if state == State.FALLING and elapsed >= WARNING:
		state = State.EMPTY
		remove_from_group(Evasion.WARNING_GROUP)
		landed.emit()
	if elapsed >= WARNING+0.32: set_physics_process(false)
	queue_redraw()

func _rock(at: Vector2, size: float) -> void:
	draw_texture_rect(preload("res://art/field_props/ore.webp"),Rect2(at-Vector2(size,size*0.8),Vector2(size*2,size*1.3)),false)

func _draw() -> void:
	var trigger := to_local(trip)
	var loaded := state == State.LOADED
	draw_polyline(PackedVector2Array([trigger,trigger+Vector2(0,-6),Vector2(-37,0),Vector2(-37,-83)]),Color("#574238"),2,true)
	if tied_to_fence:
		if loaded:
			draw_line(trigger,trigger+Vector2.UP*17,BRASS,3,true)
			draw_arc(trigger+Vector2.UP*17,5,0,TAU,16,BRASS,2,true)
	else:
		draw_texture_rect(preload("res://art/field_props/pedal.webp"),Rect2(trigger-Vector2(11,6),Vector2(22,12)),false)
	var blink := 0.5+0.5*cos(elapsed*30)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,RADIUS.y/RADIUS.x))
	if state == State.FALLING:
		draw_circle(Vector2.ZERO,RADIUS.x,Color(0.92,0.33,0.13,0.15+0.14*blink))
		draw_arc(Vector2.ZERO,RADIUS.x,0,TAU,52,BRASS,3,true)
		draw_arc(Vector2.ZERO,RADIUS.x*(1.0-elapsed/WARNING),0,TAU,48,Color("#fff0ad"),1.7,true)
	else:
		for i in 6:
			draw_arc(Vector2.ZERO,RADIUS.x,i*TAU/6,i*TAU/6+0.43,8,Color("#b3906488"),2,true)
	draw_set_transform(Vector2.ZERO)
	var hopper_art := preload("res://art/field_props/hopper.webp") if loaded else preload("res://art/field_props/empty_hopper.webp")
	draw_texture_rect(hopper_art,Rect2(-44,-120,88,118),false)
	if loaded:
		for i in 4: _rock(Vector2(-18+i*12,-86),7)
	if state == State.FALLING:
		var progress := clampf((elapsed-0.28)/(WARNING-0.28),0,1)
		for i in 8:
			var end := Vector2(sin(i*2.4)*sqrt(i/8.0)*50,cos(i*2.4)*sqrt(i/8.0)*19)
			var from := Vector2(sin(i*4.4)*12,-75-i%3*2)
			_rock(Vector2(lerpf(from.x,end.x,progress),lerpf(from.y,end.y,progress*progress)),4+i%4)
	elif state == State.EMPTY:
		for i in 8:
			_rock(Vector2(sin(i*2.4)*sqrt(i/8.0)*50,cos(i*2.4)*sqrt(i/8.0)*19),4+i%4)
		var dust := clampf((elapsed-WARNING)/0.32,0,1)
		if dust < 1:
			for i in 11:
				var at := Vector2.from_angle(i*TAU/11)*Vector2(51,18)*dust
				draw_circle(at-Vector2(0,10*dust),3+6*dust,Color(0.78,0.65,0.53,0.65*(1-dust)))
