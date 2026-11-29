extends Node2D

signal touched(origin_x: float)
signal returned_hit(enemy: Node2D, facing: int)
signal ally_hit(enemy: Node2D, facing: int)
signal breached(at: Vector2)
signal shielded(guard: Node2D, was_reflected: bool)
const BREACH_COLOR := Color("#ffd084")
const BODY_HALF := Vector2(22,18)
const REFLECT_SPEED_FACTOR := 1.65
const HERO_HALF := Vector2(24,17)
var caster_id := 0
var direction := Vector2.RIGHT
var speed := 205.0
var tracer := false
var acceleration := 0.0
var life := 1.8
var target: CharacterBody2D
var tint := Color("#a4ef9c")
var source_x := 0.0
var reflected := false
var return_age := 0.0
var breach_id := 0
const FLIGHT_OFFSET := Vector2(0, -48)
var launch_step := Vector2.ZERO
var launch_height_offset := 0.0
var flight_age := 0.0

func visual_offset() -> Vector2:
	return FLIGHT_OFFSET + launch_step + Vector2.DOWN * launch_height_offset * (1.0 - smoothstep(0, 0.22, flight_age))


func reflect() -> void:
	reflected = true
	add_to_group("returned_spell_bolts")
	breach_id = 0
	direction = -direction
	speed *= REFLECT_SPEED_FACTOR
	life = 1.4
	tint = Color("#ffe79d")
	queue_redraw()

# Entry time of the swept ground point into a footprint, or INF for a miss.
static func footprint_entry(start: Vector2, motion: Vector2, center: Vector2, half_size: Vector2) -> float:
	var offset := start-center
	var enter := 0.0
	var leave := 1.0
	for axis in 2:
		if is_zero_approx(motion[axis]):
			if absf(offset[axis]) > half_size[axis]: return INF
		else:
			var a := (-half_size[axis]-offset[axis])/motion[axis]
			var b := (half_size[axis]-offset[axis])/motion[axis]
			enter = maxf(enter,minf(a,b))
			leave = minf(leave,maxf(a,b))
			if enter > leave: return INF
	return enter

static func enemy_entry(start: Vector2, travel: Vector2, enemy: Node2D) -> float:
	if enemy.air_elevation > 54: return INF
	return footprint_entry(start,travel,enemy.global_position+Vector2(enemy.pull_x,0),BODY_HALF)

# The first body the returning bolt would reach if the nearby guard stayed out of its way.
func threatened_ally(guard: Node2D) -> Node2D:
	var travel := direction*speed*life
	var first := INF
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		first = minf(first,footprint_entry(global_position,travel,cover.global_position,cover.HALF))
	var ally: Node2D
	for other in get_tree().get_nodes_in_group("fighter_targets"):
		if other==guard: continue
		var t := enemy_entry(global_position,travel,other)
		if t<first:
			first=t
			ally=other
	return ally

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or not is_instance_valid(target):
		queue_free()
		return
	var start := global_position
	if reflected: return_age += delta
	var step := minf(delta,life)
	var speed_change := acceleration*step if not reflected else 0.0
	# Sweep the distance from the caster to the releasing hand as well, so a close shield still blocks.
	var motion := launch_step + direction*(speed+0.5*speed_change)*step
	launch_step = Vector2.ZERO
	flight_age += step
	speed += speed_change
	life -= delta
	var first := INF
	var obstacle: Node2D
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if cover.is_queued_for_deletion(): continue
		var time := footprint_entry(start,motion,cover.global_position,cover.HALF)
		if time < first:
			first = time
			obstacle = cover
	var body: Node2D
	if reflected or caster_id != 0:
		for enemy in get_tree().get_nodes_in_group("fighter_targets"):
			if not reflected and enemy.get_instance_id() == caster_id: continue
			var time := enemy_entry(start,motion,enemy)
			if time < first:
				first = time
				body = enemy
	if not reflected:
		var time := footprint_entry(start,motion,target.global_position,HERO_HALF)
		if time < first:
			first = time
			body = target
	global_position = start+motion*minf(first,1.0)
	if body == target:
		var incoming_x := target.global_position.x-signf(direction.x)*24 if not is_zero_approx(direction.x) else source_x
		touched.emit(incoming_x)
		if reflected: return
	elif body:
		var facing := 1 if direction.x >= 0 else -1
		if body.is_in_group("shield_bearers") and body.catch_bolt(direction,reflected):
			shielded.emit(body,reflected)
		elif reflected: returned_hit.emit(body,facing)
		else: ally_hit.emit(body,facing)
	elif obstacle:
		if breach_id != 0 and obstacle.get_instance_id() == breach_id:
			obstacle.strike(obstacle.CHARGE_DAMAGE,int(signf(direction.x)))
			if obstacle.hp <= 0: breached.emit(global_position)
		else:
			obstacle.strike(14 if reflected else 7)
	elif life > 0:
		queue_redraw()
		return
	if is_inside_tree() and get_parent() != null and (body != null or obstacle != null):
		var impact_at := global_position + visual_offset() + Vector2.DOWN * 4.0
		var dir := 1 if direction.x >= 0.0 else -1
		FlashFx.spawn(get_parent(), 5, impact_at, dir, 1.42 if reflected else 1.12, 0.16, tint)
		FlashFx.spawn(get_parent(), 2, impact_at, dir, 0.88 if reflected else 0.68, 0.14, tint.lightened(0.25))
	queue_free()

func _draw() -> void:
	draw_set_transform(visual_offset(), direction.angle())
	if tracer:
		draw_line(Vector2(-21,0), Vector2.ZERO, Color(tint,0.46), 3.0)
		draw_line(Vector2(-9,0), Vector2(2,0), tint.lightened(0.45), 2.0)
		return
	var tail := 48.0 if reflected else 36.0
	var halo_r := 15.0 if reflected else 11.5
	var pulse := 1.0 + 0.14 * sin(life * 24.0)
	draw_circle(Vector2.ZERO, halo_r * pulse, Color(tint, 0.22))
	draw_circle(Vector2.ZERO, halo_r * 0.68, Color(tint.lightened(0.35), 0.34))
	# 旋转符文护环与尾迹流线，增强飞行弹体的动势感。
	var ring_rot := life * 12.0
	draw_arc(Vector2.ZERO, halo_r * 0.92, ring_rot, ring_rot + PI * 0.72, 12, Color(tint.lightened(0.55), 0.82), 1.6, true)
	draw_arc(Vector2.ZERO, halo_r * 0.92, ring_rot + PI, ring_rot + PI * 1.72, 12, Color(Color.WHITE, 0.65), 1.4, true)
	draw_line(Vector2(-tail * 1.18, -3.5), Vector2(-10.0, -1.5), Color(tint.lightened(0.35), 0.45), 1.3, true)
	draw_line(Vector2(-tail * 1.10, 3.5), Vector2(-10.0, 1.5), Color(tint.lightened(0.35), 0.45), 1.3, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-tail, 0.0), Vector2(-6.0, -8.5), Vector2(14.5, 0.0), Vector2(-6.0, 8.5)]), Color(tint, 0.60))
	draw_colored_polygon(PackedVector2Array([Vector2(-tail * 0.68, 0.0), Vector2(-2.0, -4.4), Vector2(13.0, 0.0), Vector2(-2.0, 4.4)]), Color(tint.lightened(0.58), 0.94))
	draw_texture_rect(preload("res://art/field_props/star.webp"), Rect2(-6.5 * pulse, -6.5 * pulse, 14.0 * pulse, 13.0 * pulse), false, Color.WHITE if reflected else tint)
	draw_circle(Vector2(3.5, 0.0), 3.4 * pulse, Color.WHITE)
	for i in 5:
		var sx := -13.0 - float(i) * 7.2
		var sy := sin(life * 28.0 + float(i) * 1.55) * (4.8 + float(i % 2) * 1.8)
		draw_circle(Vector2(sx, sy), maxf(0.9, 2.2 - float(i) * 0.28), Color(tint.lightened(0.45), 0.82 - float(i) * 0.1))
	if reflected:
		draw_line(Vector2(-38,-6),Vector2(-8,-3),Color("#fff2b9"),2.5,true)
		draw_line(Vector2(-30,7),Vector2(-5,4),Color("#ffc56a"),2.2,true)
