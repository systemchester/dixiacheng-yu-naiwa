extends RefCounted

const PixelFX := preload("res://effects/pixel_fx.gd")
const WAVE := preload("res://effects/apophis_wave.gdshader")
const ECLIPSE := preload("res://art/pixelfx/relic_eclipse.webp")

static func wave(parent: Node2D, at: Vector2, radii: Vector2, duration: float, inward := false, inner_radius := 0.12, angle := 0.0) -> void:
	var ring := ColorRect.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = 2.0*radii
	ring.position = at-radii
	ring.pivot_offset = radii
	ring.rotation = angle
	var paint := ShaderMaterial.new()
	paint.shader = WAVE
	paint.set_shader_parameter("started",PixelFX.seconds)
	paint.set_shader_parameter("lifetime",duration)
	paint.set_shader_parameter("inward",inward)
	paint.set_shader_parameter("inner_radius",inner_radius)
	ring.material = paint
	parent.add_child(ring)
	ring.create_tween().tween_interval(duration).finished.connect(ring.queue_free)

static func eclipse(parent: Node2D, at: Vector2, duration: float) -> void:
	var aura := PixelFX.tile(parent,ECLIPSE,Rect2(0,0,80,72),Vector2(40,36))
	aura.position = at
	aura.scale = Vector2.ONE*1.55
	aura.modulate.a = 0.68
	var paint := PixelFX.grid(aura,Vector2(80,72),8,0,19,20/duration)
	paint.set_shader_parameter("palette",1)
	var fade := aura.create_tween()
	fade.tween_interval(duration*0.65)
	fade.tween_property(aura,"modulate:a",0.0,duration*0.35)
	fade.tween_callback(aura.queue_free)

static func afterimage(parent: Node2D, body: Sprite2D) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = body.texture
	ghost.offset = body.offset
	ghost.flip_h = body.flip_h
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.modulate = Color(0.77,0.43,1.0,0.44)
	parent.add_child(ghost)
	ghost.top_level = true
	ghost.global_transform = body.global_transform
	ghost.z_index = body.z_index-1
	var fade := ghost.create_tween()
	fade.tween_property(ghost,"modulate:a",0.0,0.30)
	fade.tween_callback(ghost.queue_free)

# The original upright pose has its tip at (1,103) and its pommel at (58,1).
static func summoned_blade(anchor: Node2D, weapon: Texture2D, height: float) -> Sprite2D:
	var blade := Sprite2D.new()
	var tip := Vector2(1,103)
	var axis := tip-Vector2(58,1)
	blade.texture = weapon
	blade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	blade.centered = false
	blade.offset = -tip
	blade.rotation = axis.angle_to(Vector2.DOWN)
	blade.scale = Vector2.ONE*height/axis.length()
	anchor.add_child(blade)
	pose_blade(blade,0,false)
	return blade

static func pose_blade(blade: Sprite2D, progress: float, landed: bool) -> void:
	var drop := clampf((progress-0.30)/0.70,0,1)
	blade.position.y = 0.0 if landed else -155.0*(1.0-drop*drop)
	blade.modulate.a = 1.0-smoothstep(0.32,1.0,progress) if landed else smoothstep(0.0,0.22,progress)

static func blade_impact(anchor: Node2D, duration: float) -> void:
	ground_fronts(anchor, 32.0, Vector2(0.48, 0.58), duration)

static func ground_fronts(anchor: Node2D, reach: float, size: Vector2, duration: float) -> void:
	# The bright leading edge is at (94,53); the dust lies to its left on the atlas.
	for side: int in [-1, 1]:
		var front := PixelFX.tile(anchor, preload("res://art/pixelfx/earth_front.png"), Rect2(0, 0, 120, 68), Vector2(94, 53))
		front.scale = Vector2(size.x * side, size.y)
		PixelFX.grid(front, Vector2(120, 68), 6, 0, 23, 24.0 / duration).set_shader_parameter("palette", 1)
		var travel := front.create_tween()
		travel.tween_property(front, "position:x", reach * side, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		travel.tween_callback(front.queue_free)
