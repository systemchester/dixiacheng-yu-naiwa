extends "res://world/mirror_adept.gd"

const Screen := preload("res://world/moon_screen.gd")
var screen: Screen
var focusing := false
signal core_countered

func _ready() -> void:
	super._ready()
	if is_instance_valid(screen): screen.broken.connect(_core_broken)
	fallen.connect(_release_focus)

func _can_shatter() -> bool:
	if not is_instance_valid(screen) or screen.hp<=0 or not screen.reaches(prey.global_position,prey.elevation): return false
	if global_position.distance_to(screen.global_position)>REACH or not _clip(global_position,screen.global_position,screen).is_equal_approx(screen.global_position): return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if screen.reaches(ally.global_position+Vector2(ally.pull_x,0),ally.air_elevation): return false
	return true

func _pursue(offset: Vector2, delta: float) -> bool:
	if pace>0 or not _can_wind_up() or not _can_shatter(): return super._pursue(offset,delta)
	face = 1 if screen.position.x>=position.x else -1
	ray = PackedVector2Array([position,screen.position])
	swing_clip = &"cast"
	swing_contact = motion.contact_phase(swing_clip)
	counter()
	focusing = true
	screen.focus(self)
	pace = 3.4
	if prey.ha_enabled:
		audio.stream = preload("res://art/sfx/caster_windup.wav")
		audio.play()
	return false

func _release_focus() -> void:
	if focusing and is_instance_valid(screen): screen.focus(null)
	focusing = false

func _cancel_telegraph() -> void:
	_release_focus()
	super._cancel_telegraph()

func _core_broken() -> void:
	if not focusing: return
	_cancel_telegraph()
	opening_left = OPENING_DURATION
	core_countered.emit()

func _fire(heavy: bool) -> void:
	if not focusing:
		super._fire(heavy)
		return
	_release_focus()
	regroup_side = 0
	recovery_left = 0.78
	recovery_duration = recovery_left
	flare_left = FLARE
	ray[1] = _clip(position,screen.position,screen)
	if not ray[1].is_equal_approx(screen.position): return
	var catches_hero := screen.reaches(prey.global_position,prey.elevation)
	screen.strike(screen.hp)
	if prey.ha_enabled:
		audio.stream = preload("res://art/sfx/mirror_ray.wav")
		audio.play()
	if catches_hero: ray_hit.emit(screen.global_position.x)

func tell_text() -> String:
	return "碎镜 · J 破晶" if focusing else super.tell_text()

func _draw_lens() -> void:
	lens.draw_texture_rect(preload("res://art/field_props/wand.webp"),Rect2(-13,-23,30,45),false)
