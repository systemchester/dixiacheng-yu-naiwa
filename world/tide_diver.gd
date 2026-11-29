extends "res://world/enemy.gd"

signal surfaced(from_x: float)
signal grate_caught
const Grate := preload("res://world/drain_grate.gd")
const FOAM := Grate.FOAM
const STRIKE := Vector2(55,25)
const SWIM_SPEED := 335.0
enum Dive { READY, SINK, SWIM, RISE }
var dive := Dive.READY
var landing := Vector2.ZERO
var detour := Vector2.INF
var grate: Grate
var knows_grate := false
var dive_rest := 0.0
var rise_left := 0.0
var ripple := 0.0
var spray := 0.0
var spear := Node2D.new()
var water := AudioStreamPlayer2D.new()

func _ready() -> void:
	super._ready()
	add_child(spear)
	spear.draw.connect(_draw_spear)
	add_child(water)
	counter_swing.connect(_submerge)
	fallen.connect(_leave_water)
	fallen.connect(spear.hide)

func _pursue(offset: Vector2, delta: float) -> bool:
	if dive!=Dive.READY: return false
	if dive_rest<=0 and pace<=0 and absf(offset.x)>=105 and absf(offset.x)<=268 and absf(offset.y)<=94 and _can_wind_up():
		var predicted := (prey.position+(prey.velocity*0.20).limit_length(34)).clamp(bounds.position,bounds.end)
		var covers := get_tree().get_nodes_in_group("dungeon_cover")
		detour = Vector2.INF
		if knows_grate and _grate_entry(position,predicted)<INF:
			detour = _pass_grate(predicted,covers)
			if not detour.is_finite():
				dive_rest = 1.4
				return super._pursue(offset,delta)
		if not Combat.blocked(covers,position,detour if detour.is_finite() else predicted):
			dive = Dive.SINK
			landing = predicted
			face = 1 if offset.x>=0 else -1
			swing_clip = &"attack"
			swing_contact = motion.contact_phase(swing_clip)
			dive_rest = 5.0
			pace = 2.2
			counter()
			return false
	return super._pursue(offset,delta)

func _grate_entry(a: Vector2,b: Vector2) -> float:
	if not is_instance_valid(grate): return INF
	return Bolt.footprint_entry(a,b-a,grate.position,Grate.HALF)

func _pass_grate(goal: Vector2,covers: Array) -> Vector2:
	var best := Vector2.INF
	var length := INF
	for side in [-1,1]:
		for depth in [31,49,68]:
			var bend := grate.position+Vector2(0,side*depth)
			var distance := position.distance_to(bend)+bend.distance_to(goal)
			if not bounds.has_point(bend) or distance>=length or _grate_entry(position,bend)<INF or _grate_entry(bend,goal)<INF: continue
			if Combat.blocked(covers,position,bend) or Combat.blocked(covers,bend,goal): continue
			best = bend
			length = distance
	return best

func ordinary_swing() -> bool:
	return dive==Dive.READY and super.ordinary_swing()

func _sound_water(clip: AudioStream,pitch: float) -> void:
	if prey.ha_enabled:
		water.stream = clip
		water.pitch_scale = pitch
		water.volume_db = -10
		water.play()

func _submerge(_heavy: bool) -> void:
	if dive!=Dive.SINK: return
	dive = Dive.SWIM
	regroup_side = 0
	art.hide()
	spear.hide()
	shadow.hide()
	_sound_water(preload("res://art/sfx/dive_plunge.wav"),1.0)

func _leave_water() -> void:
	dive = Dive.READY
	detour = Vector2.INF
	art.show()
	shadow.show()
	spear.show()

func _cancel_telegraph() -> void:
	if dive!=Dive.READY: _leave_water()
	super._cancel_telegraph()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	if dive!=Dive.READY: _cancel_telegraph()
	super.pull_toward(offset_x)

func _swim(delta: float) -> void:
	var goal := detour if detour.is_finite() else landing
	var next := position.move_toward(goal,SWIM_SPEED*delta)
	var fixture := _grate_entry(position,next)
	var solid := INF
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		solid = minf(solid,Bolt.footprint_entry(position,next-position,cover.position,cover.HALF+Vector2(6,4)))
	if minf(fixture,solid)<INF:
		position = position.lerp(next,minf(fixture,solid))
		_leave_water()
		recovery_left = 0
		opening_left = 1.1
		spray = 0.34
		if fixture<=solid:
			knows_grate = true
			grate.flush()
			grate_caught.emit()
		_sound_water(preload("res://art/sfx/dive_plunge.wav"),0.80)
		return
	position = next
	if position.is_equal_approx(goal):
		if detour.is_finite(): detour=Vector2.INF
		else:
			dive = Dive.RISE
			rise_left = 0.32

func _breach() -> void:
	_leave_water()
	spray = 0.34
	if is_inside_tree() and get_parent() != null:
		EnemyAttackFx.spawn_burst(get_parent(), global_position, STRIKE, FOAM, 2)
		EnemyAttackFx.spawn_melee_slash(get_parent(), global_position + Vector2(0.0, -34.0), face, STRIKE.x * 1.15, FOAM, false)
	_sound_water(preload("res://art/sfx/dive_plunge.wav"),1.24)
	if ((prey.position-position)/STRIKE).length_squared()<=1:
		surfaced.emit(position.x-face*24)
		recovery_left = 0.45
		recovery_duration = recovery_left
	else:
		opening_left = 0.85
	pace = 1.55

func _physics_process(delta: float) -> void:
	dive_rest = maxf(0,dive_rest-delta)
	spray = maxf(0,spray-delta)
	super._physics_process(delta)
	if dead: return
	ripple = fmod(ripple+delta*2.7,1)
	if dive==Dive.SWIM: _swim(delta)
	elif dive==Dive.RISE:
		rise_left -= delta
		if rise_left<=0: _breach()
	spear.position = art.position+Vector2(face*15,-37)
	spear.scale.x = face
	queue_redraw()

func tell_text() -> String:
	match dive:
		Dive.SINK: return "潜袭 · 已锁定"
		Dive.SWIM: return "绕栅潜行" if detour.is_finite() else "潜行"
		Dive.RISE: return "即将破水"
	return super.tell_text()

func _draw_spear() -> void:
	spear.draw_texture_rect(preload("res://art/field_props/spear.webp"),Rect2(-12,-25,43,45),false)

func _draw() -> void:
	super._draw()
	if dead: return
	if dive!=Dive.READY:
		var at := landing-position
		if dive!=Dive.RISE:
			var bend := detour-position if detour.is_finite() else Vector2.ZERO
			if bend!=Vector2.ZERO: draw_dashed_line(Vector2.ZERO,bend,Color(FOAM,0.58),1.5,7,true)
			draw_dashed_line(bend,at,Color(FOAM,0.58),1.5,7,true)
		draw_set_transform(at,0,Vector2(1,STRIKE.y/STRIKE.x))
		draw_circle(Vector2.ZERO,STRIKE.x,Color("#72e1d527"))
		draw_arc(Vector2.ZERO,STRIKE.x,0,TAU,48,FOAM,2.3,true)
		if dive==Dive.RISE: draw_arc(Vector2.ZERO,STRIKE.x*clampf(rise_left/0.32,0.03,1),0,TAU,40,Color.WHITE,2,true)
		draw_set_transform(Vector2.ZERO)
	if dive in [Dive.SWIM,Dive.RISE] or spray>0:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,0.38))
		for i in 3:
			var t := fposmod(ripple+i/3.0,1)
			draw_arc(Vector2.ZERO,8+t*24,0,TAU,32,Color(FOAM,1-t),2,true)
		draw_set_transform(Vector2.ZERO)
		if dive==Dive.SWIM:
			draw_colored_polygon(PackedVector2Array([Vector2(-face*11,0),Vector2(face*3,-15),Vector2(face*9,0)]),Color("#598d94"))
		elif spray>0:
			var age := 1-spray/0.34
			for i in 9:
				var at := Vector2(sin(i*2.4)*age*37,cos(i*2.4)*6-33*sin(age*PI))
				draw_line(at,at+Vector2(1,4),Color(FOAM,1-age),2,true)
