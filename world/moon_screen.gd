extends "res://world/dungeon_cover.gd"

signal shard_hit

const LIGHT := Color("#b9f8ff")
const RADIUS := Vector2(95,43)
const STRENGTH := 24
const Evasion := preload("res://world/trap_evasion.gd")
var radius := RADIUS
var channeler: Node2D

func focus(caster: Node2D) -> void:
	channeler = caster
	if caster and not is_in_group(Evasion.WARNING_GROUP): add_to_group(Evasion.WARNING_GROUP)
	if not caster and is_in_group(Evasion.WARNING_GROUP): remove_from_group(Evasion.WARNING_GROUP)
	queue_redraw()

func warning_age() -> float:
	return channeler.TELEGRAPH_TIME-channeler.telegraph if is_instance_valid(channeler) else 0.0

func reaches(feet: Vector2, height: float) -> bool:
	return height<55 and ((feet-global_position)/RADIUS).length_squared()<=1

func strike(amount: int, direction := 0) -> void:
	super.strike(hp if amount>0 and is_instance_valid(channeler) else amount,direction)

func _ready() -> void:
	hp = STRENGTH
	super._ready()
	broken.connect(_scatter)

func _scatter() -> void:
	for foe in get_tree().get_nodes_in_group("fighter_targets"):
		var offset: Vector2 = foe.global_position + Vector2(foe.pull_x,0) - global_position
		if reaches(global_position+offset,foe.air_elevation):
			foe.receive_cart_hit(9,1 if offset.x >= 0 else -1)
			shard_hit.emit()

func _draw() -> void:
	if hp <= 0:
		var age := clampf(1-splinters/0.22,0,1)
		for i in 14:
			var ray := Vector2.from_angle(TAU*i/14.0)
			var p := ray*RADIUS*age+Vector2(0,-18*(1-age))
			draw_colored_polygon(PackedVector2Array([p+ray*9,p+ray.orthogonal()*3,p-ray*3]),Color(LIGHT,1-age))
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.33))
	draw_circle(Vector2.ZERO,30,Color("#22223482"))
	draw_set_transform(Vector2.ZERO)
	if is_instance_valid(channeler):
		draw_set_transform(Vector2.ZERO,0,Vector2(1,RADIUS.y/RADIUS.x))
		draw_circle(Vector2.ZERO,RADIUS.x,Color("#d789b22d"))
		draw_arc(Vector2.ZERO,RADIUS.x,0,TAU,64,Color("#ffafbb"),2,true)
		draw_set_transform(Vector2.ZERO)
		draw_arc(Vector2(0,-51),10,0,TAU,24,Color("#fff3bc"),2,true)
	draw_texture_rect(preload("res://art/field_props/moon.webp"),Rect2(-27,-62,54,65),false)
	if hp < STRENGTH:
		draw_polyline(PackedVector2Array([Vector2(-10,-32),Vector2(2,-27),Vector2(-3,-22),Vector2(12,-14)]),Color("#312e54"),2.2,true)
