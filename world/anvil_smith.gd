extends "res://world/enemy.gd"

signal hammer_landed
const Wave := preload("res://world/anvil_wave.gd")
const Cart := preload("res://world/mine_cart.gd")
const Hopper := preload("res://world/ore_hopper.gd")
const COPPER := Color("#ffbc78")
const CLANG := preload("res://art/sfx/anvil_strike.wav")
var hammer := Node2D.new()
var cart: Cart
var hopper: Hopper
var aiming_at_cart := false
var seeking_cart := false
var ramming_cart := false

func _ready() -> void:
	super._ready()
	add_child(hammer)
	hammer.draw.connect(_draw_hammer)
	fallen.connect(hammer.hide)
	counter_swing.connect(_slam)

func _pursue(offset: Vector2, delta: float) -> bool:
	face = 1 if offset.x >= 0 else -1
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if _should_trip_hopper(covers):
		var direction := signi(roundi(hopper.trip.x-cart.position.x))
		var stand := cart.position-Vector2(direction*66,0)
		if absf(position.x-stand.x) > 14 or absf(position.y-stand.y)>7:
			seeking_cart = true
			_walk(stand,delta,1.23)
			return true
		if pace <= 0 and _can_wind_up():
			face = direction
			aiming_at_cart = true
			_raise_hammer()
		return false
	var clear := not Combat.blocked(covers,position,prey.position)
	var in_lane := absf(offset.x) <= Wave.REACH-18 and absf(offset.y) <= Wave.DEPTH
	if in_lane and pace <= 0 and _can_wind_up() and (clear or _can_roll_cart(covers,offset.x)):
		ramming_cart = not clear
		_raise_hammer()
		return false
	var goal := prey.position-Vector2(face*110,0) if clear else prey.position
	_walk(goal,delta)
	return true

func _raise_hammer() -> void:
	swing_clip = &"attack"
	swing_contact = motion.contact_phase(swing_clip)
	counter()
	pace = 2.95

func _should_trip_hopper(covers: Array) -> bool:
	if not is_instance_valid(hopper) or hopper.state != Hopper.State.LOADED or not is_instance_valid(cart) or cart.speed != 0: return false
	if not hopper.contains(prey.position) or position.distance_to(cart.position)>235: return false
	var travel := Vector2(hopper.trip.x-cart.position.x,0)
	var reach := pow(Cart.push_speed(Wave.IMPULSE),2)/(2*Cart.FRICTION)
	if absf(travel.x)<1 or absf(travel.x)>reach: return false
	var runup := cart.position-Vector2(signf(travel.x)*66,0)
	if not bounds.has_point(runup): return false
	for cover in covers:
		if cover == cart: continue
		if cover.blocks_segment(runup,cart.position,6) or is_finite(Bolt.footprint_entry(cart.position,travel,cover.position,cart.HALF+cover.HALF)): return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self: continue
		var feet: Vector2 = ally.position+Vector2(ally.pull_x,0)
		if hopper.contains(feet): return false
		if ally.air_elevation < 48 and is_finite(Bolt.footprint_entry(cart.position,travel,feet,cart.HALF+Vector2(14,9))): return false
	return true

func _can_roll_cart(covers: Array, distance_x: float) -> bool:
	var nearest := INF
	var obstacle: Node2D
	for cover in covers:
		var entry := Wave.Bolt.footprint_entry(position,Vector2(distance_x,0),cover.position,cover.HALF)
		if entry < nearest:
			nearest = entry
			obstacle = cover
	if not obstacle is Cart: return false
	var to_hero: Vector2 = prey.position-obstacle.position
	var travel: float = to_hero.x*face-obstacle.HALF.x-19
	if travel<obstacle.MIN_RUN or absf(to_hero.y)>18: return false
	if absf(obstacle.projected_travel(face*Cart.push_speed(Wave.IMPULSE)))<travel: return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally==self or ally.air_elevation>=Cart.HEIGHT: continue
		var feet: Vector2 = ally.position+Vector2(ally.pull_x,0)
		var ahead: float = (feet.x-obstacle.position.x)*face
		if ahead>0 and ahead-obstacle.HALF.x-14<=travel and absf(feet.y-obstacle.position.y)<=obstacle.HALF.y+9:
			return false
	return true

func _slam(_heavy: bool) -> void:
	ramming_cart = false
	aiming_at_cart = false
	regroup_side = 0
	recovery_left = 0.85
	recovery_duration = recovery_left
	if is_inside_tree() and get_parent() != null:
		EnemyAttackFx.spawn_burst(get_parent(), global_position + Vector2(face * 34.0, 0.0), Vector2(56.0, 22.0), COPPER, 2)
	hammer_landed.emit()

func ordinary_swing() -> bool:
	return false

func _cancel_telegraph() -> void:
	ramming_cart = false
	aiming_at_cart = false
	super._cancel_telegraph()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	_cancel_telegraph()
	super.pull_toward(offset_x)

func _physics_process(delta: float) -> void:
	seeking_cart = false
	super._physics_process(delta)
	hammer.queue_redraw()

func _draw_hammer() -> void:
	var swing := -0.48
	if telegraph > 0:
		var progress := 1-telegraph/TELEGRAPH_TIME
		swing = lerpf(-0.48,-2.5,clampf(progress*2.0,0,1))
		if progress > 0.77:
			swing = lerpf(-2.5,0.83,pow((progress-0.77)/0.23,2))
	elif recovery_left > 0:
		swing = lerpf(0.83,-0.48,clampf(1.2*(1-recovery_left/recovery_duration)-0.2,0,1))
	var pivot := art.position+Vector2(face*12,-32)
	hammer.draw_set_transform(pivot,swing*face,Vector2(face,1))
	hammer.draw_texture_rect(preload("res://art/field_props/hammer.webp"),Rect2(-7,-13,52,27),false)

func tell_text() -> String:
	if ramming_cart and telegraph>0: return "震锤推车 · 空格 跳"
	if aiming_at_cart: return "推车卸矿"
	if seeking_cart: return "绕向矿车"
	if telegraph > 0: return "震地锤"
	return "收锤" if recovery_left > 0 else super.tell_text()

func tell_color() -> Color:
	return COPPER

func _draw() -> void:
	super._draw()
	if dead: return
	if telegraph > 0:
		var prog := 1.0 - clampf(telegraph / maxf(windup_time(), 0.01), 0.0, 1.0)
		draw_set_transform(Vector2.ZERO,0,Vector2(face,1))
		draw_rect(Rect2(0,-Wave.DEPTH,Wave.REACH,Wave.DEPTH*2),Color("#e5874428"))
		draw_rect(Rect2(0,-Wave.DEPTH,Wave.REACH * prog,Wave.DEPTH*2),Color("#ffaa6130"))
		for side in [-1,1]:
			draw_dashed_line(Vector2(0,side*Wave.DEPTH),Vector2(Wave.REACH,side*Wave.DEPTH),Color("#e8a866ad"),1.5,8)
		for k in 3:
			var cx := Wave.REACH * fposmod(prog + float(k) / 3.0, 1.0)
			draw_polyline(PackedVector2Array([Vector2(cx - 8, -7), Vector2(cx, 0), Vector2(cx - 8, 7)]), Color("#ffdca3bb"), 2.0, true)
