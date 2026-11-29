extends Node2D

const SILHOUETTE := preload("res://effects/silhouette.gdshader")
const STROKE := 2.0
@onready var body := get_parent() as Sprite2D
@onready var enemy := body.get_parent()

func _ready() -> void:
	var ink := ShaderMaterial.new()
	ink.shader = SILHOUETTE
	material = ink
	show_behind_parent = true
	visible = enemy.has_super_armor()
	if enemy.has_signal("fallen"): enemy.fallen.connect(hide)

func _process(_delta: float) -> void:
	visible = enemy.has_super_armor()
	if visible: queue_redraw()

func _draw() -> void:
	if not body.texture: return
	var rect := body.get_rect()
	var flip := Vector2(-1 if body.flip_h else 1,-1 if body.flip_v else 1)
	var stroke := Vector2.ONE * STROKE / body.global_scale.abs()
	# Stamp the current atlas frame behind the body. AtlasTexture applies its own crop and margins.
	for i in 8:
		var shift := Vector2.from_angle(i * TAU / 8) * stroke
		draw_set_transform(rect.get_center()+shift,0,flip)
		draw_texture_rect(body.texture,Rect2(-rect.size*0.5,rect.size),false)
