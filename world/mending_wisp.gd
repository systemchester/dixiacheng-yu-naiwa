extends Node2D

signal intercepted
signal delivered(ally: Node2D, amount: int)

const Bolt := preload("res://world/spell_bolt.gd")
const JADE := Color("#99f7bd")
const SPEED := 190.0
const GUARD_SIZE := Vector2(22,16)
var patient: Node2D
var hero: CharacterBody2D
var life := 1.6
var heading := Vector2.RIGHT

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion(): return
	if Journey.changing or not is_instance_valid(patient) or patient.dead or not is_instance_valid(hero):
		queue_free()
		return
	var feet: Vector2 = patient.global_position+Vector2(patient.pull_x,0)
	var start := global_position
	var motion := start.move_toward(feet,SPEED*minf(delta,life))-start
	if not motion.is_zero_approx(): heading = motion.normalized()
	life -= delta
	var arrival := Bolt.footprint_entry(start,motion,feet,Vector2(13,9))
	var guard := INF
	if hero.elevation < 45 and hero.is_guarding_from(hero.global_position.x-heading.x*24):
		guard = Bolt.footprint_entry(start,motion,hero.global_position,GUARD_SIZE)
	var wall := INF
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		wall = minf(wall,Bolt.footprint_entry(start,motion,cover.global_position,cover.HALF))
	var first := minf(wall,minf(guard,arrival))
	global_position += motion*minf(1.0,first)
	queue_redraw()
	if first == INF and life > 0: return
	queue_free()
	if first == INF or first == wall: return
	if guard < arrival:
		intercepted.emit()
		return
	var amount := mini(patient.max_hp-patient.hp,ceili(patient.max_hp*0.22))
	if amount > 0:
		patient.hp += amount
		patient.health_changed.emit(patient.hp)
		delivered.emit(patient,amount)

func _draw() -> void:
	var center := Vector2(0,-44+sin(life*17)*2)
	draw_line(center-heading*22,center,Color(JADE,0.54),4,true)
	draw_circle(center,11,Color("#63dca547"))
	draw_arc(center,9,-life*7,-life*7+PI*1.45,20,JADE,1.6,true)
	draw_texture_rect(preload("res://art/field_props/wisp.webp"),Rect2(center-Vector2(10,10),Vector2(20,20)),false)
