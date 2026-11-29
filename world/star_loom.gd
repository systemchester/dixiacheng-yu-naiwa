extends Node2D

signal crossed
signal finished(shattered: bool, at: Vector2)
const Combat := preload("res://actors/combat.gd")
const SPAN := 98.0
const SWEEP := 0.93
const HEIGHT := 46.0
const SILVER := Color("#c5faff")
const VIOLET := Color("#be95ff")
var hero: CharacterBody2D
var from_y := 0.0
var to_y := 0.0
var progress := 0.0
var sweeping := false
var touched := false
var hum := AudioStreamPlayer2D.new()

func _ready() -> void:
	z_index = -2
	add_to_group("star_looms")
	hum.stream = preload("res://art/sfx/caster_windup.wav")
	hum.pitch_scale = 1.30
	hum.volume_db = -11
	add_child(hum)
	if hero.ha_enabled: hum.play()
	set_physics_process(false)

func choose_center(feet: Vector2, bounds: Rect2, covers: Array) -> Vector2:
	for shift in [0,-26,26,-54,54]:
		var center := Vector2(clampf(feet.x+shift,bounds.position.x+SPAN+12,bounds.end.x-SPAN-12),feet.y)
		var clear := true
		for side in [-1,1]:
			var tip := center+Vector2(side*SPAN,0)
			for cover in covers:
				var gap: Vector2 = (tip-cover.position).abs()
				if gap.x < cover.HALF.x+12 and gap.y < cover.HALF.y+9: clear = false
		if clear:
			var direction := 1 if feet.y >= bounds.get_center().y else -1
			from_y = clampf(center.y-direction*51,bounds.position.y,bounds.end.y)-center.y
			to_y = clampf(center.y+direction*51,bounds.position.y,bounds.end.y)-center.y
			return center
	return Vector2.INF

func release() -> void:
	sweeping = true
	if hero.ha_enabled:
		hum.stream = preload("res://art/sfx/mirror_ray.wav")
		hum.pitch_scale = 0.86
		hum.play()
	set_physics_process(true)
	queue_redraw()

func cut(origin: Vector2, facing: int, reach: float, depth: float, elevation: float, covers: Array) -> void:
	if is_queued_for_deletion() or elevation > 72: return
	for side in [-1,1]:
		var crystal := global_position+Vector2(side*SPAN,0)
		var gap := crystal-origin
		if absf(gap.y)>depth or absf(gap.x)>reach+9 or (facing!=0 and gap.x*facing < -9): continue
		if Combat.blocked(covers,origin,crystal): continue
		finished.emit(true,crystal)
		return

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or Journey.changing: return
	var previous := lerpf(from_y,to_y,progress)
	progress = minf(1,progress+delta/SWEEP)
	var next := lerpf(from_y,to_y,progress)
	var feet := to_local(hero.global_position)
	if not touched and absf(feet.x)<=SPAN and hero.elevation<HEIGHT and feet.y>=minf(previous,next)-7 and feet.y<=maxf(previous,next)+7:
		touched = true
		crossed.emit()
	if progress >= 1: finished.emit(false,global_position)
	queue_redraw()

func _draw() -> void:
	var front := lerpf(from_y,to_y,progress)
	var advance := signf(to_y-from_y)
	var tint := SILVER if sweeping else VIOLET
	for side in [-1,1]:
		var x: float = side*SPAN
		draw_dashed_line(Vector2(x,from_y),Vector2(x,to_y),Color(VIOLET,0.68),1.6,5,true)
		var foot := Vector2(x,0)
		draw_line(foot-Vector2(0,27),Vector2(x,front),Color(VIOLET,0.58),1.4,true)
		draw_set_transform(foot,0,Vector2(1,0.38))
		draw_arc(Vector2.ZERO,15,0,TAU,24,VIOLET,2,true)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(preload("res://art/field_props/loom.webp"),Rect2(foot+Vector2(-12,-58),Vector2(24,58)),false)
	for x in [-50,0,50]:
		var at := Vector2(x,front+advance*9)
		draw_polyline(PackedVector2Array([at+Vector2(-4,-4*advance),at,at+Vector2(4,-4*advance)]),tint,1.6,true)
	var a := Vector2(-SPAN,front)
	var b := Vector2(SPAN,front)
	if sweeping:
		draw_line(a,b,Color("#aa83fa77"),14,true)
		draw_line(a,b,SILVER,3,true)
		for i in 9:
			var p := a.lerp(b,i/8.0)
			draw_line(p,p+Vector2(4,-7-4*sin(progress*20+i)),Color(VIOLET,0.85),1.6,true)
	else:
		draw_dashed_line(a,b,VIOLET,2,8,true)
