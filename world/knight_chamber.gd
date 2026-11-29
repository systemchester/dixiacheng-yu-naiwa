extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")
var eclipse: Sprite2D

const TRAP := preload("res://art/pixelfx/relic_trap.webp")
const WindStream := preload("res://effects/relic_wind_stream.gd")
# The settled earth-spike pose, cropped to the blades and their base.
const SPIKE_REGION := Rect2(208,102,51,57)
const FrostPursuit := preload("res://world/frost_pursuit.gd")
const METEOR := preload("res://art/pixelfx/relic_meteor.webp")
const ECLIPSE := preload("res://art/pixelfx/relic_eclipse.webp")
const METEOR_PERIOD := 3.8
const IMPACT := 1.65
const METEOR_RADIUS := Vector2(226,89)
const SPIKE_RADIUS := Vector2(23,13)
const GAZE_WARNING := 0.8
const GAZE_LIMIT := 2.4
const BLIND_HOLD := 1.8
const SIGHT_RECOVERY := 0.6

var knight
var hero
var floor_size: Vector2
var clock := 0.0
class Spike:
	var at: Vector2
	var size: float
	var radius: Vector2

var spikes: Array[Spike] = []
var path_phase := 0.0
var spike_rest := 0.0
var meteor_target: Vector2
var meteor_material: ShaderMaterial
var ice: FrostPursuit
var gaze := 0.0
var blind_left := 0.0
var darkness := 0.0
var shade: ColorRect

func _ready() -> void:
	knight = get_parent()
	hero = knight.prey
	top_level = true
	global_position = knight.bounds.position
	floor_size = knight.bounds.size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1
	knight.fallen.connect(_stop)
	match knight.species:
		"relic_wind":
			hero.chamber_wind = 0.34
			_scatter_spikes()
			var wind := WindStream.new()
			wind.field_size = floor_size
			wind.knight = knight
			add_child(wind)
		"relic_ember":
			var canvas := ColorRect.new()
			canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
			canvas.size = Vector2(720,510)
			meteor_material = ShaderMaterial.new()
			meteor_material.shader = preload("res://effects/relic_meteor.gdshader")
			meteor_material.set_shader_parameter("sheet",METEOR)
			meteor_material.set_shader_parameter("impact_time",IMPACT)
			meteor_material.set_shader_parameter("radius",METEOR_RADIUS)
			canvas.name = "Meteor"
			canvas.material = meteor_material
			add_child(canvas)
			_lock_meteor()
		"relic_frost":
			ice = FrostPursuit.new()
			ice.knight = knight
			ice.hero = hero
			ice.contact.connect(knight.chamber_hit.emit)
			add_child(ice)
		"relic_light":
			eclipse = PixelFX.tile(self,ECLIPSE,Rect2(0,0,80,72),Vector2(40,36))
			PixelFX.grid(eclipse,Vector2(80,72),8,0,19,5,true)
			eclipse.hide()
			shade = ColorRect.new()
			shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shade.color = Color(0,0,0,0)
			var overlay := CanvasLayer.new()
			overlay.layer = 111
			add_child(overlay)
			overlay.add_child(shade)
			shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _path_y(x: float) -> float:
	return floor_size.y * (0.50 + 0.14*sin(x/170.0+path_phase))

func _scatter_spikes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	path_phase = rng.randf_range(0,TAU)
	var arrival := to_local(hero.global_position)
	for attempt in 512:
		var spike := Spike.new()
		# Interleave size bands so each layout contains short shards and tall spears.
		spike.size = 0.55 + 0.32 * (spikes.size()%3 + rng.randf())
		spike.radius = SPIKE_RADIUS * spike.size
		spike.at = Vector2(rng.randf_range(36,floor_size.x-36),
			rng.randf_range(spike.radius.y,floor_size.y-spike.radius.y))
		if absf(spike.at.y-_path_y(spike.at.x)) < 14+spike.radius.y+spike.radius.x*0.12: continue
		if ((spike.at-arrival)/(Vector2(56,27)+spike.radius)).length_squared() < 1: continue
		var overlaps := false
		for other in spikes:
			if ((spike.at-other.at)/(spike.radius+other.radius+Vector2(20,7))).length_squared() < 1:
				overlaps = true
				break
		if overlaps: continue
		spikes.append(spike)
		if spikes.size() == 14: break
	spikes.sort_custom(func(a: Spike,b: Spike): return a.at.y < b.at.y)

func _stop() -> void:
	hide()
	set_physics_process(false)
	if is_instance_valid(hero) and knight.species == "relic_wind": hero.chamber_wind = 0.0
	if is_instance_valid(ice): ice.set_physics_process(false)
	if is_instance_valid(shade): shade.hide()

func _exit_tree() -> void:
	_stop()

func _lock_meteor() -> void:
	meteor_target = to_local(hero.global_position).clamp(Vector2.ZERO,floor_size)
	$Meteor.position = meteor_target-Vector2(360,420)
	meteor_material.set_shader_parameter("started",PixelFX.seconds-fmod(clock,METEOR_PERIOD))

func _inside(point: Vector2, radius: Vector2) -> bool:
	return ((to_local(hero.global_position)-point)/radius).length_squared() <= 1.0

func _physics_process(delta: float) -> void:
	if knight.dead or knight.is_queued_for_deletion() or not is_instance_valid(hero) or Journey.changing: return
	var before := clock
	clock += delta
	match knight.species:
		"relic_wind":
			spike_rest = maxf(0.0,spike_rest-delta)
			if spike_rest <= 0 and hero.action != &"defeat":
				for spike in spikes:
					if hero.elevation < 38*spike.size and _inside(spike.at,spike.radius):
						spike_rest = 0.95
						knight.chamber_hit.emit(to_global(spike.at).x)
						break
		"relic_light":
			var facing_knight: bool = hero.action != &"defeat" and (knight.global_position.x-hero.global_position.x)*hero.facing>0
			gaze = minf(GAZE_LIMIT,gaze+delta) if facing_knight else 0.0
			if gaze >= GAZE_LIMIT:
				blind_left = BLIND_HOLD
			else:
				blind_left = maxf(0.0,blind_left-delta)
			var target := 1.0 if blind_left > 0.0 else smoothstep(GAZE_WARNING,GAZE_LIMIT,gaze)
			darkness = maxf(target, darkness-delta/SIGHT_RECOVERY)
			if is_instance_valid(shade): shade.color.a = darkness * 0.94
			eclipse.visible = gaze>0
			eclipse.position = to_local(knight.global_position)+Vector2(0,-116)
			eclipse.modulate.a = minf(1,gaze)
		"relic_ember":
			if floori(before/METEOR_PERIOD) != floori(clock/METEOR_PERIOD): _lock_meteor()
			var age := fmod(clock,METEOR_PERIOD)
			if fmod(before,METEOR_PERIOD)<IMPACT and age>=IMPACT and hero.elevation<=0.0 and _inside(meteor_target,METEOR_RADIUS):
				knight.chamber_hit.emit(to_global(meteor_target).x)


func _draw() -> void:
	if not is_instance_valid(knight) or knight.dead: return
	match knight.species:
		"relic_wind":
			for spike in spikes:
				draw_texture_rect_region(TRAP,Rect2(spike.at-Vector2(25,53)*spike.size,SPIKE_REGION.size*spike.size),SPIKE_REGION)
