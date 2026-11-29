extends "res://world/dungeon_cover.gd"

signal swept
const Bolt := preload("res://world/spell_bolt.gd")
const FOAM := Color("#abf5fa")
const REACH := 165.0
const DEPTH := 23.0
const SPEED := 510.0
const FADE := 0.27
var side := 0
var front := 0.0
var previous := 0.0
var limit := REACH
var fading := 0.0
var hit := {}

func _ready() -> void:
	super._ready()
	set_physics_process(false)

func strike(amount: int, direction := 0) -> void:
	if side != 0 or amount <= 0 or direction == 0 or is_queued_for_deletion(): return
	side = signi(direction)
	hp = 0
	remove_from_group("dungeon_cover")
	set_deferred("collision_layer",0)
	broken.emit()
	set_physics_process(true)
	queue_redraw()

func crosses(body: Node2D, feet: Vector2, height := 0.0) -> bool:
	var along := (feet.x-global_position.x)*side
	if height >= 48 or absf(feet.y-global_position.y)>DEPTH or along < previous or along > front or hit.has(body.get_instance_id()):
		return false
	hit[body.get_instance_id()] = true
	return true

func reach_until_cover(direction: int, covers: Array) -> float:
	var extent := REACH
	var ray := Vector2(direction*REACH,0)
	for cover in covers:
		if cover == self: continue
		var entry := Bolt.footprint_entry(global_position,ray,cover.global_position,cover.HALF+Vector2(0,DEPTH))
		extent = minf(extent,entry*REACH)
	return extent

func in_lane(feet: Vector2, elevation: float, direction: int, extent: float) -> bool:
	var offset := feet-global_position
	return elevation < 48 and offset.x*direction >= 0 and offset.x*direction <= extent and absf(offset.y) <= DEPTH

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or Journey.changing: return
	if fading > 0:
		fading -= delta
		if fading <= 0: queue_free()
	else:
		limit = minf(limit,reach_until_cover(side,get_tree().get_nodes_in_group("dungeon_cover")))
		previous = front
		front = minf(limit,front+SPEED*delta)
		swept.emit()
		if front >= limit: fading = FADE
	queue_redraw()

func _draw() -> void:

	if side != 0:
		var alpha := fading/FADE if fading>0 else 1.0
		draw_set_transform(Vector2.ZERO,0,Vector2(side,1))
		var start := maxf(0,front-79)
		var body := PackedVector2Array([Vector2(start,-5),Vector2(front*0.8,-DEPTH+3),Vector2(front,-DEPTH),Vector2(front,DEPTH),Vector2(start,8)])
		if front > 1:
			draw_colored_polygon(body,Color(0.25,0.72,0.86,0.52*alpha))
			for i in 6:
				var y := (i-2.5)*7.0
				var x := maxf(start,front-9-6*sin(i*4.0))
				draw_line(Vector2(start,y*0.4),Vector2(x,y),Color(0.72,0.97,1.0,0.85*alpha),2,true)
				draw_line(Vector2(x,y),Vector2(front,y-5-i%3),Color(FOAM,alpha),2,true)
		draw_set_transform(Vector2.ZERO)
	draw_texture_rect(preload("res://art/field_props/tank.webp"),Rect2(-25,-53,50,56),false,Color.WHITE if side == 0 else Color("#a0abad"))
