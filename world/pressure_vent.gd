extends Node2D

signal released
signal triggered_by_charge
const Evasion := preload("res://world/trap_evasion.gd")
enum State { READY, WARNING, BURST, COOLING, OFF }
const PLATE := Vector2(29,14)
const BURST_TIME := 0.42
const COOL_TIME := 3.0
const CLEARANCE := 55.0
const HISS := preload("res://art/sfx/valve_pressurize.wav")
const BLAST := preload("res://art/sfx/valve_release.wav")

var player: CharacterBody2D
var steam := false
var state := State.READY
var remaining := 0.0
var disarmed := false
var audio := AudioStreamPlayer2D.new()
var radius: Vector2:
	get: return Vector2(90,39) if steam else Vector2(72,31)
var warning_time: float:
	get: return 0.96 if steam else 0.74

func _ready() -> void:
	z_index = -4
	add_to_group("dungeon_pressure_plates")
	add_child(audio)

func _sound(clip: AudioStream, level: float) -> void:
	if player.ha_enabled:
		audio.stream = clip
		audio.volume_db = level
		audio.pitch_scale = 1.12 if steam else 0.86
		audio.play()

func contains_feet(point: Vector2, elevation: float) -> bool:
	return elevation < CLEARANCE and ((point-global_position)/radius).length_squared() <= 1.0

func warning_age() -> float:
	return warning_time-remaining

func quench() -> bool:
	if steam or disarmed or state != State.WARNING: return false
	remove_from_group(Evasion.WARNING_GROUP)
	audio.stop()
	state = State.COOLING
	remaining = COOL_TIME
	queue_redraw()
	return true

func _press() -> void:
	state = State.WARNING
	remaining = warning_time
	add_to_group(Evasion.WARNING_GROUP)
	_sound(HISS,-11.0)
	queue_redraw()

func press_from_charge(start: Vector2, finish: Vector2) -> void:
	if state != State.READY or is_queued_for_deletion() or Journey.changing or start == finish:
		return
	var a := (start-global_position)/PLATE
	var b := (finish-global_position)/PLATE
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b).length_squared() <= 1.0:
		_press()
		triggered_by_charge.emit()

func disarm() -> void:
	disarmed = true
	if is_in_group(Evasion.WARNING_GROUP):
		remove_from_group(Evasion.WARNING_GROUP)
	if state != State.BURST:
		audio.stop()
		state = State.OFF
		set_physics_process(false)
		queue_redraw()

func _physics_process(delta: float) -> void:
	if Journey.changing or not is_instance_valid(player) or is_queued_for_deletion():
		return
	var pressed: bool = player.elevation <= 6 and ((player.global_position-global_position)/PLATE).length_squared() <= 1.0
	remaining = maxf(0.0,remaining-delta)
	match state:
		State.READY:
			if not pressed: return
			_press()
		State.WARNING:
			if remaining == 0:
				state = State.BURST
				remove_from_group(Evasion.WARNING_GROUP)
				remaining = BURST_TIME
				_sound(BLAST,-7.0)
				released.emit()
		State.BURST:
			if remaining == 0:
				if disarmed:
					state = State.OFF
					set_physics_process(false)
				else:
					state = State.COOLING
					remaining = COOL_TIME
		State.COOLING:
			if remaining > 0 or pressed: return
			state = State.READY
	queue_redraw()

func _draw() -> void:
	var ink := Color("#8de4ec") if steam else Color("#ffae51")
	var lit := state in [State.READY,State.WARNING,State.BURST]
	var metal := Color("#b8e7f3") if steam else Color("#ffdcb1")
	draw_texture_rect(preload("res://art/field_props/vent.webp"),Rect2(-30,-22,60,34),false,metal if lit else metal.darkened(0.4))
	if state not in [State.WARNING,State.BURST]: return
	var progress := 1.0 - remaining / (warning_time if state == State.WARNING else BURST_TIME)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,radius.y/radius.x))
	draw_circle(Vector2.ZERO,radius.x,Color(ink,(0.12+0.19*progress) if state == State.WARNING else 0.3*(1-progress)))
	draw_arc(Vector2.ZERO,radius.x,0,TAU,64,ink,2,true)
	if state == State.WARNING:
		draw_arc(Vector2.ZERO,lerpf(PLATE.x,radius.x,progress),0,TAU,64,Color(ink,0.8),3,true)
	draw_set_transform(Vector2.ZERO)
	if state == State.WARNING:
		for i in 3:
			var y := fmod(progress*31+i*8,23)
			var pos := Vector2(-10+i*10,-6-y)
			draw_line(pos,pos+Vector2(1,-5),Color(ink,0.66*(1-y/24)),2)
	else:
		_draw_plume(progress,ink)

func _draw_plume(progress: float, ink: Color) -> void:
	var envelope := minf(progress*8.0+0.2,1.0) * (1.0-progress)
	for i in 7:
		var foot := Vector2((i-3)*7, sin(i*2.5)*4)
		var height := (59+24*cos(i*2.1))*envelope
		var tip := foot + Vector2((i-3)*6*progress,-height)
		var alpha := 0.88*(1-progress)
		if steam:
			for j in 4:
				var t := float(j+1)/4
				var curl := foot.lerp(tip,t) + Vector2(sin(i+j+progress*6)*3,0)
				draw_circle(curl,(4.0+5*t)*envelope+1,Color(ink.lerp(Color.WHITE,t*0.7),alpha*0.7))
		else:
			draw_colored_polygon(PackedVector2Array([foot+Vector2(-6,0),tip,foot+Vector2(7,0)]),Color(ink,alpha))
			draw_line(foot,foot.lerp(tip,0.58),Color(Color("#ffedb6"),alpha),3)
