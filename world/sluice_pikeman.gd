extends "res://world/enemy.gd"

const Sluice := preload("res://world/sluice.gd")
const BRONZE := Color("#d9ab76")
const STEEL := Color("#9ae4df")
const PIKE_DEPTH := 16.0
var gate: Sluice
var intercepting := false
var taking_post := false
var jab_left := 0.0
var weapon := Node2D.new()
var sound := AudioStreamPlayer2D.new()

func _ready() -> void:
	super._ready()
	add_child(weapon)
	weapon.draw.connect(_draw_pike)
	add_child(sound)
	sound.stream = preload("res://art/swing.wav")
	sound.pitch_scale = 0.8
	sound.volume_db = -11
	fallen.connect(weapon.hide)

func _pursue(offset: Vector2, delta: float) -> bool:
	taking_post = false
	if not is_instance_valid(gate) or gate.phase == Sluice.Phase.OFF or not gate._in_water(prey.position,prey.elevation):
		return super._pursue(offset,delta)
	var post := gate.position+Vector2(gate.direction*(Sluice.RADIUS.x+17),0)
	if position.distance_to(post)>240 or not bounds.has_point(post):
		return super._pursue(offset,delta)
	if absf(offset.x)<=70 and absf(offset.y)<=25:
		return super._pursue(offset,delta)
	taking_post = true
	if position.distance_to(post)>4:
		face = 1 if post.x>=position.x else -1
		_walk(post,delta,1.3)
		return true
	face = -gate.direction
	if gate.phase==Sluice.Phase.QUIET or pace>0 or not _can_wind_up(): return false
	var flow_time := minf(TELEGRAPH_TIME,gate.remaining) if gate.phase==Sluice.Phase.FLOWING else maxf(0,TELEGRAPH_TIME-gate.remaining)
	var forecast := prey.position+Vector2(gate.direction*Sluice.SPEED*flow_time,0)
	if not _in_pike_lane(forecast,0) or absf(forecast.x-position.x)>MELEE_REACH-6: return false
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,position,prey.position): return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally!=self and ally.air_elevation<48 and _in_pike_lane(ally.position+Vector2(ally.pull_x,0),ally.air_elevation): return false
	taking_post = false
	intercepting = true
	swing_clip = &"attack"
	swing_contact = motion.contact_phase(swing_clip)
	counter()
	pace = 2.8
	return false

func _in_pike_lane(feet: Vector2, height: float) -> bool:
	return super.melee_reaches(feet,height) and absf(feet.y-position.y)<=PIKE_DEPTH

func melee_reaches(feet: Vector2, height: float) -> bool:
	return _in_pike_lane(feet,height) if intercepting else super.melee_reaches(feet,height)

func _cancel_telegraph() -> void:
	super._cancel_telegraph()
	intercepting = false
	taking_post = false
	jab_left = 0

func _physics_process(delta: float) -> void:
	jab_left = maxf(0,jab_left-delta)
	super._physics_process(delta)
	if dead: return
	if intercepting and telegraph<=0:
		if not melee_reaches(prey.position,prey.elevation) or Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,prey.position):
			opening_left = 0.95
		intercepting = false
		jab_left = 0.22
		if prey.ha_enabled: sound.play()
	weapon.queue_redraw()

func tell_text() -> String:
	if intercepting: return "截流刺"
	if taking_post and telegraph<=0 and opening_left<=0 and hurt_left<=0 and hit_grace<=0 and not airborne: return "守住下游"
	return super.tell_text()

func _draw_pike() -> void:
	var extension := 25*jab_left/0.22
	var hand := art.position+Vector2(face*(14+extension),-36)
	var slope := -0.10 if intercepting or jab_left>0 else -0.64
	weapon.draw_set_transform(hand,atan(slope)*face,Vector2(face,1))
	weapon.draw_texture_rect(preload("res://art/field_props/pike.webp"),Rect2(-23,-8,94,16),false)
	weapon.draw_set_transform(Vector2.ZERO)
	if intercepting:
		for side in [-1,1]:
			var edge := Vector2(0,side*PIKE_DEPTH)
			weapon.draw_dashed_line(edge,edge+Vector2(face*MELEE_REACH,0),Color(STEEL,0.8),1.4,7,true)
	if jab_left > 0:
		var fade := jab_left / 0.22
		var cone_len := MELEE_REACH * (0.65 + 0.35 * (1.0 - fade))
		var origin := art.position + Vector2(face * 24.0, -36.0)
		weapon.draw_colored_polygon(PackedVector2Array([
			origin + Vector2(0, -10.0 * fade),
			origin + Vector2(face * cone_len, 0),
			origin + Vector2(0, 10.0 * fade),
		]), Color(STEEL, fade * 0.45))
		weapon.draw_line(origin, origin + Vector2(face * cone_len, 0), Color(1.0, 1.0, 1.0, fade * 0.92), 2.5, true)
