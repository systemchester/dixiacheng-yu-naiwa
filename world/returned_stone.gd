extends "res://world/spell_bolt.gd"

const ROCK := preload("res://art/field_props/ore.webp")

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.32))
	draw_circle(Vector2.ZERO,7,Color("#211b2299"))
	draw_set_transform(Vector2(0,-45),direction.angle())
	draw_line(Vector2(-28,-3),Vector2(-8,-1),Color("#ffdb91"),2)
	draw_set_transform(Vector2(0,-45),return_age*12*signf(direction.x))
	draw_texture_rect(ROCK,Rect2(-11,-10,22,20),false)
