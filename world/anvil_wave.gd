extends Node2D

signal touched(from_x: float)
const Bolt := preload("res://world/spell_bolt.gd")
const EMBERS := preload("res://art/journey/elemental/firewall.png")
const REACH := 245.0
const SPEED := 310.0
const DEPTH := 19.0
const CLEARANCE := 33.0
const IMPULSE := 18
var facing := 1
var remaining := REACH
var travel_speed := SPEED
var body_clearance := CLEARANCE
var target: CharacterBody2D
var struck_player := false
var weapon_damage := 0
var hit_bodies: Dictionary[int,bool] = {}

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion(): return
	if (weapon_damage == 0 and not is_instance_valid(target)) or Journey.changing:
		queue_free()
		return
	var travel := minf(remaining,travel_speed*delta)
	var step := Vector2(facing*travel,0)
	var first := INF
	var obstacle: Node2D
	var shield: Node2D
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for cover in covers:
		if cover.hp <= 0 or cover.is_queued_for_deletion(): continue
		var entry := Bolt.footprint_entry(global_position,step,cover.global_position,cover.HALF)
		if entry < first:
			first = entry
			obstacle = cover
	if weapon_damage > 0:
		for guard in get_tree().get_nodes_in_group("shield_bearers"):
			if guard.dead or guard.guard_left <= 0 or guard.face == facing or guard.airborne or guard.pull_active: continue
			var contact := Bolt.footprint_entry(global_position,step,guard.global_position,Vector2(12,DEPTH))
			if contact < first:
				first = contact
				shield = guard
				obstacle = null
		for mob in get_tree().get_nodes_in_group("fighter_targets"):
			if mob.air_elevation >= body_clearance or hit_bodies.has(mob.get_instance_id()): continue
			var feet: Vector2 = mob.global_position+Vector2(mob.pull_x,0)
			var contact := Bolt.footprint_entry(global_position,step,feet,Vector2(12,DEPTH))
			if contact >= first: continue
			hit_bodies[mob.get_instance_id()] = true
			_hit_body(mob,feet.x-facing*24)
		for seal in get_tree().get_nodes_in_group("abyss_seals"):
			var id := seal.get_instance_id()
			if hit_bodies.has(id): continue
			var entry := Bolt.footprint_entry(global_position,step,seal.global_position,Vector2(22,DEPTH+10))
			if entry < first and seal.try_hit(global_position,facing,travel,DEPTH,0,weapon_damage,covers):
				hit_bodies[id] = true
	elif not struck_player and target.elevation < CLEARANCE:
		var contact := Bolt.footprint_entry(global_position,step,target.global_position,Vector2(12,DEPTH))
		if contact < first:
			struck_player = true
			touched.emit(target.global_position.x-facing*24)
	global_position += step*minf(1,first)
	remaining -= travel
	if shield:
		shield.receive_weapon_hit(weapon_damage,facing,0.0,shield.position.x-facing*24)
	elif obstacle:
		obstacle.strike(weapon_damage if weapon_damage > 0 else IMPULSE,facing)
	if shield or obstacle or remaining <= 0:
		queue_free()
	queue_redraw()

func _hit_body(mob: Node2D, source_x: float) -> void:
	mob.receive_weapon_hit(weapon_damage,facing,0.0,source_x)

func _ready() -> void:
	var fx := preload("res://effects/pixel_fx.gd")
	if weapon_damage > 0:
		for rect: Rect2 in [Rect2(-55,-42,51,67),Rect2(-52,-79,71,125)]:
			var sprite := fx.tile(self,EMBERS,Rect2(0,256,128,128),Vector2.ZERO)
			sprite.position = rect.position*Vector2(facing,1)
			sprite.scale = rect.size/128.0*Vector2(facing,1)
			if rect.size.x == 51: sprite.modulate = Color(1,0.72,0.49,0.68)
			fx.grid(sprite,Vector2(128,128),6,12,23,travel_speed/9.0,true)
		return
	var visual := ColorRect.new()
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.position = Vector2(-42*facing,-29)
	visual.size = Vector2(62,42)
	visual.scale.x = facing
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://effects/anvil_wave.gdshader")
	paint.set_shader_parameter("started",fx.seconds)
	paint.set_shader_parameter("speed",travel_speed)
	visual.material = paint
	add_child(visual)
