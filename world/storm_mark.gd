extends "res://world/elemental_spell.gd"

signal aim_locked
signal thunder_landed

const TRACK_DELAY := 0.64
const HOLD_BEFORE_BOLT := 0.20
const TRACK_SPEED := 345.0
var locked := false

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion(): return
	if is_instance_valid(target) and is_instance_valid(shooter) and not shooter.dead and not Journey.changing:
		if not locked:
			if launched and wait_left <= HOLD_BEFORE_BOLT:
				locked = true
				aim_locked.emit()
			else:
				global_position = global_position.move_toward(target.global_position,TRACK_SPEED*delta)
	var previous_frame := frame
	super._physics_process(delta)
	if not is_queued_for_deletion() and locked and previous_frame < FIRST_HIT[kind] and frame >= FIRST_HIT[kind]:
		thunder_landed.emit()

func _draw_warning() -> void:
	super._draw_warning()
	var radius: Vector2 = RADII[kind]
	var color := Color("#ffdd89") if locked else Color("#9bf2ff")
	if locked:
		var remaining := wait_left+maxf(0,FIRST_HIT[kind]/FPS-age)
		var fraction := clampf(remaining/(HOLD_BEFORE_BOLT+FIRST_HIT[kind]/FPS),0,1)
		warning.draw_set_transform(Vector2.ZERO,0,Vector2(1,radius.y/radius.x))
		warning.draw_circle(Vector2.ZERO,radius.x,Color("#ffc95538"))
		warning.draw_arc(Vector2.ZERO,radius.x,0,TAU,40,color,2,true)
		warning.draw_arc(Vector2.ZERO,maxf(3,radius.x*fraction),0,TAU,40,Color("#fff4d6"),1.5,true)
	warning.draw_set_transform(Vector2.ZERO)
	for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var edge := axis*radius
		var start := edge+axis*(1 if locked else 8)
		var end := edge-axis*(9 if locked else 1)
		warning.draw_line(start,end,Color("#162435"),4,true)
		warning.draw_line(start,end,color,2,true)
	if locked:
		warning.draw_circle(Vector2.ZERO,5,Color("#302134"))
		warning.draw_circle(Vector2.ZERO,3,color)
