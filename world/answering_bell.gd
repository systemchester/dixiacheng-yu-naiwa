extends "res://world/dungeon_cover.gd"

signal rang(answered: bool)
const TEAL := Color("#adfff0")
const BRONZE := Color("#d8a661")
var guardian: Node2D
var shimmer := 0.0
var ready_to_answer := false

func _ready() -> void:
	super._ready()
	barricade = false

func _in_echo() -> bool:
	return is_instance_valid(guardian) and not guardian.dead and guardian.next_heavy and guardian.telegraph > 0 and guardian.signature.visible and guardian.signature.contains_point(global_position)

func _physics_process(delta: float) -> void:
	var ready_now := hp > 0 and _in_echo()
	if ready_to_answer != ready_now or shimmer > 0 or ready_now:
		ready_to_answer = ready_now
		shimmer = maxf(0,shimmer-delta)
		queue_redraw()

func strike(amount: int, direction := 0) -> void:
	if hp <= 0 or amount <= 0 or is_queued_for_deletion(): return
	var answered := _in_echo()
	if not answered and shimmer > 0: return
	shimmer = 0.26
	if answered:
		guardian.silence_echo()
		barricade = true
		super.strike(hp,direction)
	rang.emit(answered)
	queue_redraw()

func _draw() -> void:
	var ink := Color("#332f33")
	var active := ready_to_answer or hp<=0
	var light := TEAL if active else BRONZE
	var swing := sin(shimmer*48)*shimmer*0.42
	if active or shimmer>0:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,0.39))
		var phase := (1.0-splinters/0.22) if hp<=0 else (1.0-shimmer/0.26)
		draw_arc(Vector2.ZERO,30+phase*(64 if hp<=0 else 9),0,TAU,48,Color(light,0.8),2,true)
		draw_set_transform(Vector2.ZERO)
	draw_set_transform(Vector2.ZERO,swing*0.3)
	draw_texture_rect(preload("res://art/field_props/bell.webp"),Rect2(-32,-81,64,84),false,Color(1.12,1.20,1.15) if active else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if hp<=0:
		draw_polyline(PackedVector2Array([Vector2(2,-52),Vector2(-2,-41),Vector2(5,-35),Vector2(0,-26)]),ink,3,true)
