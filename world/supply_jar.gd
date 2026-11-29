extends "res://world/dungeon_cover.gd"

enum State { SEALED, OPEN, EMPTY }
signal picked_up(body: Node2D, amount: int)
const JADE := Color("#a5edbb")
const FONT := preload("res://arena/ui_font.tres")
const HEAL := 18
const LAND_TIME := 0.36
var state := State.SEALED
var hero: CharacterBody2D
var age := 0.0

func _ready() -> void:
	super._ready()
	add_to_group("dungeon_supplies")
	hp = 1
	if state == State.OPEN:
		_open()
		age = LAND_TIME
	else:
		set_physics_process(false)

func _open() -> void:
	state = State.OPEN
	hp = 0
	age = 0
	remove_from_group("dungeon_cover")
	set_deferred("collision_layer",0)
	set_physics_process(true)
	queue_redraw()

func strike(amount: int, _direction := 0) -> void:
	if state != State.SEALED or amount<=0 or is_queued_for_deletion(): return
	_open()
	broken.emit()

func _reachable(feet: Vector2, height: float) -> bool:
	return height<22 and ((feet-global_position)/Vector2(26,16)).length_squared()<=1

func _hero_in_reach() -> bool:
	return Journey.hp>0 and Journey.hp<Journey.MAX_HP and _reachable(hero.global_position,hero.elevation)

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or Journey.changing: return
	age += delta
	queue_redraw()
	if age>=LAND_TIME and _hero_in_reach():
		var amount := mini(HEAL,Journey.MAX_HP-Journey.hp)
		Journey.hp += amount
		_finish(hero,amount)

func take_draught(mob: Node2D) -> void:
	if state!=State.OPEN or age<LAND_TIME or Journey.changing or _hero_in_reach(): return
	if mob.dead or mob.hp>=mob.max_hp or not _reachable(mob.global_position+Vector2(mob.pull_x,0),mob.air_elevation): return
	var amount := mini(HEAL,mob.max_hp-mob.hp)
	mob.hp += amount
	mob.health_changed.emit(mob.hp)
	_finish(mob,amount)

func _finish(body: Node2D, amount: int) -> void:
	state = State.EMPTY
	set_physics_process(false)
	hide()
	picked_up.emit(body,amount)
	queue_free()

func _draw() -> void:
	var ink := Color("#302728")
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.32))
	draw_circle(Vector2.ZERO,24 if state==State.SEALED else 12,Color("#261d2780"))
	draw_set_transform(Vector2.ZERO)
	if state==State.SEALED:
		draw_texture_rect(preload("res://art/field_props/jar.webp"),Rect2(-23,-43,46,45),false)
	else:
		var t := minf(age/LAND_TIME,1)
		draw_set_transform(Vector2(0,-(1-t)*22-56*t*(1-t)-absf(sin(age*3))*2))
		draw_texture_rect(preload("res://art/field_props/potion.webp"),Rect2(-9,-23,18,24),false)
		if t>=1:
			draw_string_outline(FONT,Vector2(-40,-25),"恢复药",HORIZONTAL_ALIGNMENT_CENTER,80,12,3,ink)
			draw_string(FONT,Vector2(-40,-25),"恢复药",HORIZONTAL_ALIGNMENT_CENTER,80,12,JADE)
