extends Node2D

signal contact(source_x: float)

const ICE := preload("res://art/pixelfx/relic_ice.webp")
const Spell := preload("res://world/elemental_spell.gd")
const SPEED := 222.0
const FLOOR_SCALE := Vector2(1,0.65)
const FORM_TIME := 0.32
const REFORM_DELAY := 1.45
const WAKE_GRACE := 1.25
const HIT_RADIUS := Vector2(24,15)

enum Phase { FORMING, CHASING, SHATTERED }
var phase := Phase.FORMING
var hero: CharacterBody2D
var knight: Node2D
var heading := Vector2.RIGHT
var age := 0.0
var wake_left := 0.0
var distance_travelled := 0.0
# World-space contact points stay planted while the next crystal breaks through.
var tracks := PackedVector2Array()
var track_headings := PackedVector2Array()
var next_track := 0.0
var crystals: Array[Sprite2D] = []
var burst: Sprite2D

func _ready() -> void:
	for i in 5:
		var visual := Spell.PixelFX.tile(self,ICE,Rect2(0,0,80,83),Vector2(34,71))
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://effects/pursuing_crystal.gdshader")
		mat.set_shader_parameter("trail",i<4)
		visual.material = mat
		crystals.append(visual)
	_form()

func _form() -> void:
	global_position = knight.global_position
	var target := hero.global_position
	var bounds: Rect2 = knight.bounds
	if ((target-global_position)/FLOOR_SCALE).length() < 130:
		var away := -1 if target.x > bounds.get_center().x else 1
		global_position = (target+Vector2(away*140,0)).clamp(bounds.position,bounds.end)
	heading = ((target-global_position)/FLOOR_SCALE).normalized()
	phase = Phase.FORMING
	age = 0
	next_track = 0
	distance_travelled = 0
	tracks.clear()
	track_headings.clear()
	_pose()

func _shatter() -> void:
	phase = Phase.SHATTERED
	age = 0
	for visual in crystals: visual.hide()
	burst = Spell.sequence(self,Spell.Kind.ICE_DROP,18,Spell.LAST_FRAME[Spell.Kind.ICE_DROP],32)
	burst.scale *= 0.60
	var life := burst.create_tween()
	life.tween_interval((Spell.LAST_FRAME[Spell.Kind.ICE_DROP]-17)/32.0)
	life.tween_callback(burst.queue_free)

func _physics_process(delta: float) -> void:
	if knight.dead or Journey.changing or not is_instance_valid(hero): return
	age += delta
	if hero.action in [&"hurt",&"down",&"rebound",&"defeat"] or hero.rebound_exit_left > 0:
		wake_left = WAKE_GRACE
		if phase != Phase.SHATTERED: _shatter()
		return
	wake_left = maxf(0,wake_left-delta)
	match phase:
		Phase.SHATTERED:
			if age >= REFORM_DELAY and wake_left <= 0: _form()
		Phase.FORMING:
			if age >= FORM_TIME:
				phase = Phase.CHASING
				age = 0
		Phase.CHASING:
			_chase(delta)
	if phase != Phase.SHATTERED: _pose()

func _chase(delta: float) -> void:
	var offset := (hero.global_position-global_position)/FLOOR_SCALE
	if not offset.is_zero_approx():
		var turn := rotate_toward(heading.angle(),offset.angle(),5.7*delta)
		heading = Vector2.from_angle(turn)
	# Slow into a hard turn so a sidestep makes the head overshoot, then recover.
	var alignment := maxf(0,heading.dot(offset.normalized()))
	var step := SPEED*lerpf(0.42,1.0,alignment)*delta
	var old := global_position
	var bounds: Rect2 = knight.bounds
	global_position = (old+heading*FLOOR_SCALE*step).clamp(bounds.position,bounds.end)
	var distance := ((global_position-old)/FLOOR_SCALE).length()
	distance_travelled += distance
	next_track -= distance
	if next_track <= 0 and distance > 0:
		tracks.append(old)
		track_headings.append(heading)
		if tracks.size() > 4:
			tracks.remove_at(0)
			track_headings.remove_at(0)
		next_track += 17.0
	if hero.elevation < 43 and ((hero.global_position-global_position)/HIT_RADIUS).length_squared() <= 1:
		_shatter()
		contact.emit(global_position.x)

func _pose() -> void:
	for i in 4:
		var shard := crystals[i]
		shard.visible = i<tracks.size()
		if not shard.visible: continue
		shard.position = to_local(tracks[i])
		shard.material.set_shader_parameter("heading",track_headings[i])
		shard.material.set_shader_parameter("strength",1.0-clampf((shard.position/FLOOR_SCALE).length()/69,0,1))
	var head := crystals[4]
	head.show()
	head.material.set_shader_parameter("heading",heading)
	head.material.set_shader_parameter("strength",smoothstep(0,FORM_TIME,age) if phase==Phase.FORMING else 1.0)
	head.material.set_shader_parameter("travel",distance_travelled)
