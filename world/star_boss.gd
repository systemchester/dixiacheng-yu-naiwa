extends "res://world/boss_enemy.gd"

signal star_crossed(source_x: float)
signal stars_called
signal stars_shattered(at: Vector2)
const Loom := preload("res://world/star_loom.gd")
var loom: Loom
var star_rest := 0.0

func _ready() -> void:
	super._ready()
	counter_swing.connect(_release_stars)
	fallen.connect(_clear_stars)

func _pursue(offset: Vector2, delta: float) -> bool:
	if is_instance_valid(loom): return false
	if hp*2 <= max_hp and star_rest<=0 and pace<=0 and absf(offset.x)>=220 and absf(offset.x)<=370 and _can_wind_up():
		var pair := Loom.new()
		var center := pair.choose_center(prey.global_position,bounds,get_tree().get_nodes_in_group("dungeon_cover"))
		if center.is_finite():
			loom = pair
			loom.hero = prey
			loom.top_level = true
			add_child(loom)
			loom.global_position = center
			loom.crossed.connect(func(): star_crossed.emit(global_position.x))
			loom.finished.connect(_end_sweep)
			face = 1 if offset.x>=0 else -1
			swing_clip = &"heavy"
			swing_contact = motion.contact_phase(swing_clip)
			next_heavy = false
			counter()
			stars_called.emit()
			star_rest = 8.5
			pace = 2.25
			return false
		pair.free()
		star_rest = 0.45
	return super._pursue(offset,delta)

func _release_stars(_heavy: bool) -> void:
	if not is_instance_valid(loom) or loom.sweeping: return
	loom.release()
	recovery_left = Loom.SWEEP
	recovery_duration = recovery_left

func _clear_stars() -> void:
	if not is_instance_valid(loom): return
	loom.hide()
	loom.set_physics_process(false)
	loom.remove_from_group("star_looms")
	loom.queue_free()
	loom = null

func _end_sweep(shattered: bool, at: Vector2) -> void:
	var missed := not loom.touched
	_cancel_telegraph()
	if shattered: stars_shattered.emit(at)
	if shattered or missed:
		recovery_left = 0
		expose_opening()

func _cancel_telegraph() -> void:
	_clear_stars()
	super._cancel_telegraph()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	if is_instance_valid(loom): _cancel_telegraph()
	super.pull_toward(offset_x)

func _physics_process(delta: float) -> void:
	star_rest = maxf(0,star_rest-delta)
	super._physics_process(delta)

func tell_text() -> String:
	if is_instance_valid(loom): return "双星横扫" if loom.sweeping else "双星结阵"
	return super.tell_text()
