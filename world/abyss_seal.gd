extends Node2D

signal shattered(at: Vector2)
signal damaged(amount: int)

const Combat := preload("res://actors/combat.gd")
const MAX_HP := 54
const HEIGHT := 142.0
var hp := MAX_HP
var sprite := Sprite2D.new()
var flash: Tween

func _ready() -> void:
	add_to_group("abyss_seals")
	sprite.texture = preload("res://art/field_props/abyss_pillar.webp")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * HEIGHT / sprite.texture.get_height()
	sprite.offset.y = -sprite.texture.get_height() * 0.5
	add_child(sprite)

func try_hit(origin: Vector2, facing: int, reach: float, depth: float, elevation: float, damage: int, covers: Array) -> bool:
	var gap := global_position - origin
	if hp <= 0 or damage <= 0 or elevation > HEIGHT or absf(gap.y) > depth + 10:
		return false
	if absf(gap.x) > reach + 22 or (facing != 0 and facing * gap.x < -22):
		return false
	if elevation < 54 and Combat.blocked(covers,origin,global_position):
		return false
	hp = maxi(0,hp-damage)
	damaged.emit(damage)
	if hp == 0:
		remove_from_group("abyss_seals")
		hide()
		_scatter()
		shattered.emit(global_position)
		queue_free()
	else:
		if flash: flash.kill()
		sprite.modulate = Color(1.6,1.25,1.8)
		sprite.position.x = 4 * facing
		flash = create_tween().set_parallel()
		flash.tween_property(sprite,"modulate",Color.WHITE,0.14)
		flash.tween_property(sprite,"position:x",0,0.14)
	return true

func _scatter() -> void:
	# Use slices of the actual column so the suspended blocks break apart in place.
	var size := sprite.texture.get_size()
	for i in 4:
		var piece := Sprite2D.new()
		piece.texture = sprite.texture
		piece.texture_filter = sprite.texture_filter
		piece.region_enabled = true
		piece.region_rect = Rect2(0,i*size.y/4,size.x,size.y/4)
		piece.scale = sprite.scale
		piece.position = position + Vector2.UP * HEIGHT * (1.0 - (i+0.5)/4.0)
		piece.z_index = 1
		get_parent().add_child(piece)
		var drift := Vector2((-1 if i % 2 else 1) * randf_range(16,36),-randf_range(8,22))
		var flight := piece.create_tween().set_parallel()
		flight.tween_property(piece,"position",piece.position+drift,0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flight.tween_property(piece,"rotation",drift.x*0.012,0.32)
		flight.tween_property(piece,"modulate:a",0.0,0.24).set_delay(0.12)
		flight.chain().tween_callback(piece.queue_free)
