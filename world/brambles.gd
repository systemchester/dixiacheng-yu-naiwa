extends Node2D

signal scorched
const Evasion := preload("res://world/trap_evasion.gd")
enum State { GREEN, SMOLDER, BURNING, ASH }
const RADIUS := Vector2(63,20)
const DRAG := 0.49
const WARNING := 0.82
const INTERVAL := 1.0
const HEAT := Color("#ffa449")
const CRACKLE := preload("res://art/sfx/bramble_burn.wav")
var sound := AudioStreamPlayer2D.new()
var state := State.GREEN
var age := 0.0
var pulses := 0
var radius := RADIUS

func _ready() -> void:
	add_to_group("brambles")
	z_index = -3
	sound.stream = CRACKLE
	sound.volume_db = -6
	add_child(sound)
	set_physics_process(false)

func overlaps_heat(center: Vector2, extent: Vector2) -> bool:
	return ((global_position-center)/(RADIUS+extent)).length_squared() <= 1.0

func ignite() -> void:
	if state != State.GREEN: return
	state = State.SMOLDER
	add_to_group(Evasion.WARNING_GROUP)
	set_physics_process(true)
	queue_redraw()

func extinguish() -> void:
	state = State.ASH
	if is_in_group(Evasion.WARNING_GROUP): remove_from_group(Evasion.WARNING_GROUP)
	set_physics_process(false)
	queue_redraw()

func warning_age() -> float:
	return age

func touches(feet: Vector2, elevation: float) -> bool:
	return elevation < 38 and ((feet-global_position)/RADIUS).length_squared() <= 1.0

func _physics_process(delta: float) -> void:
	age += delta
	if pulses < 2 and age >= WARNING+pulses*INTERVAL:
		pulses += 1
		state = State.BURNING
		scorched.emit()
	if age >= WARNING+INTERVAL+0.35: extinguish()
	queue_redraw()

static func speed_factor(tree: SceneTree, feet: Vector2) -> float:
	for patch in tree.get_nodes_in_group("brambles"):
		if patch.state in [State.GREEN,State.SMOLDER] and patch.touches(feet,0):
			return DRAG
	return 1.0

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(1,RADIUS.y/RADIUS.x))
	draw_circle(Vector2.ZERO,RADIUS.x,Color("#33262988"))
	if state in [State.SMOLDER,State.BURNING]:
		draw_arc(Vector2.ZERO,RADIUS.x,0,TAU,48,Color(HEAT,0.75),2,true)
	draw_set_transform(Vector2.ZERO)
	if state == State.ASH:
		draw_texture_rect(preload("res://art/field_props/ash.webp"),Rect2(-60,-19,120,37),false)
		return
	draw_texture_rect(preload("res://art/field_props/brambles.webp"),Rect2(-63,-29,126,48),false,Color("#cf916b") if state == State.BURNING else Color.WHITE)
	if state in [State.SMOLDER,State.BURNING]:
		for i in 17:
			var p := Vector2(sin(i*2.4)*sqrt(i/17.0)*56,cos(i*2.4)*sqrt(i/17.0)*15)
			var flicker := 0.5+0.5*sin(age*14.0+i*5.3)
			var height := (5+4*flicker)*minf(1,age/WARNING+0.1) if state == State.SMOLDER else 13+13*flicker
			var lean := 2.0+4.0*sin(age*6+i*3.2)
			var tip := p+Vector2(lean*1.5,-height)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-5,0),p+Vector2(-4,-height*0.38),p+Vector2(lean-2,-height*0.70),tip,p+Vector2(lean+1,-height*0.54),p+Vector2(5,-height*0.26),p+Vector2(4,0)]),Color("#d5592c"))
			draw_colored_polygon(PackedVector2Array([p+Vector2(-3,0),p+Vector2(lean-1,-height*0.64),p+Vector2(3,0)]),Color("#ffbf56"))
			if i%3 == 0 and state == State.BURNING:
				var rise := fmod(age*1.3+i*0.37,1.0)
				draw_circle(tip+Vector2(6*rise,-17*rise),1.5-rise,Color(HEAT,1.0-rise))
