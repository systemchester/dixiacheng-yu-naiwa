extends "res://world/enemy.gd"

const Cover := preload("res://world/dungeon_cover.gd")
const Tank := preload("res://world/quench_tank.gd")
const SporeCap := preload("res://world/spore_cap.gd")
var spore: SporeCap
var searching_mist := false
const WINDUP := preload("res://art/sfx/caster_windup.wav")
const ARCHER_BACKSTEP_TIME := 0.48
enum Step { FREE, RETREAT, SHELTER, PEEK }
var step := Step.FREE
var shelter: Cover
var anchor := Vector2.ZERO
var corner := Vector2.ZERO
var side := 1
var time_left := 0.0
var cover_rest := 0.0
var backstep_landing := Vector2.ZERO
var chime := AudioStreamPlayer2D.new()
var seeking_lane := false
var breach_id := 0
var breach_point := Vector2.ZERO
var aiming_valve := false
const Hopper := preload("res://world/ore_hopper.gd")
var suspended_load: Hopper
var escape_memory := 0.0
var blink_rest := 0.0
var blink_destination := Vector2.INF
var blink_behind_shield := false
var echo := Sprite2D.new()
var echo_left := 0.0

func _ready() -> void:
	swing_clip = &"cast"
	melee_reach = 72.0
	super._ready()
	chime.stream = WINDUP
	chime.volume_db = -10.0
	add_child(chime)
	fallen.connect(chime.stop)
	add_child(echo)
	echo.top_level = true
	echo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	echo.hide()
	fallen.connect(echo.hide)

func counter() -> void:
	var already_casting := telegraph > 0
	super.counter()
	if not already_casting and telegraph > 0 and swing_clip == &"cast" and prey.ha_enabled: chime.play()

func ordinary_swing() -> bool:
	return swing_clip == &"attack"

func _cancel_telegraph() -> void:
	if blink_destination.is_finite():
		blink_destination = Vector2.INF
		echo.hide()
		if not dead: opening_left = maxf(opening_left,0.75)
	super._cancel_telegraph()
	breach_id = 0
	chime.stop()

func _target_obstacle(offset: Vector2) -> bool:
	if pace > 0 or absf(offset.x) < 102 or absf(offset.x) > 275 or absf(offset.y) > 50: return false
	var target: Cover = null
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for item in covers:
		if not item.blocks_segment(position,prey.position): continue
		if target: return false
		if not item is Tank and (item.get_script() != Cover or not item.barricade or item.hp > Cover.CHARGE_DAMAGE): return false
		target = item
	if not target or not _can_wind_up(): return false
	var ray := target.position-position
	var direction := 1 if ray.x >= 0 else -1
	var extent := 0.0
	if target is Tank:
		extent = target.reach_until_cover(direction,covers)
		if not target.in_lane(prey.global_position,prey.elevation,direction,extent): return false
	var entry := Bolt.footprint_entry(position,ray,target.position,target.HALF)
	for item in covers:
		if item != target and Bolt.footprint_entry(position,ray,item.position,item.HALF) <= entry: return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally != self and Bolt.enemy_entry(position,ray,ally) <= entry: return false
		if target is Tank and target.in_lane(ally.global_position+Vector2(ally.pull_x,0),ally.air_elevation,direction,extent): return false
		if is_instance_valid(suspended_load) and suspended_load.enabled and suspended_load.contains(ally.global_position+Vector2(ally.pull_x,0)): return false
	face = direction
	aim = ray.normalized()
	aiming_valve = target is Tank
	breach_point = target.position
	breach_id = target.get_instance_id()
	swing_clip = &"cast"
	swing_contact = motion.contact_phase(swing_clip)
	counter()
	pace = 3.25
	return true

func arm_bolt(bolt: Bolt) -> void:
	if cast_sidestep_left > 0:
		var flight := minf(position.distance_to(prey.position)/bolt.speed,bolt.life)
		cast_sidestep_left = maxf(cast_sidestep_left,flight*(1.0+1.0/Bolt.REFLECT_SPEED_FACTOR))
	if breach_id == 0: return
	bolt.breach_id = breach_id
	bolt.tint = Bolt.BREACH_COLOR
	breach_id = 0
	opening_left = 1.3

func _find_cover() -> void:
	var nearest := 125.0
	for item in get_tree().get_nodes_in_group("dungeon_cover"):
		# Only fixed pillars and fences provide a stable hiding place.
		if item.get_script() != Cover: continue
		var offset: Vector2 = item.position-prey.position
		if absf(offset.x) < 45 or absf(offset.y) > 64: continue
		var away := 1 if offset.x > 0 else -1
		if (position.x-prey.position.x)*away < 0: continue
		var at: Vector2 = item.position+Vector2(away*43,clampf(offset.y/absf(offset.x)*43,-12,12))
		var distance := position.distance_to(at)
		if distance >= nearest or not bounds.has_point(at) or not item.blocks_segment(prey.position,at): continue
		shelter = item
		anchor = at
		nearest = distance
		side = away
	if is_instance_valid(shelter):
		step = Step.RETREAT
		time_left = 1.65
	cover_rest = 0.25 if step == Step.FREE else 4.5

func _peek_corner() -> Vector2:
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var best := Vector2.INF
	var cost := INF
	for sign_y in [-1,1]:
		for depth in [30,44]:
			var point := Vector2(anchor.x,shelter.position.y+sign_y*depth)
			if not bounds.has_point(point) or absf(point.y-prey.position.y) > 50: continue
			if Combat.blocked(covers,point,prey.position): continue
			var distance := position.distance_to(point)
			if distance < cost:
				best = point
				cost = distance
	return best

func _leave_cover() -> void:
	step = Step.FREE
	shelter = null

func _walk(goal: Vector2, delta: float, speed_factor := 1.0) -> void:
	# A fire, a charging ally or a healing ward can divert the caster mid-retreat.
	if step != Step.FREE and not goal.is_equal_approx(corner if step == Step.PEEK else anchor):
		_leave_cover()
	super._walk(goal,delta,speed_factor)

func _pursue(offset: Vector2, delta: float) -> bool:
	if species == "crypt_wraith" and hurt_left <= 0 and (dodge_left > 0 or get_tree().has_group("dodgeable_waves")):
		var start := global_position
		var was_ready := dodge_rest <= 0
		if _dodge_blade(offset, delta, true):
			face = 1 if offset.x > 0 else -1
			if was_ready and dodge_left > 0:
				_place_echo(start, 0.50)
				echo.flip_h = face > 0
				echo_left = 0.24
			return true
	if _obscured(position,prey.position):
		searching_mist = true
		_leave_cover()
		return _seek_firing_lane(delta)
	if escape_memory > 0 and _answer_pressure(offset): return false
	if cast_sidestep_left > 0: return super._pursue(offset,delta)
	if species == "grave_bow" and dodge_rest <= 0 and hurt_left <= 0 and step == Step.FREE and absf(offset.x) < 78 and absf(offset.y) < 36:
		var target_side := 1 if offset.x >= 0 else -1
		var landing := position - Vector2(target_side * 78, 0)
		if bounds.has_point(landing) and _blink_space_free(get_parent().to_global(landing)):
			face = target_side
			backstep_landing = landing
			retreat_left = ARCHER_BACKSTEP_TIME
			dodge_rest = 4.0
			return false
	if step == Step.FREE and _target_obstacle(offset): return false
	if step == Step.FREE and cover_rest <= 0 and absf(offset.x) < 120 and absf(offset.y) < 43:
		_find_cover()
	if step != Step.FREE:
		time_left -= delta
		if not is_instance_valid(shelter) or shelter.hp <= 0 or time_left <= 0 or (shelter.position.x-prey.position.x)*side <= 10:
			_leave_cover()
		elif step == Step.SHELTER and not shelter.blocks_segment(prey.position,position):
			_leave_cover()
	match step:
		Step.RETREAT:
			if position.distance_to(anchor) > 4:
				face = 1 if anchor.x > position.x else -1
				_walk(anchor,delta,1.32)
				return true
			step = Step.SHELTER
			time_left = 1.10
			face = -side
			return false
		Step.SHELTER:
			if time_left > 0.72 or pace > 0.45: return false
			corner = _peek_corner()
			if corner.is_finite():
				step = Step.PEEK
				time_left = 1.05
				return false
			_leave_cover()
		Step.PEEK:
			if position.distance_to(corner) > 2:
				_walk(corner,delta,1.16)
				return true
			if pace > 0: return false
			_leave_cover()
	if pace <= 0 and tactic_rest <= 0 and _choose_ground_spell(offset): return false
	if pace <= 0 and absf(offset.x) <= 275 and absf(offset.y) <= 50 and _ally_in_line(position):
		return _seek_firing_lane(delta)
	return super._pursue(offset,delta)

func _retreat(delta: float) -> void:
	if species == "grave_bow":
		_walk(backstep_landing, delta, 2.4)
	else:
		super._retreat(delta)

func _remember_interruption() -> void:
	if telegraph > 0 and swing_clip == &"cast" and blink_rest <= 0:
		escape_memory = 3.5

func _blink_space_free(site: Vector2) -> bool:
	if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,site,6): return false
	if Evasion.unsafe_site(site,get_tree().get_nodes_in_group(Evasion.WARNING_GROUP),0.24): return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self or ally.dead: continue
		if ally.get_script() == get_script() and ally.blink_destination.is_finite():
			if ((ally.blink_destination-site)/Vector2(32,20)).length_squared() < 1: return false
		if ally.air_elevation > 40: continue
		var feet: Vector2 = ally.global_position + Vector2(ally.pull_x,0)
		if ((feet-site)/Vector2(32,20)).length_squared() < 1: return false
	return prey.elevation > 40 or ((prey.global_position-site)/Vector2(30,21)).length_squared() >= 1

func _shield_retreat(away: int) -> Vector2:
	var best := Vector2.INF
	var max_distance := Vector2(78,44).length_squared()
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for guard in get_tree().get_nodes_in_group("shield_bearers"):
		if guard.guard_left <= TELEGRAPH_TIME or not guard.can_screen(prey.global_position,away,220): continue
		var site: Vector2 = guard.global_position+Vector2(away*42,0)
		var distance := global_position.distance_squared_to(site)
		if distance > max_distance or (site.x-global_position.x)*away < 24: continue
		if not bounds.has_point(get_parent().to_local(site)) or Combat.blocked(covers,prey.global_position,guard.global_position): continue
		if not guard.screens_feet(prey.global_position,site) or not _blink_space_free(site): continue
		max_distance = distance
		best = site
	return best

func _answer_pressure(offset: Vector2) -> bool:
	if absf(offset.x)>125 or absf(offset.y)>42 or has_super_armor() or not _can_wind_up(): return false
	var away := -1 if offset.x > 0 else 1
	var depth := 1 if position.y < bounds.get_center().y else -1
	escape_memory = 0.0
	blink_destination = _shield_retreat(away)
	blink_behind_shield = blink_destination.is_finite()
	if not blink_behind_shield:
		for side_y in [depth,-depth]:
			var local_site := position + Vector2(away*78,side_y*44)
			if not bounds.has_point(local_site): continue
			var site: Vector2 = get_parent().to_global(local_site)
			if _blink_space_free(site):
				blink_destination = site
				break
	if blink_destination.is_finite():
		_leave_cover()
		blink_rest = 7.0
		swing_clip = &"cast"
		swing_contact = motion.contact_phase(swing_clip)
		counter()
		return true
	# 两个退路都被封时，朝玩家当前一侧挥击。出手后不再转向。
	face = -away
	if not melee_reaches(prey.global_position,prey.elevation): return false
	if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position): return false
	_leave_cover()
	swing_clip = &"attack"
	swing_contact = motion.contact_phase(swing_clip)
	counter()
	pace = 2.25
	return true

func _place_echo(site: Vector2, opacity: float) -> void:
	echo.texture = art.texture
	echo.offset = art.offset
	echo.flip_h = art.flip_h
	echo.global_transform = art.global_transform
	echo.global_position += site-global_position
	echo.modulate = Color(0.72,0.58,1.0,opacity)
	echo.show()

func release_blink() -> bool:
	if not blink_destination.is_finite(): return false
	var site := blink_destination
	blink_destination = Vector2.INF
	chime.stop()
	if not _blink_space_free(site):
		echo.hide()
		recovery_left = 0
		opening_left = 0.85
	else:
		_place_echo(global_position,0.50)
		echo_left = 0.24
		global_position = site
		face = 1 if prey.global_position.x > site.x else -1
		recovery_left = 0.35
		recovery_duration = recovery_left
	pace = maxf(pace,1.0)
	return true

func _choose_ground_spell(offset: Vector2) -> bool:
	if species in ["court_pistol","court_iris"] or offset.length() > 310: return false
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,global_position,prey.global_position): return false
	var frost_reach: Vector2 = MarkedAttack.RADII[MarkedAttack.Kind.FROST]
	var approaching := prey.velocity.dot(-offset.normalized()) > 100
	if (offset/frost_reach).length_squared() <= 1 or (approaching and offset.length() < 125):
		return _prepare_mark(MarkedAttack.Kind.FROST,global_position)
	if offset.length() < 100: return false
	var crossing := absf(prey.velocity.y) > 45
	if prey.action == &"guard" or crossing or _ally_in_line(position):
		var lead := (prey.velocity*0.28).limit_length(50) if crossing else Vector2.ZERO
		return _prepare_mark(MarkedAttack.Kind.EMBER,prey.global_position+lead)
	return false

func _ally_in_line(from: Vector2) -> bool:
	var ray := prey.global_position-from
	var hero_entry := Bolt.footprint_entry(from,ray,prey.global_position,Bolt.HERO_HALF)
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally != self and Bolt.enemy_entry(from,ray,ally) <= hero_entry: return true
	return false

func _obscured(from: Vector2, to: Vector2) -> bool:
	return is_instance_valid(spore) and spore.obscures(from,to)

func _seek_firing_lane(delta: float) -> bool:
	seeking_lane = true
	face = 1 if prey.position.x > position.x else -1
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var best := Vector2.INF
	var cost := INF
	for x in [position.x,prey.position.x-face*108,prey.position.x+face*108]:
		for depth in [-48,48]:
			var point := Vector2(x,clampf(prey.position.y+depth,bounds.position.y,bounds.end.y))
			var distance := position.distance_squared_to(point)
			if point.x < bounds.position.x or point.x > bounds.end.x or distance >= cost: continue
			if _obscured(point,prey.position): continue
			if Combat.blocked(covers,point,prey.position) or _ally_in_line(point): continue
			cost = distance
			best = point
	if not best.is_finite():
		if not searching_mist: return false
		# Hold the nearest dry bank when the target is inside the cloud.
		var bank := 1 if position.y>=spore.position.y else -1
		best = (spore.position+Vector2(-face*(SporeCap.RADIUS.x+36),bank*(SporeCap.RADIUS.y+14))).clamp(bounds.position,bounds.end)
	_walk(best,delta,1.18)
	return true

func _physics_process(delta: float) -> void:
	seeking_lane = false
	searching_mist = false
	if telegraph>0 and swing_clip==&"cast" and _obscured(position,breach_point if breach_id else prey.position):
		_cancel_telegraph()
		pace = 0.45
	cover_rest = maxf(0,cover_rest-delta)
	escape_memory = maxf(0,escape_memory-delta)
	blink_rest = maxf(0,blink_rest-delta)
	if echo_left > 0:
		echo_left = maxf(0,echo_left-delta)
		echo.modulate.a = 0.5*echo_left/0.24
		if echo_left <= 0: echo.hide()
	super._physics_process(delta)
	if species == "grave_bow" and retreat_left > 0 and not dead and not pull_active and motion.state in [&"idle", &"walk"]:
		motion.pose(&"backstep", 1.0 - retreat_left / ARCHER_BACKSTEP_TIME)
	if blink_destination.is_finite():
		_place_echo(blink_destination,0.70-0.28*telegraph/TELEGRAPH_TIME)

func _stagger(launch: float) -> void:
	_remember_interruption()
	_leave_cover()
	super._stagger(launch)

func receive_cart_hit(amount: int, direction: int) -> void:
	_leave_cover()
	super.receive_cart_hit(amount,direction)

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	_remember_interruption()
	_leave_cover()
	super.pull_toward(offset_x)

func tell_text() -> String:
	if telegraph > 0 and ordinary_swing(): return "逼退挥击"
	if blink_destination.is_finite(): return "移形至盾后" if blink_behind_shield else "准备移形"
	if searching_mist: return "绕开孢雾"
	if breach_id != 0: return "瞄准水阀" if aiming_valve else "瞄准残栅"
	if seeking_lane: return "寻找射角"
	if step == Step.RETREAT: return "寻找掩体"
	if step == Step.SHELTER: return "隐蔽"
	if step == Step.PEEK: return "探身"
	return super.tell_text()

func _draw() -> void:
	super._draw()
	if not dead and blink_destination.is_finite():
		var site := to_local(blink_destination)
		draw_dashed_line(Vector2.ZERO,site,Color(0.72,0.58,1,0.65),1.5,5,true)
		draw_set_transform(site,0,Vector2(1,0.52))
		var radius := 22+10*telegraph/TELEGRAPH_TIME
		draw_arc(Vector2.ZERO,radius,0,TAU,36,Color(0.18,0.08,0.28,0.9),4,true)
		draw_arc(Vector2.ZERO,radius,0,TAU,36,Color(0.85,0.72,1),2,true)
		draw_set_transform(Vector2.ZERO)
	if dead or breach_id == 0: return
	var mark := to_local(breach_point)+Vector2.UP*23
	draw_dashed_line(Vector2(face*20,-48),mark,Bolt.BREACH_COLOR,1.5,7,true)
	draw_arc(mark,8+9*telegraph/TELEGRAPH_TIME,0,TAU,28,Bolt.BREACH_COLOR,2,true)
