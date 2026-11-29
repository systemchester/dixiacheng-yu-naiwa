extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")
var impact_visual: Sprite2D
const TACTICAL_GROUP := &"tactical_marks"
enum Kind { STONE, FROST, EMBER }
const TITLES := ["抛石","冰环逼退","地火引燃"]
const COLORS := [Color("#ffd69b"),Color("#a4eaff"),Color("#ff914e")]
const RADII := [Vector2(34,19),Vector2(88, 44),Vector2(50,28)]
const HEIGHTS := [38.0,42.0,65.0]
const DELAYS := [0.53,0.32,0.44]
const SHEETS := [preload("res://art/journey/tactics/dust.webp"),preload("res://art/journey/tactics/frost.webp"),preload("res://art/journey/tactics/ember.webp")]
const ROCK := preload("res://art/field_props/ore.webp")
# The original 128px cells have different amounts of transparent padding.
# Use one crop for every frame in a sequence so the animation stays registered.
const CROPS := [Rect2(32,31,64,64),Rect2(30,24,68,80),Rect2(46,37,37,64)]
const EFFECT_SIZE := [Vector2(69,55),Vector2(178,92),Vector2(80,96)]
const IMPACT_FRAMES := [4,16,10]
const LAST_FRAMES := [19,33,30]
const FPS := 32.0
signal landed
var kind := Kind.STONE
var source: Vector2
var launched := false
var resolved := false
var interceptor: Node2D
var age := 0.0

func _ready() -> void:
	add_to_group("marked_attacks")
	add_to_group(TACTICAL_GROUP)

func contains(feet: Vector2, elevation: float) -> bool:
	return elevation < HEIGHTS[kind] and ((feet-global_position)/Vector2(RADII[kind])).length_squared() <= 1

func hits_player(feet: Vector2, elevation: float) -> bool:
	# 抛石自上方落下；冰环、地火在地面引爆。
	return (kind == Kind.STONE or elevation <= 0.0) and contains(feet,0.0)

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or not launched: return
	age += delta
	if not resolved and age >= DELAYS[kind]:
		resolved = true
		if is_inside_tree() and get_parent() != null:
			EnemyAttackFx.spawn_burst(get_parent(), global_position, RADII[kind], COLORS[kind], 2)
		landed.emit()
	var cursor := (age-float(DELAYS[kind]))*FPS+int(IMPACT_FRAMES[kind])
	if not impact_visual and cursor >= 0 and (kind != Kind.STONE or resolved):
		var crop: Rect2 = CROPS[kind]
		var top: float = [0.65,0.5,0.94][kind]
		impact_visual = PixelFX.tile(self,SHEETS[kind],crop,crop.size*Vector2(0.5,top))
		impact_visual.scale = Vector2(EFFECT_SIZE[kind])/crop.size
		var frames := PackedVector2Array()
		for i in int(LAST_FRAMES[kind])+1:
			frames.append(crop.position+Vector2(i%6,floori(i/6.0))*128)
		var mat := PixelFX.attach(impact_visual,frames,crop.size,FPS)
		mat.set_shader_parameter("started",PixelFX.seconds-cursor/FPS)
	if cursor >= int(LAST_FRAMES[kind])+1: queue_free()
	queue_redraw()

func _draw() -> void:
	var radius: Vector2 = RADII[kind]
	var color: Color = COLORS[kind]
	if not resolved:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,radius.y/radius.x))
		draw_circle(Vector2.ZERO,radius.x,Color(color,0.13))
		draw_arc(Vector2.ZERO,radius.x,0,TAU,48,Color("#241c25"),3,true)
		draw_arc(Vector2.ZERO,radius.x,0,TAU,48,color,1.5,true)
		if launched:
			draw_arc(Vector2.ZERO,maxf(2,radius.x*(1-age/float(DELAYS[kind]))),0,TAU,40,color,1,true)
		draw_set_transform(Vector2.ZERO)
	if not launched: return
	if kind == Kind.STONE and not resolved:
		var t := clampf(age/float(DELAYS[kind]),0,1)
		var ground := to_local(source).lerp(Vector2.ZERO,t)
		var height := (1-t)*49+4*t*(1-t)*76
		draw_set_transform(ground,0,Vector2(1,0.32))
		draw_circle(Vector2.ZERO,9,Color("#211b22aa"))
		draw_set_transform(Vector2.ZERO)
		var rock_pos := ground + Vector2.UP * height
		draw_line(rock_pos + Vector2(-4, -18), rock_pos + Vector2(0, -4), Color("#ffe4b8aa"), 2.0, true)
		draw_set_transform(rock_pos,t*5.0)
		draw_texture_rect(ROCK,Rect2(-11,-10,22,20),false)
		return
