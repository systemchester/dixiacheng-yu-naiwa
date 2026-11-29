extends Node2D

const FONT = preload("res://arena/ui_font.tres")
var destination := ""
var way := Vector2i.RIGHT
var room_target := -1
var route_label := ""
var locked := false
var boss_gate := false
var guided := false
var phase := 0.0
const RELEASE_TIME := 0.66
const DARK := Color("#211d25")
const SEALED_GATE := preload("res://art/field_props/sealed_gate.webp")
const OPEN_GATE := preload("res://art/field_props/rift_gate.webp")
# The arch mesh and its sorting pivots share a local frame at the threshold.
const ARCH_SCALE := 0.70
const BACK_ARCH := Vector2(164,162)
const FRONT_ARCH := Vector2(184,186)
const SIDE_FAR := Vector2(-53,-33)
const SIDE_NEAR := Vector2(43,34)
const GOLD := Color("#ffd787")
const BOSS := Color("#ff887a")
const SIDE := Color("#a7ddd5")
const OUTWARD := {Vector2i.LEFT:&"move_left",Vector2i.RIGHT:&"move_right",Vector2i.UP:&"move_up",Vector2i.DOWN:&"move_down"}
const ARROWS := {Vector2i.LEFT:"←",Vector2i.RIGHT:"→",Vector2i.UP:"↑",Vector2i.DOWN:"↓"}
var dungeon_exit := false
var release_left := 0.0
var waiting_at_seal := false
var outward_held := false
var sealed_surfaces: Array[MeshInstance2D] = []
var open_surfaces: Array[MeshInstance2D] = []
var inscription: Node2D
var threshold_shadow: Polygon2D
var viewer: Node2D
var occlusion := ShaderMaterial.new()

func _ready() -> void:
	if not dungeon_exit: return
	scale = Vector2.ONE * ARCH_SCALE
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	occlusion.shader = preload("res://world/portal_occlusion.gdshader")
	occlusion.set_shader_parameter("side",float(way.x))
	occlusion.set_shader_parameter("side_edges",Vector2(SIDE_FAR.x,SIDE_NEAR.x)*ARCH_SCALE)
	occlusion.set_shader_parameter("side_depths",Vector2(SIDE_FAR.y,SIDE_NEAR.y)*ARCH_SCALE)
	_build_arch()
	_update_arch()

func _inside(feet: Vector2) -> bool:
	var offset := feet-global_position
	if way.x: return absf(offset.y) <= 54 and offset.x*way.x >= 0
	return absf(offset.x) <= 43 and offset.y*way.y >= 0

func set_sealed(value: bool, feet: Vector2) -> void:
	if locked == value: return
	locked = value
	release_left = 0.0 if locked else RELEASE_TIME
	waiting_at_seal = not locked and _inside(feet)
	outward_held = Input.is_action_pressed(OUTWARD[way])
	if is_node_ready() and dungeon_exit: _update_arch()
	queue_redraw()

func can_enter(feet: Vector2) -> bool:
	if locked: return false
	if not _inside(feet):
		waiting_at_seal = false
		return false
	if waiting_at_seal:
		var pressed := Input.is_action_pressed(OUTWARD[way])
		var fresh := pressed and not outward_held
		outward_held = pressed
		if not fresh: return false
		waiting_at_seal = false
	return true

func _process(delta: float) -> void:
	phase = fmod(phase + delta * 2.5, TAU)
	release_left = maxf(0,release_left-delta)
	if dungeon_exit:
		_update_arch()
	else:
		queue_redraw()

func _draw() -> void:
	if dungeon_exit: return
	var color := Color("#97f1df")
	var pulse := 0.70 + 0.2 * sin(phase)
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, 33, Color(color,0.19))
	draw_arc(Vector2.ZERO,33,0,TAU,36,Color(color,pulse),3)
	draw_set_transform(Vector2.ZERO)
	var forward := Vector2(way)
	var tip := Vector2(0,-23) + forward * (3.0 + 2.5 * sin(phase))
	for dy in [-1,1]:
		draw_line(tip-forward*10+forward.orthogonal()*dy*7,tip,color,3)
	var box := Rect2(-43,-90,86,23)
	draw_rect(box,Color("#17202bef"))
	draw_rect(Rect2(box.position,Vector2(2,23)),color)
	draw_string(FONT,Vector2(box.position.x,-73),route_label,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,13,color)

func _foot(u: float) -> Vector2:
	if way.x != 0:
		# Equally wide stones occupy less screen space at the distant jamb.
		var near_weight := 0.72*u/(1.0-0.28*u)
		var point := SIDE_FAR.lerp(SIDE_NEAR,near_weight)
		return Vector2(point.x*way.x,point.y)
	var size := BACK_ARCH if way.y < 0 else FRONT_ARCH
	return Vector2((u-0.5)*size.x,0)

func _project(u: float, v: float, sealed: bool) -> Vector2:
	var foot := _foot(u)
	var size := BACK_ARCH if way.y < 0 else FRONT_ARCH
	var height := size.y
	if way.x != 0:
		height = lerpf(137,216,inverse_lerp(SIDE_FAR.y,SIDE_NEAR.y,foot.y))
	# In the sealed artwork the left plinth is higher than the right.
	var baseline := lerpf(0.86,0.98,u) if sealed else 0.98
	var above := baseline-v
	if way.x == 0: foot.x *= 1.0-0.065*above
	return foot+Vector2.UP*above*height

func _build_arch() -> void:
	threshold_shadow = Polygon2D.new()
	threshold_shadow.z_index = -1
	threshold_shadow.color = Color("#21172255")
	var outline := PackedVector2Array()
	for i in 48:
		var angle := TAU*i/48
		outline.append(_foot(0.5+0.53*cos(angle))+Vector2(0,8*sin(angle)))
	threshold_shadow.polygon = outline
	add_child(threshold_shadow)
	# A recessed stone silhouette gives the arch a visible outer return.
	_add_section(0,1,-48,Vector2(way.x*12,-7),true)
	var edges := PackedFloat32Array([0,0.2,0.4,0.6,0.8,1]) if way.x else PackedFloat32Array([0,0.2,0.8,1])
	for i in edges.size()-1:
		var center := (edges[i]+edges[i+1])*0.5
		var depth := _foot(center).y if way.x else (-9.0 if i==1 else 3.0)
		_add_section(edges[i],edges[i+1],depth,Vector2.ZERO,false)
	inscription = Node2D.new()
	inscription.scale = Vector2.ONE / ARCH_SCALE
	inscription.z_index = 1
	inscription.position = Vector2(-way.x*22,28 if way.x else (2 if way.y>0 else 13))
	add_child(inscription)
	inscription.draw.connect(_draw_inscription)

func _add_section(left: float, right: float, depth: float, offset: Vector2, backing: bool) -> void:
	# Each section sorts at its own footprint alongside actors. Vertices remain
	# in their original projected positions regardless of the sorting anchor.
	var section := Node2D.new()
	section.position.y = depth
	add_child(section)
	for sealed: bool in [true,false]:
		var mesh_node := MeshInstance2D.new()
		mesh_node.material = occlusion
		mesh_node.texture = SEALED_GATE if sealed else OPEN_GATE
		mesh_node.mesh = _surface_mesh(left,right,sealed,backing)
		mesh_node.position = offset-section.position
		section.add_child(mesh_node)
		if sealed: sealed_surfaces.append(mesh_node)
		else: open_surfaces.append(mesh_node)

func _surface_mesh(left: float, right: float, sealed: bool, backing: bool) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var steps := maxi(1,ceili((right-left)*16))
	for i in steps+1:
		var u := lerpf(left,right,float(i)/steps)
		var shade := lerpf(0.80,1.0,u) if way.x else 1.0
		var tint := Color("#56485b") if backing else Color(shade,shade,shade)
		for v: float in [0.0,1.0]:
			vertices.append(_project(u,v,sealed))
			uv.append(Vector2(u,v))
			colors.append(tint)
		if i < steps:
			var j := 2*i
			indices.append_array(PackedInt32Array([j,j+1,j+2,j+2,j+1,j+3]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _update_arch() -> void:
	occlusion.set_shader_parameter("threshold",global_position)
	if is_instance_valid(viewer):
		occlusion.set_shader_parameter("hero_feet",viewer.global_position)
		occlusion.set_shader_parameter("elevation",viewer.elevation)
	var reveal := 0.0 if locked else smoothstep(0.0,RELEASE_TIME,RELEASE_TIME-release_left)
	var light := 0.96+0.04*sin(phase)
	for node in open_surfaces:
		node.visible = reveal > 0
		node.self_modulate = Color(light,light,1,reveal)
	for node in sealed_surfaces:
		node.visible = reveal < 1
		node.self_modulate.a = 1.0-reveal
	inscription.visible = reveal > 0.45
	if inscription.visible:
		inscription.modulate.a = smoothstep(0.45,1.0,reveal)
		inscription.queue_redraw()

func _draw_inscription() -> void:
	var ink := BOSS if boss_gate else (GOLD if guided else SIDE)
	var label := ("首领 · " if boss_gate else "") + route_label
	var arrow: String = ARROWS[way]
	label = label + "  " + arrow if way == Vector2i.RIGHT else arrow + "  " + label
	var pos := Vector2(-80,0)
	inscription.draw_string_outline(FONT,pos,label,HORIZONTAL_ALIGNMENT_CENTER,160,14,4,DARK)
	inscription.draw_string(FONT,pos,label,HORIZONTAL_ALIGNMENT_CENTER,160,14,ink)
