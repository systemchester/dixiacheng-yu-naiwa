extends Node2D

enum Kind { ROOTS, FURNACE, BELL, STAR, RELIC }
const TITLES := ["盘根突刺", "熔炉裂焰", "沉钟回响", "星陨交错", "王陵秘技"]
const IMPACTS := [
	preload("res://art/sfx/boss_root.wav"), preload("res://art/sfx/boss_furnace.wav"),
	preload("res://art/sfx/boss_bell.wav"), preload("res://art/sfx/boss_star.wav"), preload("res://art/sfx/boss_bell.wav"),
]
const TAU_STEPS := 48
const FurnaceFlame := preload("res://world/furnace_flame.gd")
var flame: FurnaceFlame
const ROOT_RADII := [Vector2(36,22),Vector2(36,22),Vector2(49,29)]
const BELL_CORE := Vector2(65,26)
var inner_echo := false

var kind: Kind
var tint: Color
var zones: Array[PackedVector2Array] = []
var hollow := PackedVector2Array()
var progress := 0.0
var landing := false
var pursuit_step := 0
var impact_override: AudioStream
var impact_sound := AudioStreamPlayer2D.new()
var root_creak := AudioStreamPlayer2D.new()

func _ready() -> void:
	top_level = true
	z_index = -3
	impact_sound.volume_db = -8.0
	add_child(impact_sound)
	root_creak.stream = preload("res://art/sfx/root_creak.wav")
	root_creak.volume_db = -10.0
	add_child(root_creak)
	hide()

func _ellipse(center: Vector2, radius: Vector2) -> PackedVector2Array:
	var vertices := PackedVector2Array()
	for i in TAU_STEPS:
		vertices.append(center + Vector2.from_angle(TAU*i/TAU_STEPS) * radius)
	return vertices

func _beam(a: Vector2, b: Vector2, half_width: float) -> PackedVector2Array:
	var normal := (b-a).normalized().orthogonal() * half_width
	return PackedVector2Array([a-normal,b-normal,b+normal,a+normal])

func prepare(style: Kind, center: Vector2, direction: int, enraged: bool, color: Color, root_step := 0, echo := false) -> void:
	kind = style
	inner_echo = echo
	pursuit_step = root_step
	global_position = center
	tint = color
	zones.clear()
	hollow.clear()
	match kind:
		Kind.ROOTS:
			if pursuit_step > 0:
				zones.append(_ellipse(Vector2.ZERO,ROOT_RADII[pursuit_step-1]))
			else:
				for i in range(-1,2):
					zones.append(_ellipse(Vector2(i*76, absi(i)*-14), Vector2(36,25) if enraged else Vector2(32,21)))
		Kind.FURNACE:
			if flame == null: flame = FurnaceFlame.new()
			flame.direction = direction
			flame.reach = 265.0 if enraged else 205.0
		Kind.BELL:
			if inner_echo:
				zones.append(_ellipse(Vector2.ZERO,BELL_CORE))
			else:
				zones.append(_ellipse(Vector2.ZERO, Vector2(175,70) if enraged else Vector2(147,59)))
				hollow = _ellipse(Vector2.ZERO,BELL_CORE)
		Kind.STAR:
			var extent := Vector2(146,56) if enraged else Vector2(108,42)
			zones.append(_beam(-extent,extent,12))
			zones.append(_beam(Vector2(-extent.x,extent.y),Vector2(extent.x,-extent.y),12))
	advance(0.0,false)
	show()

func contains_point(world_point: Vector2) -> bool:
	var point := to_local(world_point)
	if not hollow.is_empty() and Geometry2D.is_point_in_polygon(point,hollow):
		return false
	for zone in zones:
		if Geometry2D.is_point_in_polygon(point,zone):
			return true
	return false

func land(sound_enabled: bool) -> void:
	if kind == Kind.FURNACE:
		_trace_flame()
		flame.scorch()
	advance(0.0,true)
	if sound_enabled:
		impact_sound.stream = impact_override if impact_override else IMPACTS[kind]
		impact_sound.pitch_scale = 0.79 if pursuit_step == 3 else (1.15 if pursuit_step > 0 else 1.0)
		if inner_echo: impact_sound.pitch_scale = 1.42
		impact_sound.play()

func advance(fraction: float, impact: bool) -> void:
	if kind == Kind.FURNACE and not impact: _trace_flame()
	progress = clampf(fraction,0,1)
	landing = impact
	queue_redraw()

func _trace_flame() -> void:
	flame.trace(global_position,get_tree().get_nodes_in_group("dungeon_cover"))
	zones = flame.zones

func _outline(points: PackedVector2Array, color: Color, width: float) -> void:
	var loop := points.duplicate()
	loop.append(points[0])
	draw_polyline(loop,color,width,true)

func _draw() -> void:
	var fill := Color(tint,0.17 + progress*0.22)
	var edge := tint.lerp(Color.WHITE,progress*0.75)
	if landing:
		fill = Color(tint,0.6*(1-progress))
		edge.a = 1-progress
	if kind == Kind.FURNACE:
		for shelter in flame.shadows:
			var shelter_ink := Color("#93ddce",edge.a*0.8)
			draw_rect(shelter,Color(shelter_ink,edge.a*0.14))
			var middle := shelter.get_center()
			draw_dashed_line(Vector2(shelter.position.x,middle.y),Vector2(shelter.end.x,middle.y),shelter_ink,1.2,6)
			if shelter.size.x >= 35 and shelter.size.y >= 12:
				draw_colored_polygon(PackedVector2Array([middle+Vector2(-5,-4),middle+Vector2(5,-4),middle+Vector2(4,1),middle+Vector2(0,5),middle+Vector2(-4,1)]),shelter_ink)
	for zone in zones:
		if hollow.is_empty():
			draw_colored_polygon(zone,fill)
		else:
			for i in zone.size():
				var next := (i+1)%zone.size()
				draw_colored_polygon(PackedVector2Array([zone[i],zone[next],hollow[next],hollow[i]]),fill)
			_outline(hollow,edge,2)
		_outline(zone,edge,2.5)
		if inner_echo and not landing:
			_outline(_ellipse(Vector2.ZERO,BELL_CORE*lerpf(0.95,0.15,progress)),Color("#ffe7b2"),2)
		if kind == Kind.FURNACE: flame.draw_strip(self,zone,progress,landing)
		if pursuit_step > 0 and not landing:
			var radii: Vector2 = ROOT_RADII[pursuit_step-1]
			draw_set_transform(Vector2.ZERO,0,Vector2(1,radii.y/radii.x))
			draw_arc(Vector2.ZERO,radii.x*lerpf(0.25,1,progress),-PI/2,TAU-PI/2,40,Color("#fff3c8"),1.8,true)
			draw_set_transform(Vector2.ZERO)
		if not landing:
			continue
		if progress >= 0.98: continue
		var middle := Rect2(zone[0],Vector2.ZERO)
		for pt in zone:
			middle = middle.expand(pt)
		var center := middle.get_center()
		match kind:
			Kind.ROOTS:
				for x in [-20, -6, 6, 20]:
					var base := center + Vector2(x,2)
					var height := 72.0 if pursuit_step == 3 else 52.0
					var tip := base + Vector2(x*0.42,-(height-absi(x)*0.8)*(1-progress))
					var bend := base.lerp(tip,0.52)+Vector2(signf(x if x != 0 else 1)*5,0)
					draw_colored_polygon(PackedVector2Array([base-Vector2(6,0),bend-Vector2(3.5,0),tip,bend+Vector2(3.5,0),base+Vector2(7,0)]),Color("#69462a",edge.a))
					draw_polyline(PackedVector2Array([base-Vector2(4,0),bend-Vector2(2,0),tip]),Color(edge, edge.a*0.9),1.8,true)
					draw_polyline(PackedVector2Array([base+Vector2(5,0),bend+Vector2(2,0),tip]),Color(Color.WHITE, edge.a*0.75),2.2,true)
				_draw_impact_rays(center, Vector2(54.0, 20.0), edge, progress)
			Kind.FURNACE, Kind.STAR:
				var a := (zone[0]+zone[3])*0.5
				var b := (zone[1]+zone[2])*0.5
				draw_line(a,b,Color(tint, edge.a * 0.65), maxf(2, 13*(1-progress)),true)
				draw_line(a,b,edge, maxf(1.5,8*(1-progress)),true)
				draw_line(a,b,Color(Color.WHITE, edge.a*0.85), maxf(1, 3.5*(1-progress)), true)
				_draw_impact_rays(center, Vector2(44.0, 18.0), edge, progress)
			Kind.BELL:
				var wave := PackedVector2Array()
				var ripple := PackedVector2Array()
				for i in zone.size():
					wave.append(zone[i]*(1-progress) if inner_echo else hollow[i].lerp(zone[i],progress))
					ripple.append(zone[i]*(1-progress*0.65) if inner_echo else hollow[i].lerp(zone[i],minf(1.0, progress*1.35)))
				_outline(wave,edge,3.4)
				_outline(ripple,Color(Color.WHITE, edge.a*0.75),1.8)
				_draw_impact_rays(center, Vector2(68.0, 24.0), edge, progress)
			Kind.RELIC:
				_draw_impact_rays(center, Vector2(58.0, 22.0), edge, progress)

func _draw_impact_rays(center: Vector2, radii: Vector2, edge: Color, prog: float) -> void:
	var fade := 1.0 - prog
	if prog < 0.35:
		draw_circle(center, lerpf(16.0, 4.0, prog / 0.35), Color(Color.WHITE, (1.0 - prog / 0.35) * 0.55))
	for i in 8:
		var ang := float(i) * TAU / 8.0 + 0.32
		var dir := Vector2(cos(ang) * radii.x, sin(ang) * radii.y)
		var p0 := center + dir * (0.28 + 0.58 * prog)
		var p1 := center + dir * (0.58 + 0.62 * prog)
		draw_line(p0, p1, Color(edge, fade * 0.85), 2.2 * fade + 0.6, true)
