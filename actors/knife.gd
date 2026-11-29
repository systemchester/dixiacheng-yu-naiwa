extends Node2D

const Combat = preload("res://actors/combat.gd")
var facing := 1
var power := 12
var age := 0.0

func _physics_process(delta: float) -> void:
	var travel := 660.0 * delta
	if Combat.strike(get_tree(), global_position, facing, travel + 7.0, 53.0, power) > 0:
		queue_free()
		return
	position.x += travel * facing
	age += delta
	if age > 0.85:
		queue_free()

func _draw() -> void:
	draw_set_transform(Vector2(0, -62), 0.0, Vector2(facing, 1))
	draw_colored_polygon(PackedVector2Array([Vector2(-15,-1),Vector2(5,-3),Vector2(14,0),Vector2(2,2)]), Color("#e9d2a3"))
	draw_line(Vector2(-18,1), Vector2(4,1), Color("#e38b52"), 2)
