extends "res://world/enemy.gd"

signal bomb_thrown(from: Vector2, landing: Vector2)
signal heal_released(ally: Node2D)
signal heal_interrupted
enum Role { BOMBER, MENDER }
var role := Role.BOMBER
var landing := Vector2.ZERO
var patient: Node2D
var special_cast := false
var spell_rest := 0.0
var last_heal_stolen := false
var lead_next_throw := false
var cutting_retreat := false
var target_keg: Keg
var sidestep_left := 0.0
var casting_spot := Vector2.ZERO
const Wisp := preload("res://world/mending_wisp.gd")
const Blast := preload("res://world/powder_blast.gd")
const Keg := preload("res://world/powder_keg.gd")
var gear := Node2D.new()
const JADE := Color("#9cf5be")
const EMBER := Color("#ffbc68")

func _ready() -> void:
	super._ready()
	add_child(gear)
	gear.draw.connect(_draw_gear)
	fallen.connect(gear.hide)
	counter_swing.connect(_release)

func _wounded_ally() -> Node2D:
	var best: Node2D
	var lowest := 0.79
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = ally.position+Vector2(ally.pull_x,0)
		if ally == self or ally.boss or position.distance_squared_to(feet) > 215.0*215.0:
			continue
		var fraction := float(ally.hp)/float(ally.max_hp)
		if fraction < lowest and not Combat.blocked(covers,position,feet):
			best = ally
			lowest = fraction
	return best

func _pursue(offset: Vector2, delta: float) -> bool:
	if sidestep_left > 0:
		sidestep_left = maxf(0,sidestep_left-delta)
		_walk(casting_spot,delta,1.25)
		if position.distance_to(casting_spot) < 4: sidestep_left = 0
		return true
	if pace <= 0 and spell_rest <= 0 and _can_wind_up():
		var cast := false
		if role == Role.BOMBER:
			cast = absf(offset.x) <= 345 and absf(offset.y) <= 110
			if cast:
				cast = _aim_bomb()
				if not cast: pace = 0.25
		else:
			patient = _wounded_ally()
			cast = is_instance_valid(patient)
			if cast and last_heal_stolen:
				last_heal_stolen = false
				if _find_clear_angle(patient.position+Vector2(patient.pull_x,0)):
					patient = null
					return true
		if cast:
			var target_x: float = landing.x if role == Role.BOMBER else patient.position.x
			face = 1 if target_x >= position.x else -1
			swing_clip = &"cast"
			swing_contact = motion.contact_phase(swing_clip)
			special_cast = true
			counter()
			spell_rest = 3.4 if role == Role.BOMBER else 5.0
			pace = spell_rest
			return false
	if role == Role.MENDER:
		var escort: Node2D
		var nearest := INF
		for ally in get_tree().get_nodes_in_group("fighter_targets"):
			if ally.has_signal("heal_released") or ally.caster: continue
			var distance: float = ally.position.distance_squared_to(prey.position)
			if distance < nearest:
				nearest = distance
				escort = ally
		if not is_instance_valid(escort) or (absf(offset.x) < 70 and absf(offset.y) < 27 and pace <= 0):
			return super._pursue(offset,delta)
		face = 1 if offset.x >= 0 else -1
		var backline := escort.position + Vector2(-face*90,28 if escort.position.y < bounds.get_center().y else -28)
		_walk(backline,delta)
		return true
	face = 1 if offset.x >= 0 else -1
	var goal := prey.position + Vector2(-face*225,lane)
	# Move across the lane when retreating straight back would run into the wall.
	if absf(offset.x) < 115 and (goal.x < bounds.position.x or goal.x > bounds.end.x):
		goal = prey.position + Vector2(face*150,50 if prey.position.y < bounds.get_center().y else -50)
	_walk(goal,delta)
	return true

func _retreat_landing() -> Vector2:
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,position,prey.position): return Vector2.INF
	var away := 1 if prey.position.x >= position.x else -1
	var depth := 1 if prey.position.y < bounds.get_center().y else -1
	for offset in [Vector2(away*88,0),Vector2(0,depth*44),Vector2(0,-depth*44)]:
		var spot: Vector2 = prey.position+offset
		if not bounds.grow(-4).has_point(spot) or Combat.blocked(covers,prey.position,spot,14): continue
		var distance := (spot-position).abs()
		if distance.x>345 or distance.y>110: continue
		var crowded := false
		for ally in get_tree().get_nodes_in_group("fighter_targets"):
			var gap: Vector2 = ally.position+Vector2(ally.pull_x,0)-spot
			if ally.air_elevation<56 and (gap/Blast.OIL_RADIUS).length_squared()<=1:
				crowded = true
				break
		if not crowded:
			# Keep the protected landing separate from a chain explosion at the chosen exit.
			for cover in covers:
				if cover is Keg and ((cover.position-spot)/Blast.OIL_RADIUS).length_squared()<=1:
					crowded = true
					break
		if not crowded: return spot
	return Vector2.INF

func _aim_bomb() -> bool:
	landing = prey.position
	target_keg = null
	cutting_retreat = false
	if prey.action in [&"down",&"rebound"]:
		var exit_point := _retreat_landing()
		if not exit_point.is_finite(): return false
		landing = exit_point
		cutting_retreat = true
		return true
	if lead_next_throw:
		lead_next_throw = false
		landing = (landing+(prey.velocity*0.28).limit_length(62)).clamp(bounds.position,bounds.end)
		return true
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if not cover is Keg or cover.burning or cover.hp <= 0: continue
		var offset: Vector2 = landing-cover.position
		if (offset/Blast.KEG_RADIUS).length_squared() > 1 or (offset/Blast.OIL_RADIUS).length_squared() <= 1: continue
		var throw_distance: Vector2 = cover.position-position
		if absf(throw_distance.x)>345 or absf(throw_distance.y)>110: continue
		var allies := get_tree().get_nodes_in_group("fighter_targets")
		if allies.any(func(ally):
			var gap: Vector2 = ally.position+Vector2(ally.pull_x,0)-cover.position
			return (gap/Blast.KEG_RADIUS).length_squared() <= 1):
			continue
		landing = cover.position
		target_keg = cover
		return true
	return true

func _find_clear_angle(destination: Vector2) -> bool:
	if not is_finite(Bolt.footprint_entry(position,destination-position,prey.position,Wisp.GUARD_SIZE)): return false
	var normal := position.direction_to(destination).orthogonal()
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var shortest := INF
	for side in [-1,1]:
		var point := (position+normal*float(side)*72.0).clamp(bounds.position,bounds.end)
		if point.distance_to(destination) > 215 or is_finite(Bolt.footprint_entry(point,destination-point,prey.position,Wisp.GUARD_SIZE)): continue
		if Combat.blocked(covers,position,point) or Combat.blocked(covers,point,destination): continue
		if position.distance_to(point) < shortest:
			casting_spot = point
			shortest = position.distance_to(point)
	if shortest == INF: return false
	sidestep_left = 1.10
	return true

func _release(_heavy: bool) -> void:
	if not special_cast: return
	special_cast = false
	if role == Role.BOMBER:
		bomb_thrown.emit(position + Vector2(face*18,-43),landing)
		cutting_retreat = false
	elif is_instance_valid(patient) and not patient.dead:
		var feet: Vector2 = patient.position+Vector2(patient.pull_x,0)
		if position.distance_to(feet) <= 235 and not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,feet):
			heal_released.emit(patient)
	patient = null

func _cancel_telegraph() -> void:
	cutting_retreat = false
	if special_cast and role == Role.MENDER:
		heal_interrupted.emit()
	super._cancel_telegraph()
	special_cast = false
	patient = null

func _physics_process(delta: float) -> void:
	spell_rest = maxf(0,spell_rest-delta)
	super._physics_process(delta)
	gear.position = art.position + Vector2(face*17,-38)
	gear.scale.x = face

func _draw_gear() -> void:
	if role == Role.BOMBER:
		gear.draw_texture_rect(preload("res://art/field_props/bomb.webp"),Rect2(-10,-16,21,26),false)
	else:
		gear.draw_texture_rect(preload("res://art/field_props/bell_staff.webp"),Rect2(-9,-28,22,47),false)

func tell_text() -> String:
	if special_cast and cutting_retreat: return "封住退路"
	if special_cast and is_instance_valid(target_keg) and not target_keg.burning: return "引爆火药桶"
	if special_cast: return "投弹" if role == Role.BOMBER else "引导治疗"
	return super.tell_text()

func tell_color() -> Color:
	return EMBER if role == Role.BOMBER else JADE

func _draw() -> void:
	super._draw()
	if dead: return
	if special_cast:
		if role == Role.BOMBER:
			var radius := Blast.OIL_RADIUS
			draw_set_transform(landing-global_position,0,Vector2(1,radius.y/radius.x))
			draw_arc(Vector2.ZERO,radius.x,0,TAU,48,EMBER,2,true)
			draw_set_transform(Vector2.ZERO)
			if is_instance_valid(target_keg) and not target_keg.burning:
				Blast.draw_keg_warning(self,landing-global_position)
		elif is_instance_valid(patient) and not patient.dead:
			var tip: Vector2 = patient.global_position-global_position+Vector2(patient.pull_x,-44)
			draw_dashed_line(Vector2(face*17,-48),tip,JADE,2,7)
			draw_arc(tip,12,-PI/2,-PI/2+TAU*clampf(1-telegraph/TELEGRAPH_TIME,0.01,1),34,JADE,2.5,true)
