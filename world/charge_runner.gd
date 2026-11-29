extends "res://world/enemy.gd"

const SET_DISTANCE := 124.0
const MISS_OPENING := 0.8
const SCRAPE := preload("res://art/sfx/charge_scrape.wav")
const FOOTFALLS := preload("res://art/sfx/charge_footfalls.wav")
var watched_feet := Vector2.INF
var wake_rush := false
@onready var steps: AudioStreamPlayer2D = $Steps

func _ready() -> void:
	super._ready()
	counter_swing.connect(func(_heavy: bool): _play_steps(FOOTFALLS))
	fallen.connect(steps.stop)

func _play_steps(clip: AudioStream) -> void:
	if prey.ha_enabled:
		steps.stream = clip
		steps.play()

func has_super_armor() -> bool:
	if species == "cinder_pugilist" and hp * 2 <= max_hp and rush_left > 0 and opening_left <= 0 and not dead:
		return true
	return super.has_super_armor()

func counter() -> void:
	var was_ready := telegraph <= 0
	super.counter()
	if was_ready and telegraph > 0: _play_steps(SCRAPE)

func _pursue(offset: Vector2, delta: float) -> bool:
	if prey.action in [&"down",&"rebound"]:
		return _watch_player(offset,delta)
	if prey.has_grab_protection() and prey.elapsed >= 0.22:
		if not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,prey.position):
			return _watch_player(offset,delta)
		watched_feet = Vector2.INF
	if watched_feet.is_finite():
		var mark := watched_feet
		watched_feet = Vector2.INF
		if _can_wind_up() and _clear_approach(mark):
			aim = position.direction_to(mark)
			face = 1 if aim.x >= 0 else -1
			swing_clip = &"heavy"
			swing_contact = motion.contact_phase(swing_clip)
			wake_rush = true
			counter()
			pace = 2.9
			return false
		pace = maxf(pace,0.55)
	return super._pursue(offset,delta)

func _clear_approach(mark: Vector2) -> bool:
	if not _breachable_lane(get_tree().get_nodes_in_group("dungeon_cover"),mark): return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self or ally.air_elevation >= 53: continue
		if is_finite(_rush_entry(position,mark,ally.position+Vector2(ally.pull_x,0))): return false
	return true

func _watch_player(offset: Vector2, delta: float) -> bool:
	face = 1 if offset.x >= 0 else -1
	if pace <= 0 and absf(offset.x) >= 90 and absf(offset.x) <= 160 and absf(offset.y) <= 44 and _clear_approach(prey.position):
		watched_feet = prey.position
		return false
	watched_feet = Vector2.INF
	var goal := prey.position-Vector2(face*SET_DISTANCE,0)
	if absf(goal.x-clampf(goal.x,bounds.position.x,bounds.end.x)) > 36:
		goal.x = prey.position.x+face*SET_DISTANCE
	# A friend or pillar already owns the direct lane. Look for a diagonal run-up.
	if absf(offset.x) >= 86 and not _clear_approach(prey.position):
		var side := 1 if prey.position.y < bounds.get_center().y else -1
		goal.y += side*40
	_walk(goal,delta)
	return true

func _rush(delta: float) -> bool:
	var collided := super._rush(delta)
	if collided: steps.stop()
	if rush_left <= 0:
		if (wake_rush or species == "sluice_golem") and not rush_hit and not collided:
			recovery_left = 0
			opening_left = OPENING_DURATION if species == "sluice_golem" else MISS_OPENING
		wake_rush = false
	return collided

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if species == "sluice_golem" and opening_left > 0 and not dead and not airborne and not pull_active and hurt_left <= 0:
		# Brace on impact, hold the low pose, then straighten as the opening closes.
		var progress := 1.0 - clampf(opening_left / OPENING_DURATION, 0.0, 1.0)
		motion.pose(&"hurt", minf(progress * 2.5, 0.55) + 0.45 * smoothstep(0.68, 1.0, progress))

func _cancel_telegraph() -> void:
	watched_feet = Vector2.INF
	wake_rush = false
	steps.stop()
	super._cancel_telegraph()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	if wake_rush or watched_feet.is_finite():
		_cancel_telegraph()
		rush_left = 0
	super.pull_toward(offset_x)

func tell_text() -> String:
	if watched_feet.is_finite(): return "守候抛投" if prey.has_grab_protection() else "守候起身"
	if wake_rush and telegraph > 0: return "截击 · 已锁线"
	return super.tell_text()

func _draw() -> void:
	super._draw()
	if dead or not watched_feet.is_finite(): return
	var at := watched_feet-position
	draw_dashed_line(Vector2.ZERO,at,Color("#ffe2a9ab"),1.6,8,true)
	draw_set_transform(at,0,Vector2(1,0.4))
	draw_arc(Vector2.ZERO,18,0,TAU,32,Color("#ffdf9d"),2,true)
