extends "res://world/epic_weapon_drop.gd"

const LIGHT := preload("res://effects/epic_drop_light.gdshader")
const REVEAL_SOUND := preload("res://art/sfx/epic_drop.wav")
const LAND_TIME := 0.62
const PICKUP_REACH := Vector2(40,22)
var age := 0.0
var retry_at := 0.0
var toss_x := 0.0
var glow := ShaderMaterial.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var light := ColorRect.new()
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.position = Vector2(-88,-205)
	light.size = Vector2(176,218)
	glow.shader = LIGHT
	light.material = glow
	light.show_behind_parent = true
	add_child(light)

func _physics_process(delta: float) -> void:
	age += delta
	glow.set_shader_parameter("age",age)
	queue_redraw()

func can_pick_up(feet: Vector2) -> bool:
	return age >= maxf(LAND_TIME,retry_at) and ((feet-global_position)/PICKUP_REACH).length_squared() <= 1.0

func _draw() -> void:
	var t := minf(1.0,age/LAND_TIME)
	draw_set_transform(Vector2(toss_x*(1.0-t),-41.0*4.0*t*(1.0-t)),0)
	super._draw()
