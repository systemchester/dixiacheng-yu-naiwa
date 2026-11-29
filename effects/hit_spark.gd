extends Node2D

enum Kind { SLASH, HEAVY, GUARD, SHOCKWAVE, DUST }

var kind: Kind = Kind.SLASH
var spark_color := Color(1.0, 0.54, 0.24)
var facing_dir := 1
var _age := 0.0
var _duration := 0.20
var _angle_offset := 0.0


func setup(pos: Vector2, spark_kind: Kind, dir: int = 1, col: Color = Color(1.0, 0.54, 0.24)) -> void:
	global_position = pos
	kind = spark_kind
	facing_dir = -1 if dir < 0 else 1
	spark_color = col
	_angle_offset = randf_range(-0.42, 0.42)
	match kind:
		Kind.HEAVY:
			_duration = 0.26
		Kind.GUARD:
			_duration = 0.22
		Kind.SHOCKWAVE:
			_duration = 0.30
		Kind.DUST:
			_duration = 0.26
		_:
			_duration = 0.18


func _ready() -> void:
	z_index = 180
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / maxf(_duration, 0.001), 0.0, 1.0)
	var fade := 1.0 - t * t
	if kind == Kind.DUST:
		for i in range(4):
			var dist := (9.0 + 26.0 * t) * (-facing_dir)
			var pos := Vector2(dist * (0.45 + i * 0.2), -3.0 - 11.0 * t * (0.4 + 0.2 * i))
			var rad := (6.5 - 2.6 * t) * (0.8 + 0.12 * i)
			draw_circle(pos, maxf(rad, 0.5), Color(0.84, 0.78, 0.68, 0.45 * fade))
		return

	if kind == Kind.SHOCKWAVE:
		var rx := 22.0 + 88.0 * t
		var ry := 9.0 + 30.0 * t
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, ry / maxf(rx, 1.0)))
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 32, Color(spark_color.r, spark_color.g, spark_color.b, 0.8 * fade), 4.2 * (1.0 - 0.6 * t))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	if kind == Kind.GUARD:
		var radius := 16.0 + 46.0 * t
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(0.55, 0.88, 1.0, 0.85 * fade), 3.4 * fade)
		for i in range(6):
			var a := _angle_offset + TAU * float(i) / 6.0
			var p0 := Vector2.from_angle(a) * (radius * 0.45)
			var p1 := Vector2.from_angle(a) * (radius * 1.15)
			draw_line(p0, p1, Color(1.0, 0.98, 0.8, fade), 2.2 * fade)
		return

	var base_len := 44.0 if kind == Kind.HEAVY else 28.0
	var core_r := (13.0 if kind == Kind.HEAVY else 9.0) * (1.0 - 0.5 * t)
	draw_circle(Vector2.ZERO, maxf(core_r, 0.5), Color(1.0, 0.96, 0.82, 0.82 * fade))
	var ray_count := 6 if kind == Kind.HEAVY else 4
	for i in range(ray_count):
		var a := _angle_offset + (TAU / float(ray_count)) * float(i)
		var l0 := 7.0 + 16.0 * t
		var l1 := l0 + base_len * (1.0 - 0.35 * t)
		var dir_v := Vector2.from_angle(a)
		draw_line(dir_v * l0, dir_v * l1, Color(spark_color.r, spark_color.g, spark_color.b, 0.92 * fade), (4.0 if kind == Kind.HEAVY else 2.6) * fade)
	var arc_r := (30.0 if kind == Kind.HEAVY else 20.0) + 16.0 * t
	var sa := -0.9 + _angle_offset
	var ea := 0.9 + _angle_offset
	if facing_dir < 0:
		var old_sa := sa
		sa = PI - ea
		ea = PI - old_sa
	draw_arc(Vector2.ZERO, arc_r, sa, ea, 16, Color(1.0, 0.88, 0.48, 0.88 * fade), (3.6 if kind == Kind.HEAVY else 2.3) * fade)
