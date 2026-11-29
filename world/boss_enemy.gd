extends "res://world/enemy.gd"

signal clockworks_called
signal motor_repaired(amount: int)
var repair_unit: Node2D
var repair_rest := 0.0
const CALL_THRESHOLDS := [0.72, 0.36]
var call_wave := 0
var call_left := 0.0
const AIR_HIT_LIMIT := 3
const BREAKFALL_REST := 7.0
const DROP_SPEED := 320.0
const TELL_INK := Color("#aeeeff")
var air_hits := 0
var breaking_fall := false
var breakfall_rest := 0.0
var root_step := 0
var root_rest := 0.0
var flank_pillar: Node2D
var shelter_side := 1
var flank_time := 0.0
enum Echo { NONE, WAIT, CAST }
var echo_stage := Echo.NONE
var echo_rest := 0.0
var echo_center := Vector2.ZERO
var riding_charge := false
const RIDING_CHARGE_TIME := 0.67

func _ready() -> void:
	super._ready()
	if species == "headless_ride":
		signature.impact_override = preload("res://art/impact.wav")
		counter_swing.connect(_release_riding_charge)

func _release_riding_charge(_heavy: bool) -> void:
	if not riding_charge: return
	riding_charge = false
	rush_hit = false
	rush_left = RIDING_CHARGE_TIME
	recovery_left = rush_left + 0.42
	recovery_duration = recovery_left

func silence_echo() -> void:
	shockwave = 0
	_cancel_telegraph()
	next_heavy = false
	recovery_left = 0
	expose_opening()

func answer_inner_dodge() -> bool:
	if species == "headless_ride": return false
	if signature_kind != Pattern.Kind.BELL or Journey.difficulty < 1 or signature.inner_echo or echo_rest > 0: return false
	if prey.elevation > 0.0 or not Geometry2D.is_point_in_polygon(signature.to_local(prey.global_position),signature.hollow): return false
	echo_center = signature.global_position
	echo_stage = Echo.WAIT
	echo_rest = 6.5
	return true

func remember_pillar(pillar: Node2D) -> void:
	flank_pillar = pillar
	shelter_side = face
	flank_time = 3.6

func _round_pillar(delta: float) -> bool:
	if not is_instance_valid(flank_pillar): return false
	var behind: Vector2 = prey.position-flank_pillar.position
	var destination: Vector2 = (flank_pillar.position+Vector2(shelter_side*(flank_pillar.HALF.x+25),0)).clamp(bounds.position,bounds.end)
	flank_time -= delta
	if flank_time <= 0 or behind.x*shelter_side <= 0 or absf(behind.y)>flank_pillar.HALF.y+12 or position.distance_to(destination)<8:
		flank_pillar = null
		return false
	face = 1 if destination.x >= position.x else -1
	_walk(destination,delta,1.28)
	return true

func _pursue(offset: Vector2, delta: float) -> bool:
	if is_instance_valid(repair_unit): return false
	if species == "niulai_boss" and call_wave < CALL_THRESHOLDS.size():
		if call_left > 0:
			call_left = maxf(0,call_left-delta)
			if call_left <= 0:
				call_wave += 1
				clockworks_called.emit()
				pace = 0.65
			return false
		if hp <= max_hp * float(CALL_THRESHOLDS[call_wave]) and get_tree().get_nodes_in_group("clockwork_summons").is_empty():
			call_left = 0.85
			return false
	if species == "headless_ride" and not next_heavy and pace <= 0 and _can_wind_up():
		if absf(offset.x) >= 115 and absf(offset.x) <= 320 and absf(offset.y) < 34:
			face = 1 if offset.x > 0 else -1
			aim = Vector2(face,0)
			riding_charge = true
			swing_clip = &"attack"
			swing_contact = motion.contact_phase(swing_clip)
			pace = 3.4
			counter()
			return false
	if _round_pillar(delta): return true
	if signature_kind == Pattern.Kind.ROOTS and hp*2 <= max_hp and root_rest <= 0 and pace <= 0 and absf(offset.x) >= 235 and _can_wind_up():
		root_step = 1
		root_rest = 10.0
		_cast_root()
		return false
	return super._pursue(offset,delta)

func _cast_root() -> void:
	face = 1 if prey.position.x >= position.x else -1
	next_heavy = true
	swing_clip = &"heavy"
	swing_contact = motion.contact_phase(swing_clip)
	pace = 2.25
	counter()

func _prepare_signature() -> void:
	if echo_stage == Echo.CAST:
		signature.prepare(Pattern.Kind.BELL,echo_center,face,false,Color("#e6af65"),0,true)
		return
	if root_step == 0:
		super._prepare_signature()
		return
	quake_center = prey.position
	signature.prepare(signature_kind,prey.global_position,face,true,Color("#dfaa69") if root_step == 3 else Color("#aacd89"),root_step)
	if prey.ha_enabled:
		signature.root_creak.pitch_scale = 0.85 if root_step == 3 else 1.0
		signature.root_creak.play()

func expose_opening() -> void:
	if root_step not in [1,2]: super.expose_opening()

func _cancel_telegraph() -> void:
	riding_charge = false
	if is_instance_valid(repair_unit): repair_unit._disconnect_motor()
	if echo_stage != Echo.NONE:
		echo_stage = Echo.NONE
		shockwave = 0
	if root_step > 0:
		root_step = 0
		shockwave = 0
		signature.root_creak.stop()
	super._cancel_telegraph()

func stall_motor() -> void:
	shockwave = 0
	_cancel_telegraph()
	recovery_left = 0
	next_heavy = false
	expose_opening()
	pace = maxf(pace,OPENING_DURATION)

func receive_weapon_hit(damage: int, direction: int, launch: float, source_x: float, grip := false) -> bool:
	var landed := super.receive_weapon_hit(damage,direction,launch,source_x,grip)
	if landed and damage > 0 and not dead and echo_stage != Echo.NONE:
		silence_echo()
	return landed

func receive_hit(damage: int, direction: int, launch := 0.0, bleed := true) -> void:
	var air_contact := airborne and damage > 0 and not pull_active
	var previous_speed := air_speed
	super.receive_hit(damage,direction,launch,bleed)
	if dead: return
	if air_contact and breakfall_rest <= 0.0:
		air_hits += 1
		if air_hits >= AIR_HIT_LIMIT:
			breaking_fall = true
			breakfall_rest = BREAKFALL_REST
	if breaking_fall:
		air_speed = minf(previous_speed,-DROP_SPEED)

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	if root_step > 0 or echo_stage != Echo.NONE: _cancel_telegraph()
	breaking_fall = false
	air_hits = 0
	super.pull_toward(offset_x)

func _physics_process(delta: float) -> void:
	repair_rest = maxf(0,repair_rest-delta)
	breakfall_rest = maxf(0.0,breakfall_rest-delta)
	echo_rest = maxf(0.0,echo_rest-delta)
	root_rest = maxf(0.0,root_rest-delta)
	super._physics_process(delta)
	if species == "headless_ride" and rush_left > 0.0 and swing_clip == &"attack" and not dead:
		motion.pose(&"walk",fmod(2.0*(1.0-rush_left/RIDING_CHARGE_TIME),1.0))
	if echo_stage != Echo.NONE and (dead or Journey.changing or not is_instance_valid(prey)):
		echo_stage = Echo.NONE
	if echo_stage == Echo.WAIT and shockwave <= 0:
		if _can_wind_up() and not airborne and not pull_active:
			echo_stage = Echo.CAST
			next_heavy = true
			swing_clip = &"heavy"
			swing_contact = motion.contact_phase(swing_clip)
			pace = 2.25
			counter()
		else:
			echo_stage = Echo.NONE
	elif echo_stage == Echo.CAST and telegraph <= 0:
		echo_stage = Echo.NONE
	if root_step > 0 and telegraph <= 0:
		if dead or Journey.changing or not is_instance_valid(prey) or root_step == 3:
			root_step = 0
		elif shockwave <= 0:
			root_step += 1
			_cast_root()
	if airborne: return
	air_hits = 0
	if not breaking_fall: return
	breaking_fall = false
	if dead or not is_instance_valid(prey) or pull_active or opening_left > 0 or not _can_wind_up(): return
	var offset := prey.global_position-global_position
	if absf(offset.x) > 210 or absf(offset.y) > 64: return
	face = 1 if offset.x >= 0 else -1
	swing_clip = &"heavy"
	swing_contact = motion.contact_phase(swing_clip)
	next_heavy = true
	hurt_left = 0.0
	pace = 2.25
	counter()

func tell_text() -> String:
	if is_instance_valid(repair_unit): return "发条回充"
	if riding_charge: return "铁蹄冲锋"
	if species == "headless_ride" and next_heavy and telegraph > 0: return "震地马蹄"
	if species == "brood_maw" and next_heavy and telegraph > 0: return "裂地骨刺"
	if call_left > 0: return "发条上弦"
	if echo_stage == Echo.WAIT: return "收钟 · 可打断"
	if echo_stage == Echo.CAST: return "回音震心 · 可打断"
	if root_step > 0: return "追根 %d/3" % root_step
	if is_instance_valid(flank_pillar) and opening_left <= 0 and recovery_left <= 0 and hit_grace <= 0 and telegraph <= 0 and not airborne and not pull_active: return "绕柱逼近"
	if breaking_fall: return "受身落地"
	if air_hits == AIR_HIT_LIMIT-1: return "即将受身"
	return super.tell_text()

func tell_color() -> Color:
	if echo_stage != Echo.NONE: return Color("#ffe2a3")
	return TELL_INK if air_hits >= AIR_HIT_LIMIT-1 else super.tell_color()

func _draw() -> void:
	super._draw()
	if riding_charge and not dead:
		var reach := clampf(position.x + face*RUSH_SPEED*0.67,bounds.position.x,bounds.end.x)-position.x
		for side in [-16,16]:
			draw_dashed_line(Vector2(0,side),Vector2(reach,side),Color("#ecc1a7bb"),2,9)
	if dead or not breaking_fall: return
	var foot := Vector2(pull_x,0)
	draw_set_transform(foot,0,Vector2(1,0.34))
	draw_arc(Vector2.ZERO,34,0,TAU,32,TELL_INK,2.5,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for side in [-1,1]:
		var at := foot+Vector2(31*side,-air_elevation-34)
		draw_polyline(PackedVector2Array([at+Vector2(-4,-7),at,at+Vector2(4,-7)]),TELL_INK,2,true)
