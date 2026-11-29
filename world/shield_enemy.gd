extends "res://world/enemy.gd"

signal shield_contact(broken: bool)
const HOLD := 0.95
const REST := 2.7
const SCREEN_DEPTH := 20.0
const SCREEN_REACH := 84.0
var escort: Node2D
var escort_left := 0.0
var escort_rest := 0.0
var guard_left := 0.0
var guard_rest := 0.0
var block_flash := 0.0
var intercepting: Bolt
@onready var plate: Node2D = $GuardPlate

func _ready() -> void:
	super._ready()
	add_to_group("shield_bearers")
	if motion.has_clip(&"guard"): plate.hide()
	fallen.connect(plate.hide)

func can_screen(origin: Vector2, direction: int, reach: float, depth := 27.0) -> bool:
	if dead or guard_left <= 0 or airborne or pull_active or direction == face: return false
	var ahead := (global_position.x-origin.x)*direction
	return ahead >= 8 and ahead <= reach+22 and absf(origin.y-global_position.y) <= depth

func screens_ally(origin: Vector2, ally: Node2D) -> bool:
	if ally == self or ally.air_elevation >= 54: return false
	var feet: Vector2 = ally.global_position+Vector2(ally.pull_x,0)
	return screens_feet(origin,feet)

func screens_feet(origin: Vector2, feet: Vector2) -> bool:
	if (origin.x-global_position.x)*face < 8: return false
	var behind := (global_position.x-feet.x)*face
	if behind < 6 or behind > SCREEN_REACH or absf(feet.y-global_position.y) > SCREEN_DEPTH: return false
	var crossing_y := lerpf(origin.y,feet.y,inverse_lerp(origin.x,feet.x,global_position.x))
	return absf(crossing_y-global_position.y) <= SCREEN_DEPTH

func _rescue_target() -> Node2D:
	var best: Node2D
	var best_distance := 148.0
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self or ally.boss or ally.has_signal("shield_contact") or ally.airborne: continue
		var casting: bool = ally.telegraph > 0 and ally.swing_clip == &"cast"
		if not casting and ally.hp*2 > ally.max_hp:
			var under_blade: bool = prey.action == &"cross" and prey.cut_connected and ally.bleed_left>0 and ally.hurt_left>0
			if ally.opening_left <= 0 and not under_blade: continue
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,ally.global_position): continue
		if absf(ally.position.y-prey.position.y) > 43 or absf(ally.position.x-prey.position.x) > 190: continue
		var distance := position.distance_to(ally.position)
		if distance < best_distance:
			best = ally
			best_distance = distance
	return best

func _cover_ally(delta: float) -> bool:
	if guard_rest > 0: return false
	if not is_instance_valid(escort) and escort_rest <= 0:
		escort = _rescue_target()
		escort_rest = 0.15
		if is_instance_valid(escort):
			escort_left = 1.05
			escort_rest = 1.85
	if not is_instance_valid(escort): return false
	escort_left -= delta
	var gap: Vector2 = prey.position-escort.position
	if escort.dead or escort_left <= 0 or absf(gap.x) < 26 or absf(gap.x) > 205 or absf(gap.y) > 53:
		escort = null
		return false
	var side := 1 if gap.x > 0 else -1
	var goal := escort.position+Vector2(side*38,clampf(gap.y*0.3,-9,9))
	if not bounds.has_point(goal) or Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),goal,escort.position):
		escort = null
		return false
	if position.distance_to(goal) > 11:
		face = 1 if goal.x >= position.x else -1
		_walk(goal,delta,1.4)
	else:
		face = side
		guard_left = HOLD
	return true

func _intercept_return(delta: float) -> bool:
	intercepting = null
	if guard_rest>0: return false
	for bolt: Bolt in get_tree().get_nodes_in_group("returned_spell_bolts"):
		if bolt.is_queued_for_deletion() or bolt.return_age<0.09 or absf(bolt.direction.x)<0.55: continue
		var travel := (position.x-bolt.global_position.x)/bolt.direction.x
		if travel<=0 or travel>bolt.speed*bolt.life: continue
		var cross := bolt.global_position+bolt.direction*travel
		var side_step := absf(cross.y-position.y)
		var run_speed := speed*1.45
		var time_to_brace := maxf(0,side_step-12)/run_speed
		var time_to_contact := maxf(0,travel-Bolt.BODY_HALF.x/absf(bolt.direction.x))/bolt.speed
		if side_step>53 or time_to_brace>time_to_contact: continue
		var ally := bolt.threatened_ally(self)
		if not is_instance_valid(ally): continue
		var behind: float = (ally.global_position.x+ally.pull_x-position.x)*signf(bolt.direction.x)
		if behind<22 or behind>125 or not bounds.has_point(cross): continue
		if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,cross,8): continue
		intercepting = bolt
		escort = null
		face = -1 if bolt.direction.x>0 else 1
		if side_step<=12:
			guard_left=HOLD
		else:
			_walk(cross,delta,1.45)
		return true
	return false

func catch_bolt(direction: Vector2, returned: bool) -> bool:
	if guard_left<=0 or airborne or pull_active or direction.x*face > -0.55: return false
	block_flash = 0.22
	if returned:
		guard_left = 0
		guard_rest = REST
		escort = null
		intercepting = null
		opening_left = 1.1
	return true

func _cancel_telegraph() -> void:
	super._cancel_telegraph()
	intercepting = null

func _brace_for_throw(delta: float) -> bool:
	if guard_rest > 0: return false
	var caught: Node2D
	if prey.action == &"soul_hand" and prey.soul_hand_absorb_left <= prey.SOUL_HAND_ABSORB_MAX - 0.18:
		caught = prey.absorb_target
	elif prey.action == &"wave_grab" and prey.last_frame >= 3:
		# 波轮已成形才判断抛投路线，只看剑士当前朝向。
		caught = prey.wave_victim
	if not is_instance_valid(caught) or not caught.pull_active: return false
	var feet := caught.global_position + Vector2(caught.pull_x,0)
	var ahead: float = (global_position.x-feet.x)*prey.facing
	var guard_spot := Vector2(global_position.x,feet.y)
	if ahead < 24 or ahead > 85 or absf(guard_spot.y-global_position.y) > 48: return false
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,feet,guard_spot,8) or Combat.blocked(covers,global_position,guard_spot,8): return false
	escort = null
	face = -prey.facing
	if absf(guard_spot.y-global_position.y) > 10:
		_walk(guard_spot,delta,1.4)
	else:
		guard_left = HOLD
	return true

func _pursue(offset: Vector2, delta: float) -> bool:
	if guard_left > 0:
		guard_left = maxf(0,guard_left-delta)
		if guard_left == 0:
			escort = null
			guard_rest = REST
			# The shield commits to one side. The follow-up still has a cancellable wind-up.
			if offset.x*face >= 0 and absf(offset.x) <= 76 and absf(offset.y) <= 27 and _can_wind_up():
				swing_clip = &"attack"
				swing_contact = motion.contact_phase(swing_clip)
				counter()
				pace = 2.25
		return false
	if _intercept_return(delta) or _brace_for_throw(delta) or _cover_ally(delta): return guard_left <= 0
	var brace_vortex: bool = prey.action == &"soul_grasp" and prey.soul_grasp_absorb_left > 0 and offset.x*prey.facing < 0 and offset.x*face > 0
	var reach: float = prey.SOUL_GRASP_PULL_RANGE if brace_vortex else 128
	# 拔刀斩：蓄力段(保持F41)或挥砍未命中前都能读到收刀；范围按本次蓄力比例放大（仅横向）。
	var draw_windup: bool = prey.action == &"draw_slash" and (prey.draw_release_at < 0 or prey.last_frame < prey.DRAW_HIT_POSE)
	var sees_draw: bool = draw_windup and offset.x*face > 0
	if sees_draw:
		var draw_reach: float = Combat.DRAW_RADIUS.x * (1.0 + float(prey.draw_charge_power))
		if (offset/Vector2(draw_reach,Combat.DRAW_RADIUS.y)).length_squared() <= 1:
			reach = draw_reach
	if prey.action == &"ghost_flash" and prey.elapsed >= 0.10 and prey.elapsed < prey.GHOST_FLASH_CONTACT and offset.x*face > 0 and face == -prey.facing and absf(offset.y) <= 27:
		reach = prey.GHOST_FLASH_REACH
	if prey.action == &"charge" and prey.last_frame in [1,2,3] and offset.x*face > 0 and face == -prey.facing and absf(offset.y) <= 27:
		reach = 175
	elif prey.action == &"dash_thrust" and prey.last_frame in [1,2,3] and offset.x*face > 0 and face == -prey.facing and absf(offset.y) <= 27:
		reach = prey.HITS[&"dash_thrust"][0][1]+22.0
	var depth := int(prey.SOUL_GRASP_DEPTH) if brace_vortex else 36
	if sees_draw: depth = int(Combat.DRAW_RADIUS.y)
	if prey.action == &"wave_grab" and is_instance_valid(prey.wave_victim): depth = 10
	if guard_rest <= 0 and absf(offset.x) <= reach and absf(offset.y) <= depth:
		if not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,prey.position):
			face = 1 if offset.x >= 0 else -1
			guard_left = HOLD
			return false
	return super._pursue(offset,delta)

func receive_weapon_hit(damage: int, direction: int, launch: float, source_x: float, grip := false) -> bool:
	if dead:
		return false
	if guard_left > 0 and (source_x-global_position.x)*face >= -12:
		if launch <= 0:
			block_flash = 0.14
			guard_left = minf(guard_left,0.20)
			shield_contact.emit(false)
			return false
		shield_contact.emit(true)
	return super.receive_weapon_hit(damage,direction,launch,source_x,grip)

func _stagger(launch: float) -> void:
	escort = null
	if guard_left > 0:
		guard_left = 0.0
		guard_rest = REST
	super._stagger(launch)

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	escort = null
	guard_left = 0.0
	guard_rest = REST
	super.pull_toward(offset_x)

func receive_cart_hit(amount: int, direction: int) -> void:
	escort = null
	if guard_left > 0:
		guard_left = 0
		guard_rest = REST
	super.receive_cart_hit(amount,direction)

func receive_charge_impact(amount: int, travel: Vector2) -> ChargeImpact:
	if guard_left <= 0 or airborne or pull_active:
		return super.receive_charge_impact(amount,travel)
	if travel.x*face <= -0.55:
		block_flash = 0.22
		return ChargeImpact.BRACED
	super.receive_charge_impact(amount,travel)
	if not dead: opening_left = 1.10
	return ChargeImpact.SHIELD_BROKEN

func can_catch_high_throw(height: float, direction: int) -> bool:
	return guard_left > 0 and not airborne and not pull_active and face == -direction and height <= float(get_meta("hit_height",78.0))

func _physics_process(delta: float) -> void:
	escort_rest = maxf(0,escort_rest-delta)
	guard_rest = maxf(0,guard_rest-delta)
	block_flash = maxf(0,block_flash-delta)
	var was_braced := guard_left > 0
	var previous_feet := position
	super._physics_process(delta)
	if was_braced and guard_left > 0 and position.distance_squared_to(previous_feet) > 0.01:
		escort = null
		guard_left = 0
		guard_rest = REST
	var braced := guard_left > 0
	if motion.has_clip(&"guard"):
		if braced and not dead and not airborne and hurt_left <= 0:
			motion.pose(&"guard",clampf((HOLD-guard_left)*2.8,0.0,0.58))
		return
	plate.position = art.position + Vector2(face*(25 if braced else 16),-40 if braced else -30)
	plate.rotation = face * (0.06 if braced else -0.42)
	plate.scale.x = face * (1.04 if braced else 0.72)
	plate.modulate = Color(1.75,1.65,1.35) if block_flash > 0 else Color.WHITE

func is_covering_escort() -> bool:
	return guard_left > 0 and is_instance_valid(escort) and not escort.dead and is_instance_valid(prey) and screens_ally(prey.global_position,escort)

func tell_text() -> String:
	if species == "tomb_coffer":
		if opening_left > 0: return "棺甲崩开"
		if guard_left > 0: return "合棺护身"
	if opening_left > 0: return "盾势已破"
	if is_instance_valid(intercepting) and not intercepting.is_queued_for_deletion() and hurt_left<=0 and not airborne and not pull_active: return "截弹护卫"
	if guard_left > 0 and prey.action == &"soul_grasp" and prey.soul_grasp_absorb_left > 0 and can_screen(prey.global_position,prey.facing,prey.SOUL_GRASP_PULL_RANGE,prey.SOUL_GRASP_DEPTH):
		return "架盾抗吸"
	if is_instance_valid(escort) and not escort.dead:
		if guard_left <= 0: return "护卫"
		if is_covering_escort(): return "掩护"
	return "举盾" if guard_left > 0 else super.tell_text()

func tell_color() -> Color:
	return Color("#aadeec") if guard_left > 0 else super.tell_color()

func _draw() -> void:
	super._draw()
	if dead or not is_covering_escort(): return
	var feet := to_local(escort.global_position)+Vector2(escort.pull_x,0)
	draw_dashed_line(Vector2.ZERO,feet,Color("#a6d9dc9c"),1.5,5,true)
	var badge := feet+Vector2(0,-13)
	var rim := PackedVector2Array([badge+Vector2(-5,-3),badge+Vector2(5,-3),badge+Vector2(4,2),badge+Vector2(0,5),badge+Vector2(-4,2)])
	draw_colored_polygon(rim,Color("#658593"))
	draw_polyline(rim+PackedVector2Array([rim[0]]),Color("#c2e2de"),1.5,true)
