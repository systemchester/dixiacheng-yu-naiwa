extends "res://world/enemy.gd"

signal ray_hit(source_x: float)
signal relay_started
const LIGHT := Color("#eddcff")
const GLASS := Color("#ac83ee")
const REACH := 245.0
const WIDTH := 10.0
const FLARE := 0.24
var relaying := false
var ray := PackedVector2Array()
var flare_left := 0.0
var lens := Node2D.new()
var audio := AudioStreamPlayer2D.new()

func _ready() -> void:
	super._ready()
	add_child(lens)
	lens.draw.connect(_draw_lens)
	add_child(audio)
	audio.volume_db = -11
	counter_swing.connect(_fire)
	fallen.connect(lens.hide)
	fallen.connect(audio.stop)
	if is_instance_valid(ward): ward.broken.connect(_break_link)

func _clip(start: Vector2, end: Vector2, skip: Node2D) -> Vector2:
	var first := 1.0
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if cover != skip:
			first = minf(first,Bolt.footprint_entry(start,end-start,cover.global_position,cover.HALF))
	return start.lerp(end,first)

func _can_relay(feet: Vector2, target: Vector2) -> bool:
	if not is_instance_valid(ward) or not ward.powered: return false
	var crystal := ward.global_position
	var distance := crystal.distance_to(feet)
	if distance <= 26 or distance > 210 or crystal.distance_to(target) > REACH: return false
	return _clip(feet,crystal,ward).is_equal_approx(crystal) and _clip(crystal,target,ward).is_equal_approx(target)

func _pursue(offset: Vector2, delta: float) -> bool:
	face = 1 if offset.x >= 0 else -1
	var feet := global_position
	var target := prey.global_position
	var linked := _can_relay(feet,target)
	if pace <= 0 and _can_wind_up():
		relaying = linked
		var source := ward.global_position if linked else feet
		if source.distance_to(target) <= REACH and _clip(source,target,ward if relaying else null).is_equal_approx(target):
			var direction := source.direction_to(target)
			if direction.is_zero_approx(): direction = Vector2(face,0)
			ray = PackedVector2Array([feet])
			if relaying: ray.append(source)
			ray.append(_clip(source,source+direction*REACH,ward if relaying else null))
			swing_clip = &"cast"
			swing_contact = motion.contact_phase(swing_clip)
			counter()
			if relaying: relay_started.emit()
			pace = 3.4
			if prey.ha_enabled:
				audio.stream = preload("res://art/sfx/caster_windup.wav")
				audio.play()
			return false
	if linked and feet.distance_to(target) > 105:
		return false
	var goal := target-Vector2(face*155,clampf(offset.y,-28,28))
	if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),feet,target): goal = target
	_walk(goal,delta)
	return true

func _fire(_heavy: bool) -> void:
	if ray.size() < 2: return
	regroup_side = 0
	recovery_left = 0.78
	recovery_duration = recovery_left
	flare_left = FLARE
	if prey.ha_enabled:
		audio.stream = preload("res://art/sfx/mirror_ray.wav")
		audio.play()
	var source_x := INF
	for i in range(1,ray.size()):
		var start := ray[i-1]
		var end := _clip(start,ray[i],ward if relaying else null)
		var segment := end-start
		var length_squared := segment.length_squared()
		if length_squared > 0.01:
			var t := (prey.global_position-start).dot(segment)/length_squared
			if t >= 0 and t <= 1 and prey.global_position.distance_squared_to(start+t*segment) <= WIDTH*WIDTH:
				source_x = start.x
		if not end.is_equal_approx(ray[i]):
			ray.resize(i+1)
			ray[i] = end
			break
	if is_finite(source_x): ray_hit.emit(source_x)

func _break_link() -> void:
	if dead or not relaying or telegraph <= 0: return
	_cancel_telegraph()
	opening_left = 1.1
	queue_redraw()

func _cancel_telegraph() -> void:
	super._cancel_telegraph()
	if flare_left <= 0:
		ray.clear()
		relaying = false
		audio.stop()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	_cancel_telegraph()
	super.pull_toward(offset_x)

func _physics_process(delta: float) -> void:
	flare_left = maxf(0,flare_left-delta)
	super._physics_process(delta)
	lens.position = art.position+Vector2(face*26,-44)
	lens.queue_redraw()

func tell_text() -> String:
	if telegraph > 0: return "星晶折射" if relaying else "镜光"
	return super.tell_text()

func _draw_lens() -> void:
	lens.draw_texture_rect(preload("res://art/field_props/lens.webp"),Rect2(-13,-15,29,37),false)

func _draw() -> void:
	super._draw()
	if dead or ray.size() < 2 or (telegraph <= 0 and flare_left <= 0): return
	if relaying and ray.size() == 3:
		var prism := to_local(ray[1])+Vector2.UP*38
		var phase := 1.0-clampf(telegraph/TELEGRAPH_TIME,0,1)
		for i in 3:
			var angle := phase*PI+i*TAU/3
			draw_arc(prism,16+phase*4,angle,angle+1.4,12,LIGHT,2,true)
	for i in range(1,ray.size()):
		var a := to_local(ray[i-1])
		var b := to_local(ray[i])
		if a.distance_squared_to(b) < 0.01: continue
		var n := a.direction_to(b).orthogonal()*WIDTH
		draw_colored_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),Color(GLASS,0.22))
		if telegraph > 0:
			draw_dashed_line(a+n,b+n,LIGHT,1.3,6)
			draw_dashed_line(a-n,b-n,LIGHT,1.3,6)
		else:
			var lift := Vector2.UP*38
			var fade := flare_left/FLARE
			draw_line(a+lift,b+lift,Color(GLASS,fade * 0.45),13,true)
			draw_line(a+lift,b+lift,Color(LIGHT,fade),6.5,true)
			draw_line(a+lift,b+lift,Color(1.0,1.0,1.0,fade),2.4,true)
			draw_circle(b+lift, 9.0 * fade, Color(LIGHT, fade * 0.7))
			draw_circle(b+lift, 4.5 * fade, Color(1.0, 1.0, 1.0, fade))
