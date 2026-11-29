extends Node

const NORMAL := preload("res://effects/pixel_sequence.gdshader")
const ADDITIVE := preload("res://effects/pixel_sequence_add.gdshader")
static var seconds := 0.0

func _ready() -> void:
	process_priority = -1000
	if DisplayServer.get_name() != "headless":
		_prime_combat_canvas.call_deferred()

# Compile the two atlas blend paths on an isolated surface before the first swing.
func _prime_combat_canvas() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(4,4)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var anchor := Node2D.new()
	viewport.add_child(anchor)
	var fx := PxFxHelper.spawn_effect(anchor,"impacts/hit-spark",1,"fire",1.0,0.28,0.06)
	fx.set_process(false)
	# The flash core is at local (0,-20); spawn_effect already centers it.
	await RenderingServer.frame_post_draw
	viewport.queue_free()

func _process(delta: float) -> void:
	seconds += delta
	RenderingServer.global_shader_parameter_set("pixel_fx_time",seconds)

# Godot's animation signals and readable frame indices remain available to gameplay.
# The GPU independently selects and blends the painted cells on the effect clock.
static func play_clip(sprite: AnimatedSprite2D, clip: StringName = &"", speed := 1.0) -> void:
	sprite.play(clip,speed)
	sync_clip(sprite)

static func sync_clip(sprite: AnimatedSprite2D) -> void:
	var frames := sprite.sprite_frames
	var clip := sprite.animation
	var count := frames.get_frame_count(clip)
	if count == 0: return
	var first := frames.get_frame_texture(clip,0) as AtlasTexture
	if first == null:
		if sprite.material is ShaderMaterial and sprite.material.shader in [NORMAL,ADDITIVE]: sprite.material = null
		return
	var origins := PackedVector2Array()
	for i in count:
		var frame_tex := frames.get_frame_texture(clip,i) as AtlasTexture
		origins.append(frame_tex.region.position)
	var fps := frames.get_animation_speed(clip)*sprite.get_playing_speed()
	var mat := attach(sprite,origins,first.region.size,fps,frames.get_animation_loop(clip))
	if fps > 0:
		mat.set_shader_parameter("started",seconds-(sprite.frame+sprite.frame_progress)/fps)
	else:
		mat.set_shader_parameter("origins",PackedVector2Array([origins[sprite.frame]]))
		mat.set_shader_parameter("count",1)

static func attach(item: CanvasItem, origins: PackedVector2Array, cell: Vector2, fps: float, looping := false) -> ShaderMaterial:
	var mat := item.material as ShaderMaterial
	if mat == null or mat.shader not in [NORMAL,ADDITIVE]:
		var old := item.material
		mat = ShaderMaterial.new()
		mat.shader = ADDITIVE if old is CanvasItemMaterial and old.blend_mode==CanvasItemMaterial.BLEND_MODE_ADD else NORMAL
		if old is ShaderMaterial:
			if old.shader == preload("res://effects/ghost_blade.gdshader"): mat.set_shader_parameter("palette",1)
			if old.shader == preload("res://effects/moon_arc.gdshader"): mat.set_shader_parameter("palette",2)
		item.material = mat
	mat.set_shader_parameter("cell",cell)
	mat.set_shader_parameter("origins",origins)
	mat.set_shader_parameter("count",origins.size())
	mat.set_shader_parameter("rate",fps)
	mat.set_shader_parameter("started",seconds)
	mat.set_shader_parameter("looping",looping)
	return mat

static func grid(item: CanvasItem, cell: Vector2, columns: int, first: int, last: int, fps: float, looping := false) -> ShaderMaterial:
	var origins := PackedVector2Array()
	for i in range(first,last+1):
		origins.append(Vector2(i%columns,floori(float(i)/columns))*cell)
	return attach(item,origins,cell,fps,looping)

static func tile(parent: Node2D, sheet: Texture2D, region: Rect2, anchor: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.centered = false
	sprite.offset = -anchor
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
	return sprite
