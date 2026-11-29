extends Node2D

signal tripped(body: Node2D)
signal cut
const HALF := Vector2(12,28)
const HEIGHT := 29.0
const ARM_TIME := 0.50
const TWINE := Color("#ffd988")
const Combat := preload("res://actors/combat.gd")
var hunter: Node2D
var hero: CharacterBody2D
var age := 0.0
var spent := false

func _ready() -> void:
	add_to_group("hunting_wires")

func touches(feet: Vector2, height: float) -> bool:
	var gap := (feet-global_position).abs()
	return height < HEIGHT and gap.x <= HALF.x and gap.y <= HALF.y

func try_cut(origin: Vector2, facing: int, reach: float, elevation: float, covers: Array) -> void:
	var contact := Vector2(global_position.x,clampf(origin.y,global_position.y-HALF.y,global_position.y+HALF.y))
	var gap := contact-origin
	if not spent and elevation < HEIGHT and gap.x*facing >= -4 and gap.x*facing <= reach and absf(gap.y) <= 12 and not Combat.blocked(covers,origin,contact):
		sever()

func sever() -> void:
	if spent: return
	retire()
	cut.emit()

func retire() -> void:
	spent = true
	remove_from_group("hunting_wires")
	set_physics_process(false)
	queue_free()

func _physics_process(delta: float) -> void:
	age += delta
	queue_redraw()
	if age >= 7.0:
		retire()
		return
	if age < ARM_TIME: return
	var victim: Node2D
	if touches(hero.global_position,hero.elevation):
		victim = hero
	else:
		for mob in get_tree().get_nodes_in_group("fighter_targets"):
			if mob != hunter and touches(mob.global_position+Vector2(mob.pull_x,0),mob.air_elevation):
				victim = mob
				break
	if victim:
		retire()
		tripped.emit(victim)

func _draw() -> void:
	var tension := clampf(age/ARM_TIME,0,1)
	var ends := PackedVector2Array()
	for side in [-1,1]:
		var foot := Vector2(-side*3,side*HALF.y)
		var tip := foot+Vector2(0,-16)
		draw_texture_rect(preload("res://art/field_props/stake.webp"),Rect2(foot+Vector2(-4,-18),Vector2(8,20)),false)
		ends.append(tip+Vector2(0,4))
	var middle := Vector2(0,lerpf(-1,-12,tension))
	var line := PackedVector2Array([ends[0],middle,ends[1]])
	draw_polyline(line,Color("#4c3527"),4,true)
	draw_polyline(line,TWINE if tension==1 else Color("#b58d66"),1.7,true)
	for side in [-1,1]:
		var knot := middle.lerp(ends[(side+1)/2],0.46)
		draw_line(knot+Vector2(-3,-2),knot+Vector2(3,2),Color("#ffebac"),2,true)
	draw_colored_polygon(PackedVector2Array([middle+Vector2(-4,0),middle+Vector2(4,1),middle+Vector2(1,7)]),Color("#cf5946"))
