extends StaticBody2D

signal broken
const HALF := Vector2(25, 10)
const CHARGE_DAMAGE := 16
const SPIKE_IMPACT := 18
var barricade := true
var spiked := false
var hp := 30
var tint := Color("#83c587")
var splinters := 0.0

func _ready() -> void:
	add_to_group("dungeon_cover")
	var collision := CollisionShape2D.new()
	var footprint := RectangleShape2D.new()
	footprint.size = HALF * 2
	collision.shape = footprint
	add_child(collision)
	set_process(false)

func blocks_segment(a: Vector2, b: Vector2, padding := 0.0) -> bool:
	if hp <= 0 or is_queued_for_deletion():
		return false
	var box := Rect2(global_position - HALF, HALF * 2).grow(padding)
	if box.has_point(a) or box.has_point(b):
		return true
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i+1)%4]) != null:
			return true
	return false

func strike(amount: int, _direction: int = 0) -> void:
	if not barricade or hp <= 0 or is_queued_for_deletion():
		return
	hp -= amount
	if hp <= 0:
		remove_from_group("dungeon_cover")
		set_deferred("collision_layer",0)
		broken.emit()
		splinters = 0.22
		set_process(true)
		queue_redraw()
	else:
		splinters = 0.15
		set_process(true)
		queue_redraw()

func _process(delta: float) -> void:
	splinters = maxf(0, splinters-delta)
	queue_redraw()
	if splinters == 0:
		set_process(false)
		if hp <= 0:
			queue_free()

func _draw() -> void:
	if hp <= 0:
		var age := 1.0 - splinters/0.22
		for i in 7:
			var angle := -PI * (i+0.5)/7.0
			var point := Vector2(0,-19) + Vector2.from_angle(angle) * (7 + age*42) + Vector2(0,age*age*38)
			draw_line(point,point+Vector2.from_angle(angle+age)*9,Color(Color("#d8a570"),1-age),3)
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.32))
	draw_circle(Vector2(1,2),33,Color("#20182585"))
	draw_set_transform(Vector2.ZERO)
	var texture := preload("res://art/field_props/pillar.webp")
	var size := Vector2(56,60)
	if barricade:
		size = Vector2(64,45)
		texture = preload("res://art/field_props/spiked_fence.webp") if spiked else preload("res://art/field_props/fence.webp")
		if hp <= CHARGE_DAMAGE and not spiked: texture = preload("res://art/field_props/broken_fence.webp")
	var shade := Color.WHITE.darkened(0.20) if barricade and hp < 30 else Color.WHITE
	if splinters > 0: shade = Color(1.3,1.15,0.95)
	draw_texture_rect(texture,Rect2(Vector2(-size.x/2,3-size.y),size),false,shade)
