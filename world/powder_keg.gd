extends "res://world/dungeon_cover.gd"

signal ignited
var burning := false

func strike(amount: int, _direction: int = 0) -> void:
	if burning or hp <= 0 or amount <= 0: return
	burning = true
	ignited.emit()
	queue_redraw()

func burst() -> void:
	if hp <= 0: return
	hp = 0
	remove_from_group("dungeon_cover")
	set_deferred("collision_layer",0)
	broken.emit()
	queue_free()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.32))
	draw_circle(Vector2(1,3),29,Color("#211b2799"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(preload("res://art/field_props/keg.webp"),Rect2(-21,-40,42,42),false)
	if burning:
		draw_circle(Vector2(14,-38),4,Color("#ffc564"))
		draw_line(Vector2(14,-43),Vector2(17,-47),Color("#fff1b5"),2)
