extends Node2D

signal flow_started

signal swept_player
const Evasion := preload("res://world/trap_evasion.gd")
const Bolt := preload("res://world/spell_bolt.gd")
const Combat := preload("res://actors/combat.gd")
const AUDIO := preload("res://art/sfx/sluice_flow.wav")
const FONT := preload("res://arena/ui_font.tres")
const RADIUS := Vector2(126,23)
const REST := 3.8
const WARNING := 0.85
const FLOW := 1.5
const SPEED := 125.0
const CLEARANCE := 12.0
enum Phase { QUIET, RISING, FLOWING, OFF }
var phase := Phase.QUIET
var remaining := REST
var direction := 1
var radius := RADIUS
var hero: CharacterBody2D
var felt_current := false
var audio := AudioStreamPlayer2D.new()

func _ready() -> void:
	z_index = -5
	add_to_group("sluice_wheels")
	audio.stream = AUDIO
	audio.volume_db = -13
	add_child(audio)

func wheel_feet() -> Vector2:
	return global_position+Vector2(-direction*(RADIUS.x-6),0)

func ready_to_turn() -> bool:
	return phase == Phase.QUIET and REST-remaining >= 0.65 and not is_queued_for_deletion()

func turn_wheel() -> void:
	if ready_to_turn(): _warn()

func strike_wheel(origin: Vector2, facing: int, reach: float, elevation: float, covers: Array) -> void:
	if not ready_to_turn() or elevation >= 46: return
	var feet := wheel_feet()
	var ahead := (feet.x-origin.x)*facing
	if ahead >= -8 and ahead <= reach+8 and absf(feet.y-origin.y) <= 21 and not Combat.blocked(covers,origin,feet):
		turn_wheel()

func _warn() -> void:
	phase = Phase.RISING
	remaining = WARNING
	add_to_group(Evasion.WARNING_GROUP)
	queue_redraw()

func warning_age() -> float:
	return WARNING-remaining if phase == Phase.RISING else WARNING+FLOW-remaining

func disarm() -> void:
	phase = Phase.OFF
	if is_in_group(Evasion.WARNING_GROUP): remove_from_group(Evasion.WARNING_GROUP)
	if is_in_group("sluice_wheels"): remove_from_group("sluice_wheels")
	set_physics_process(false)
	audio.stop()
	queue_redraw()

func _in_water(feet: Vector2, height: float) -> bool:
	return height < CLEARANCE and ((feet-global_position)/RADIUS).length_squared() <= 1

func _carry(delta: float) -> void:
	var step := Vector2(direction*SPEED*delta,0)
	if _in_water(hero.global_position,hero.elevation) and hero.action != &"rebound" and not hero.is_guarding_from(hero.global_position.x-direction*20):
		var before := hero.position
		hero.move_and_collide(step)
		hero.position = hero.position.clamp(hero.floor_bounds.position,hero.floor_bounds.end)
		if not felt_current and before.distance_squared_to(hero.position) > 0.5:
			felt_current = true
			swept_player.emit()
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = mob.global_position+Vector2(mob.pull_x,0)
		if mob.boss or mob.pull_active or not _in_water(feet,mob.air_elevation): continue
		if mob.has_signal("shield_contact") and mob.guard_left > 0 and mob.face == -direction: continue
		var first := 1.0
		for cover in covers:
			if (cover.global_position.x-feet.x)*direction < 0: continue
			first = minf(first,Bolt.footprint_entry(feet,step,cover.global_position,cover.HALF+Vector2(8,3)))
		mob.position = (mob.position+step*first).clamp(mob.bounds.position,mob.bounds.end)

func _physics_process(delta: float) -> void:
	if phase == Phase.OFF or Journey.changing or is_queued_for_deletion(): return
	if phase == Phase.FLOWING: _carry(minf(delta,remaining))
	remaining -= delta
	if remaining <= 0:
		match phase:
			Phase.QUIET: _warn()
			Phase.RISING:
				phase = Phase.FLOWING
				flow_started.emit()
				remaining = FLOW
				if hero.ha_enabled: audio.play()
			Phase.FLOWING:
				phase = Phase.QUIET
				remaining = REST
				remove_from_group(Evasion.WARNING_GROUP)
	queue_redraw()

func _draw() -> void:
	var wet := phase == Phase.FLOWING
	var pressure := clampf(warning_age()/WARNING,0,1) if phase == Phase.RISING else 0.0
	draw_set_transform(Vector2.ZERO,0,Vector2(1,RADIUS.y/RADIUS.x))
	draw_circle(Vector2.ZERO,RADIUS.x,Color("#3999ac66") if wet else Color("#29434b37"))
	if wet or phase == Phase.RISING:
		draw_arc(Vector2.ZERO,RADIUS.x,0,TAU,72,Color(0.61,0.92,0.91,0.48+0.35*pressure),2,true)
	draw_set_transform(Vector2.ZERO,0,Vector2(direction,1))
	if wet:
		for row in 5:
			var y := (row-2)*7.0
			var span := RADIUS.x*sqrt(1-pow(y/RADIUS.y,2))
			for j in 5:
				var t := fposmod((FLOW-remaining)*0.72+j*0.2+row*0.29,1)
				var x := lerpf(-span+13,span-7,t)
				var line := PackedVector2Array([Vector2(x-13,y+1),Vector2(x-6,y-1),Vector2(x,y)])
				draw_polyline(line,Color("#b7f4e7bd"),1.5,true)
	elif phase == Phase.RISING:
		for x in [-55,0,55]:
			draw_polyline(PackedVector2Array([Vector2(x-5,-4),Vector2(x+3,0),Vector2(x-5,4)]),Color("#a5e4d6"),2,true)
	var inlet := Vector2(-RADIUS.x+6,0)
	draw_texture_rect(preload("res://art/field_props/sluice.webp"),Rect2(inlet+Vector2(-21,-30),Vector2(42,36)),false,Color("#b1f1ff") if wet else Color.WHITE)
	if wet:
		for i in 6:
			var t := fposmod((FLOW-remaining)*2.4+i/6.0,1)
			var at := inlet+Vector2(10+t*28,(i%3-1)*3-9*sin(t*PI))
			draw_line(at,at+Vector2(4,2),Color(0.76,0.97,0.91,1-0.7*t),2,true)
	if ready_to_turn() and is_instance_valid(hero):
		var offset := (hero.global_position-wheel_feet()).abs()
		if offset.x <= 132 and offset.y <= 26:
			draw_set_transform(Vector2.ZERO)
			var at := wheel_feet()-global_position+Vector2(-30,-32)
			draw_string_outline(FONT,at,"J 开闸",HORIZONTAL_ALIGNMENT_CENTER,60,13,4,Color("#242326"))
			draw_string(FONT,at,"J 开闸",HORIZONTAL_ALIGNMENT_CENTER,60,13,Color("#f4d7a0"))
