extends Node2D

const FONT := preload("res://arena/ui_font.tres")
const LAND_TIME := 0.42
const PICKUP_REACH := Vector2(40,21)
var amount := 0
var hoard := false
var age := 0.0
var toss_x := 0.0
var carried := false

func _physics_process(delta: float) -> void:
	age += delta
	queue_redraw()

func can_pick_up(feet: Vector2) -> bool:
	return not carried and age >= LAND_TIME and ((feet-global_position)/PICKUP_REACH).length_squared() <= 1

func lift() -> void:
	carried = true
	hide()
	set_physics_process(false)

func put_down(at: Vector2, bonus: int) -> void:
	global_position = at
	carried = false
	amount += bonus
	toss_x = 0
	age = 0
	show()
	set_physics_process(true)
	queue_redraw()

func _draw() -> void:
	var t := minf(age/LAND_TIME,1)
	var arc := 32.0 * 4.0*t*(1.0-t)
	var bounce := clampf((age-LAND_TIME)/0.16,0,1)
	arc += 4.0*sin(PI*bounce)
	var ground := Vector2(toss_x*(1.0-t),0)
	draw_set_transform(ground,0,Vector2(1,0.26))
	draw_circle(Vector2.ZERO,13 if hoard else 10,Color("#241a1c91"))
	draw_set_transform(ground+Vector2(0,-arc))
	var size := Vector2(31,21) if hoard else Vector2(20,13)
	draw_texture_rect(preload("res://art/field_props/coins.webp"),Rect2(Vector2(-size.x/2,2-size.y),size),false)
	var shine := maxf(0.0,cos(age*4.4+amount))
	if shine > 0.65:
		var radius := 4.0*(shine-0.65)/0.35
		draw_line(Vector2(4,-11-radius),Vector2(4,-11+radius),Color("#fff6c1"),1.5)
		draw_line(Vector2(4-radius,-11),Vector2(4+radius,-11),Color("#fff6c1"),1.5)
	if hoard or Input.is_key_pressed(KEY_ALT):
		var caption := "%d 金币" % amount
		draw_string_outline(FONT,Vector2(-42,-17),caption,HORIZONTAL_ALIGNMENT_CENTER,84,12,3,Color("#331e14"))
		draw_string(FONT,Vector2(-42,-17),caption,HORIZONTAL_ALIGNMENT_CENTER,84,12,Color("#ffe59a"))
