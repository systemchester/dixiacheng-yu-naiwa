extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")
const RADIUS := Vector2(79,32)
const LIFE := 0.26
const GOLD := Color("#ffda9c")
var radius := RADIUS
var tint := GOLD

func _ready() -> void:
	var visual := ColorRect.new()
	visual.size = (radius+Vector2(12,30))*2
	visual.position = -visual.size/2
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://effects/landing_burst.gdshader")
	paint.set_shader_parameter("started",PixelFX.seconds)
	paint.set_shader_parameter("life",LIFE)
	paint.set_shader_parameter("radius",radius)
	paint.set_shader_parameter("ink",tint)
	visual.material = paint
	add_child(visual)
	create_tween().tween_interval(LIFE).finished.connect(queue_free)
	FxTuner.apply(self, &"landing_burst", 1)
