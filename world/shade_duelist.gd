extends "res://world/enemy.gd"

signal crosscut_hit(source_x: float)
enum Feint { NONE, MARK, CUT }
const RIM := Color("#b4f5fc")
const REACH := 96.0
const DEPTH := 22.0
var feint := Feint.NONE
var rest := 0.0
var landing := Vector2.ZERO
var advance_side := 1
var ghost := Sprite2D.new()
var ghost_left := 0.0
var blade := Node2D.new()
var accent := AudioStreamPlayer2D.new()

func _ready() -> void:
	super._ready()
	add_child(ghost)
	ghost.top_level = true
	ghost.hide()
	add_child(blade)
	blade.draw.connect(_draw_blade)
	add_child(accent)
	fallen.connect(_clear_art)

func _clear_art() -> void:
	feint = Feint.NONE
	ghost.hide()
	blade.hide()
	accent.stop()

func _can_cross(to: Vector2) -> bool:
	if not bounds.grow(-4).has_point(to): return false
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if cover.blocks_segment(position,to,8): return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally != self and ((ally.position-to)/Vector2(32,19)).length_squared() < 1: return false
	return true

func _pursue(offset: Vector2, delta: float) -> bool:
	var drawing_blade: bool = prey.action == &"ghost_slash" and prey.elapsed >= 0.22 and prey.ghost_release_at < 0 and offset.x*prey.facing < 0
	if rest <= 0 and pace <= 0 and absf(offset.x) >= 36 and absf(offset.x) <= 140 and absf(offset.y) <= DEPTH and (drawing_blade or prey.is_guarding_from(global_position.x)):
		var side := 1 if offset.x > 0 else -1
		var destination: Vector2 = prey.position+Vector2(side*56,0)
		if _can_cross(destination) and _can_wind_up():
			advance_side = side
			landing = destination
			face = side
			feint = Feint.MARK
			rest = 4.6
			pace = 2.4
			_windup(&"cast")
			_sound(preload("res://art/sfx/caster_windup.wav"),1.30,-14)
			return false
	return super._pursue(offset,delta)

func _windup(clip: StringName) -> void:
	swing_clip = clip
	swing_contact = motion.contact_phase(clip)
	counter()

func _sound(clip: AudioStream, pitch: float, db: float) -> void:
	if not prey.ha_enabled: return
	accent.stream = clip
	accent.pitch_scale = pitch
	accent.volume_db = db
	accent.play()

func release_feint() -> void:
	regroup_side = 0
	if feint == Feint.MARK:
		if not _can_cross(landing):
			_finish()
			return
		ghost.texture = art.texture
		ghost.offset = art.offset
		ghost.flip_h = art.flip_h
		ghost.global_transform = art.global_transform
		ghost.modulate = Color("#a0d8ff80")
		ghost_left = TELEGRAPH_TIME
		ghost.show()
		position = landing
		face = -advance_side
		feint = Feint.CUT
		_windup(&"attack")
		_sound(preload("res://art/swing.wav"),1.32,-13)
		return
	var offset: Vector2 = prey.position-position
	var forward := offset.x*face
	if forward >= 0 and forward <= REACH and absf(offset.y) <= DEPTH:
		if not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,prey.position):
			crosscut_hit.emit(global_position.x)
	EnemyAttackFx.spawn_melee_slash(get_tree().current_scene, global_position + Vector2(0.0, -42.0), face, REACH, RIM, true)
	FlashFx.spawn(get_tree().current_scene,5,global_position+Vector2(face*43,-43),face,1.6,0.17,RIM)
	_finish()

func _finish() -> void:
	feint = Feint.NONE
	ghost.hide()
	ghost_left = 0
	recovery_left = 0.32
	recovery_duration = recovery_left
	opening_left = 0.95

func _cancel_telegraph() -> void:
	super._cancel_telegraph()
	if feint == Feint.NONE: return
	feint = Feint.NONE
	ghost_left = 0
	ghost.hide()
	accent.stop()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	if feint != Feint.NONE: _cancel_telegraph()
	super.pull_toward(offset_x)

func _physics_process(delta: float) -> void:
	rest = maxf(0,rest-delta)
	super._physics_process(delta)
	if dead: return
	if ghost_left > 0:
		ghost_left = maxf(0,ghost_left-delta)
		ghost.modulate.a = 0.57*ghost_left/TELEGRAPH_TIME
		ghost.visible = ghost_left > 0
	blade.position = art.position+Vector2(face*15,-38)
	blade.scale.x = face
	blade.rotation = face*(-0.85 if feint == Feint.CUT else -0.18)

func tell_text() -> String:
	if feint == Feint.MARK: return "虚步换位"
	if feint == Feint.CUT: return "背后回斩"
	return super.tell_text()

func tell_color() -> Color:
	return RIM if feint != Feint.NONE else super.tell_color()

func ordinary_swing() -> bool:
	return feint == Feint.NONE and super.ordinary_swing()

func _draw_blade() -> void:
	blade.draw_texture_rect(preload("res://art/field_props/blade.webp"),Rect2(-8,-24,40,42),false)

func _draw() -> void:
	super._draw()
	if dead or feint == Feint.NONE: return
	if feint == Feint.MARK:
		var mark := to_local(landing)
		draw_dashed_line(Vector2.ZERO,mark,Color("#abddf1b3"),1.6,8)
		draw_set_transform(mark,0,Vector2(1,0.40))
		draw_arc(Vector2.ZERO,23,0,TAU,32,RIM,2.5,true)
		draw_set_transform(Vector2.ZERO)
	else:
		var stripe := Rect2(Vector2(0.0 if face>0 else -REACH,-DEPTH),Vector2(REACH,2*DEPTH))
		draw_rect(stripe,Color("#80cce82b"))
		draw_rect(stripe,Color("#c5f5edb8"),false,1.5)
		for x in [22,49,76]:
			var tip := Vector2(face*x,0)
			draw_polyline(PackedVector2Array([tip+Vector2(-face*7,-5),tip,tip+Vector2(-face*7,5)]),RIM,2,true)
