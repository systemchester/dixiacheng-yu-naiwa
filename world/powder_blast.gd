extends Node2D

signal detonated
signal batted(contact: Vector2)
const Evasion := preload("res://world/trap_evasion.gd")
const Combat := preload("res://actors/combat.gd")
const AFTER := 0.28
const OIL_RADIUS := Vector2(56,26)
const KEG_RADIUS := Vector2(115,51)
const Keg := preload("res://world/powder_keg.gd")
var target_keg: Keg
var radius := OIL_RADIUS
var fuse := 0.82
var elapsed := 0.0
var thrown := true
var launch_offset := Vector2.ZERO
var launch_height := 43.0
var bounds: Rect2
var return_direction := 0
var fired := false
const INK := Color("#ffc36d")

func _ready() -> void:
	if thrown:
		add_to_group("incoming_oil_bombs")
	else:
		add_to_group(Evasion.WARNING_GROUP)

func _feet(t: float) -> Vector2:
	return global_position+(launch_offset+Vector2.DOWN*launch_height)*(1.0-t)

func _height(t: float) -> float:
	var arc := 72.0 if return_direction else 54.0
	return launch_height*(1.0-t)+arc*sin(PI*t)

func try_bat(origin: Vector2, facing: int, reach: float, elevation: float, covers: Array) -> void:
	if fired or not thrown or return_direction != 0 or is_queued_for_deletion(): return
	var t := elapsed/fuse
	if t < 0.50: return
	var feet := _feet(t)
	var height := _height(t)
	var ahead := (feet.x-origin.x)*facing
	if ahead < -7 or ahead > reach+7 or absf(feet.y-origin.y) > 25: return
	if height < elevation-8 or height > elevation+76: return
	if elevation < 54 and Combat.blocked(covers,origin,feet): return
	var contact := feet+Vector2.UP*height
	var landing := feet+Vector2(facing*155,0)
	if bounds.has_area(): landing = landing.clamp(bounds.position,bounds.end)
	return_direction = facing
	target_keg = null
	global_position = landing
	launch_height = height
	launch_offset = contact-landing
	fuse = 0.54
	elapsed = 0.0
	remove_from_group("incoming_oil_bombs")
	add_to_group(Evasion.WARNING_GROUP)
	batted.emit(contact)
	queue_redraw()

func warning_age() -> float:
	return elapsed

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion(): return
	elapsed += delta
	if not fired and elapsed >= fuse:
		fired = true
		if is_in_group(Evasion.WARNING_GROUP): remove_from_group(Evasion.WARNING_GROUP)
		if is_in_group("incoming_oil_bombs"): remove_from_group("incoming_oil_bombs")
		detonated.emit()
	queue_redraw()
	if elapsed >= fuse+AFTER:
		queue_free()

func reaches(feet: Vector2, height: float) -> bool:
	return height < 56 and ((feet-global_position)/radius).length_squared() <= 1.0

static func draw_keg_warning(canvas: CanvasItem,center: Vector2) -> void:
	canvas.draw_set_transform(center,0,Vector2(1,KEG_RADIUS.y/KEG_RADIUS.x))
	for i in 16:
		var start := i*TAU/16
		var end := (i+0.65)*TAU/16
		canvas.draw_arc(Vector2.ZERO,KEG_RADIUS.x,start,end,5,Color("#3d271d"),4.6,true)
		canvas.draw_arc(Vector2.ZERO,KEG_RADIUS.x,start,end,5,Color("#ffd181"),2.6,true)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var t := clampf(elapsed/fuse,0,1)
	var fade := 1.0-clampf((elapsed-fuse)/AFTER,0,1)
	var ink := Color("#b6ecff") if return_direction else INK
	draw_set_transform(Vector2.ZERO,0,Vector2(1,radius.y/radius.x))
	draw_circle(Vector2.ZERO,radius.x,Color(ink,0.10+0.18*t if not fired else 0.45*fade))
	draw_arc(Vector2.ZERO,radius.x,0,TAU,52,Color(ink,fade),2,true)
	draw_arc(Vector2.ZERO,maxf(2,radius.x*t),0,TAU,52,Color(ink,fade),2,true)
	draw_set_transform(Vector2.ZERO)
	if not fired and is_instance_valid(target_keg) and not target_keg.burning:
		draw_keg_warning(self,Vector2.ZERO)
	if not fired and thrown:
		var point := _feet(t)-global_position+Vector2.UP*_height(t)
		if return_direction:
			draw_line(point-Vector2(return_direction*19,4),point,ink,3,true)
		elif t >= 0.5 and _height(t) <= 76:
			draw_arc(point,11,0,TAU,24,Color("#ffe496"),2,true)
			draw_line(point+Vector2(6,-8),point+Vector2(11,-14),Color.WHITE,2,true)
		draw_texture_rect(preload("res://art/field_props/bomb.webp"),Rect2(point-Vector2(8,12),Vector2(16,21)),false)
	elif fired:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, radius.y / radius.x))
		draw_arc(Vector2.ZERO, radius.x * (0.4 + 0.75 * (1.0 - fade)), 0, TAU, 44, Color("#fff2b2", fade * 0.85), 4.0 * fade, true)
		draw_circle(Vector2.ZERO, radius.x * 0.45 * fade, Color("#fff5c9", fade * 0.75))
		draw_set_transform(Vector2.ZERO)
		for i in 12:
			var direction := Vector2.from_angle((i+0.5)*TAU/12)*Vector2(1,0.72)
			var tip := direction*radius.x*(1.12-0.55*fade)+Vector2.UP*15
			draw_line(tip-direction*16*fade,tip,Color(ink,fade),3.2,true)
			draw_line(tip-direction*8*fade,tip,Color(1.0,1.0,1.0,fade*0.8),1.6,true)
