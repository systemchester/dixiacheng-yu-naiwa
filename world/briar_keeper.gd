extends "res://world/enemy.gd"

signal root_released(hit_hero: bool)
signal ally_snagged(ally: Node2D, damage: int)
signal bud_cut
const GOLD := Color("#ffdc86")
const LEAF := Color("#aacd77")
const WIDTH := 17.0
const HEIGHT := 44.0
var patch: Brambles
var channel := false
var tip := Vector2.ZERO
var rest := 0.0
var flash_left := 0.0
var vines := Node2D.new()
var staff := Node2D.new()
var rustle := AudioStreamPlayer2D.new()

func _ready() -> void:
	super._ready()
	add_child(staff)
	staff.draw.connect(_draw_staff)
	add_child(vines)
	vines.top_level = true
	vines.z_index = -1
	vines.hide()
	vines.draw.connect(_draw_vine)
	add_child(rustle)
	rustle.stream = preload("res://art/sfx/root_creak.wav")
	rustle.volume_db = -11
	counter_swing.connect(_release)
	fallen.connect(func():
		_stop_channel()
		staff.hide())

func _on_line(feet: Vector2, height: float, covers: Array) -> bool:
	if height >= HEIGHT: return false
	var near := Geometry2D.get_closest_point_to_segment(feet,patch.global_position,tip)
	return feet.distance_squared_to(near) <= WIDTH*WIDTH and not Combat.blocked(covers,patch.global_position,feet)

func _can_grow() -> bool:
	if not is_instance_valid(patch) or patch.state!=Brambles.State.GREEN: return false
	if position.distance_to(patch.position)>275 or prey.elevation>=HEIGHT: return false
	var ray: Vector2 = prey.position-patch.position
	if ray.length_squared()>195*195: return false
	if ray.length_squared()<16: ray = Vector2(face*26,0)
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,patch.position,prey.position): return false
	var path := ray+ray.normalized()*16
	var limit := 1.0
	for solid in covers:
		limit = minf(limit,Bolt.footprint_entry(patch.position,path,solid.position,solid.HALF))
	tip = (patch.position+path*limit).clamp(bounds.position,bounds.end)
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally!=self and _on_line(ally.position+Vector2(ally.pull_x,0),ally.air_elevation,covers): return false
	return true

func _pursue(offset: Vector2, delta: float) -> bool:
	if pace<=0 and rest<=0 and _can_wind_up() and _can_grow():
		face = 1 if offset.x>=0 else -1
		channel = true
		add_to_group("active_briar_buds")
		vines.global_position = patch.global_position
		vines.show()
		if prey.ha_enabled: rustle.play()
		swing_clip = &"cast"
		swing_contact = motion.contact_phase(swing_clip)
		counter()
		rest = 4.3
		pace = 1.8
		return false
	return super._pursue(offset,delta)

func _stop_channel() -> void:
	channel = false
	if is_in_group("active_briar_buds"): remove_from_group("active_briar_buds")
	rustle.stop()
	vines.hide()

func _cancel_telegraph() -> void:
	if channel: _stop_channel()
	super._cancel_telegraph()

func prune(origin: Vector2, facing: int, reach: float, depth: float, height: float, covers: Array) -> void:
	if not channel or height>=HEIGHT: return
	var delta := patch.global_position-origin
	if absf(delta.y)>depth+6 or absf(delta.x)>reach+8 or (facing!=0 and delta.x*facing < -8): return
	if Combat.blocked(covers,origin,patch.global_position): return
	_cancel_telegraph()
	opening_left = OPENING_DURATION
	bud_cut.emit()

func _release(_heavy: bool) -> void:
	if not channel: return
	_stop_channel()
	if not is_instance_valid(patch) or patch.state!=Brambles.State.GREEN: return
	flash_left = 0.31
	vines.show()
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally!=self and _on_line(ally.position+Vector2(ally.pull_x,0),ally.air_elevation,covers):
			var damage := mini(12,ally.hp)
			ally.receive_cart_hit(damage,1 if tip.x>=patch.position.x else -1)
			ally_snagged.emit(ally,damage)
	root_released.emit(_on_line(prey.position,prey.elevation,covers))

func _physics_process(delta: float) -> void:
	rest = maxf(0,rest-delta)
	if channel and (not is_instance_valid(patch) or patch.state!=Brambles.State.GREEN): _cancel_telegraph()
	flash_left = maxf(0,flash_left-delta)
	if not channel and flash_left<=0: vines.hide()
	super._physics_process(delta)
	staff.position = art.position
	staff.scale.x = face
	if vines.visible: vines.queue_redraw()

func tell_text() -> String:
	if channel: return "催棘 · J 斩芽"
	return super.tell_text()

func _draw_staff() -> void:
	staff.draw_texture_rect(preload("res://art/field_props/staff.webp"),Rect2(5,-79,32,77),false)

func _draw_vine() -> void:
	var end := vines.to_local(tip)
	if end.length_squared()<1: return
	var normal := end.normalized().orthogonal()
	var rim := normal*WIDTH
	vines.draw_colored_polygon(PackedVector2Array([-rim,end-rim,end+rim,rim]),Color("#a4b95138"))
	vines.draw_arc(end,WIDTH,normal.angle()-PI,normal.angle(),16,LEAF,1.5,true)
	vines.draw_arc(Vector2.ZERO,WIDTH,normal.angle(),normal.angle()+PI,16,LEAF,1.5,true)
	for side in [-1,1]:
		vines.draw_dashed_line(rim*side,end+rim*side,LEAF,1.5,6,true)
	if channel:
		vines.draw_arc(Vector2.ZERO,8+9*telegraph/TELEGRAPH_TIME,0,TAU,24,GOLD,2,true)
		vines.draw_texture_rect(preload("res://art/field_props/bud.webp"),Rect2(-8,-19,16,20),false)
	else:
		var fade := flash_left/0.31
		var n := maxi(3,ceili(end.length()/10))
		for i in n:
			var p := end*(float(i)+0.5)/n+normal*sin(i*2.3)*6
			var crown := p+Vector2(7,-(20+14*absf(sin(i*3.5)))*fade)
			vines.draw_colored_polygon(PackedVector2Array([p+Vector2.LEFT*6,crown,p+Vector2.RIGHT*6]),Color("#496e2d",fade * 0.9))
			vines.draw_colored_polygon(PackedVector2Array([p+Vector2.LEFT*4,crown,p+Vector2.RIGHT*4]),Color(LEAF,fade))
			vines.draw_line(p+Vector2.LEFT*4,crown,Color(GOLD,fade),1.8,true)
