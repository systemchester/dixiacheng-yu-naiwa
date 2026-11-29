extends "res://world/dungeon_cover.gd"

const BRASS := Color("#ecc576")
var alert := false
var rang := false
signal hit_metal

func strike(amount: int, direction := 0) -> void:
	if hp <= 0: return
	super.strike(amount,direction)
	hit_metal.emit()

func _draw() -> void:
	if hp <= 0:
		super._draw()
		return
	var center := Vector2(0,-31)
	draw_texture_rect(preload("res://art/field_props/gong.webp"),Rect2(-32,-65,64,69),false,Color.WHITE.darkened(0.20) if rang else Color.WHITE)
	if hp < 30:
		draw_polyline(PackedVector2Array([center+Vector2(8,-15),center+Vector2(3,-8),center+Vector2(7,-5),center]),Color("#563b31"),2)
	if alert:
		for side in [-1,1]:
			var angle := 0.0 if side == 1 else PI
			draw_arc(center,27,angle-0.47,angle+0.47,12,BRASS,2,true)
