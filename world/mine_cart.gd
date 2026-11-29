extends "res://world/dungeon_cover.gd"

signal rammed(body: Node2D, power: int, direction: int)
signal axle_moved(before: float, after: float)
const LENGTH := 260.0
const FRICTION := 295.0
const MIN_RUN := 13.0
const HEIGHT := 48.0
const RAIL_INK := Color("#ffc17a")
const Bolt := preload("res://world/spell_bolt.gd")
var roll_age := 0.0
var player_above := false
var rail_start := Vector2.ZERO
var speed := 0.0
var run_up := 0.0
var player: CharacterBody2D
var rail := Node2D.new()
var audio := AudioStreamPlayer2D.new()
const ROLL := preload("res://art/sfx/ore_wheels.wav")
const BUMP := preload("res://art/sfx/crushing_contact.wav")

func _ready() -> void:
	super._ready()
	player.elevation_changed.connect(_sync_clearance)
	_sync_clearance(player.elevation)
	add_child(rail)
	rail.top_level = true
	rail.global_position = rail_start
	rail.z_index = -4
	rail.draw.connect(_draw_rail)
	add_child(audio)
	set_physics_process(false)

func _sync_clearance(height: float) -> void:
	var above := height >= HEIGHT
	if player_above == above: return
	player_above = above
	if above:
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
	else:
		remove_collision_exception_with(player)
		player.remove_collision_exception_with(self)

func projected_travel(initial_speed: float) -> float:
	var braking := initial_speed*absf(initial_speed)/(2*FRICTION)
	var travel := clampf(position.x+braking,rail_start.x,rail_start.x+LENGTH)-position.x
	var fraction := 1.0
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if cover==self or (cover.position.x-position.x)*travel<=0: continue
		fraction=minf(fraction,Bolt.footprint_entry(position,Vector2(travel,0),cover.position,HALF+cover.HALF))
	return travel*fraction

func escape_point(feet: Vector2, bounds: Rect2, reaction: float) -> Vector2:
	var ahead := (feet.x-position.x)*signf(speed)
	if roll_age<reaction or ahead<=0 or absf(feet.y-position.y)>31: return Vector2.INF
	if ahead>absf(projected_travel(speed))+HALF.x+14: return Vector2.INF
	var side := 1 if feet.y>position.y else -1
	if absf(feet.y-position.y)<2: side=1 if position.y<bounds.get_center().y else -1
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for toward in [side,-side]:
		var safe := Vector2(feet.x,position.y+toward*30)
		if not bounds.has_point(safe): continue
		var blocked := false
		for cover in covers:
			if cover!=self and cover.blocks_segment(feet,safe,8):
				blocked = true
				break
		if not blocked: return safe
	return Vector2.INF

func _sound(clip: AudioStream, pitch: float, db: float) -> void:
	if player.ha_enabled:
		audio.stream = clip
		audio.pitch_scale = pitch
		audio.volume_db = db
		audio.play()

static func push_speed(amount: int) -> float:
	return clampf(173.0+amount*4.0,205.0,365.0)

func strike(amount: int, direction: int = 0) -> void:
	if direction == 0 or amount <= 0 or is_queued_for_deletion(): return
	var stop := rail_start.x + (LENGTH if direction > 0 else 0.0)
	if absf(stop-global_position.x) < 1: return
	if signf(speed) != direction:
		run_up = 0.0
		roll_age = 0.0
		_sound(ROLL,1.0,-12.0)
	var kick := push_speed(amount)
	speed = direction*maxf(kick,absf(speed) if signf(speed) == direction else 0.0)
	if not is_in_group("rolling_mine_carts"): add_to_group("rolling_mine_carts")
	set_physics_process(true)
	queue_redraw()

func _stop() -> void:
	if run_up >= MIN_RUN:
		_sound(BUMP,0.76,-12.0)
	else:
		audio.stop()
	speed = 0.0
	run_up = 0.0
	if is_in_group("rolling_mine_carts"): remove_from_group("rolling_mine_carts")
	set_physics_process(false)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or Journey.changing: return
	roll_age += delta
	var direction := int(signf(speed))
	var end := rail_start.x+(LENGTH if direction > 0 else 0.0)
	var next_speed := move_toward(speed,0.0,FRICTION*delta)
	var travel := minf(absf(end-global_position.x),(absf(speed)+absf(next_speed))*0.5*delta)
	var victim: Node2D
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = mob.global_position+Vector2(mob.pull_x,0)
		var ahead := (feet.x-global_position.x)*direction
		if mob.air_elevation >= HEIGHT or absf(feet.y-global_position.y) > HALF.y+9 or ahead <= 0: continue
		var clearance := maxf(0,ahead-HALF.x-14)
		if clearance <= travel:
			travel = clearance
			victim = mob
	var before := global_position.x
	var collision := move_and_collide(Vector2(direction*travel,0)) if travel > 0 else null
	run_up += absf(global_position.x-before)
	if before != global_position.x: axle_moved.emit(before,global_position.x)
	var power := clampi(roundi(absf(speed)*0.105),10,35)
	if collision:
		var body := collision.get_collider()
		if run_up >= MIN_RUN:
			if body == player and player.elevation < HEIGHT:
				rammed.emit(player,power,direction)
			elif body is StaticBody2D and body.has_method("strike"):
				body.strike(power,direction)
		_stop()
	elif victim:
		if run_up >= MIN_RUN:
			rammed.emit(victim,power,direction)
		_stop()
	elif next_speed == 0 or absf(end-global_position.x) < 0.1:
		_stop()
	else:
		speed = next_speed
		queue_redraw()

func _draw_rail() -> void:
	var segment := (LENGTH+56.0)/6.0
	for i in 6:
		rail.draw_texture_rect(preload("res://art/field_props/track.webp"),Rect2(-28+i*segment,-9,segment+0.5,18),false)

func _draw() -> void:

	if speed!=0:
		var from := Vector2(signf(speed)*HALF.x,0)
		var to := from+Vector2(projected_travel(speed),0)
		if from.distance_squared_to(to)>8:
			draw_dashed_line(from,to,RAIL_INK,2,7,true)
			draw_line(to-Vector2(0,5),to+Vector2(0,5),RAIL_INK,2,true)
	draw_texture_rect(preload("res://art/field_props/cart.webp"),Rect2(-32,-41,64,45),false)
