extends RefCounted

const Bolt := preload("res://world/spell_bolt.gd")
const CLEARANCE := 7.0
const CORNER_GAP := 1.0
const START := 0
const END := 1
var floor_area := Rect2()
var boxes: Array[Rect2] = []
var graph := AStar2D.new()
var dirty := true

func configure(bounds: Rect2, covers: Array[Node], clearance := CLEARANCE) -> void:
	var layout: Array[Rect2] = []
	for cover in covers:
		if cover.hp > 0 and not cover.is_queued_for_deletion():
			layout.append(Rect2(cover.position-cover.HALF,cover.HALF*2).grow(clearance))
	if layout != boxes or bounds != floor_area:
		boxes = layout
		floor_area = bounds
		dirty = true

func _free(point: Vector2) -> bool:
	if point != point.clamp(floor_area.position,floor_area.end): return false
	for box in boxes:
		if point == point.clamp(box.position,box.end): return false
	return true

func _clear(a: Vector2, b: Vector2) -> bool:
	for box in boxes:
		if is_finite(Bolt.footprint_entry(a,b-a,box.get_center(),box.size*0.5)): return false
	return true

# A moving cart or knockback can leave a fighter inside the walking clearance.
func _outside(point: Vector2) -> Vector2:
	if _free(point): return point
	var best := point
	var distance := INF
	for box in boxes:
		var edge := box.grow(CORNER_GAP)
		var near := point.clamp(edge.position,edge.end)
		for other in [Vector2(edge.position.x,near.y),Vector2(edge.end.x,near.y),Vector2(near.x,edge.position.y),Vector2(near.x,edge.end.y)]:
			var cost := point.distance_squared_to(other)
			if cost < distance and _free(other):
				best = other
				distance = cost
	return best

func _connect_visible(id: int) -> void:
	var at := graph.get_point_position(id)
	for other in graph.get_point_ids():
		if other != id and _clear(at,graph.get_point_position(other)):
			graph.connect_points(id,other)

func _build() -> void:
	graph.clear()
	var id := 2
	for box in boxes:
		var edge := box.grow(CORNER_GAP)
		for corner in [edge.position,Vector2(edge.end.x,edge.position.y),edge.end,Vector2(edge.position.x,edge.end.y)]:
			if _free(corner):
				graph.add_point(id,corner)
				_connect_visible(id)
				id += 1
	dirty = false

func next_point(start: Vector2, goal: Vector2) -> Vector2:
	var escape := _outside(start)
	if escape != start: return escape
	goal = _outside(goal.clamp(floor_area.position,floor_area.end))
	if _clear(start,goal): return goal
	if dirty: _build()
	graph.add_point(START,start)
	_connect_visible(START)
	graph.add_point(END,goal)
	_connect_visible(END)
	var path := graph.get_point_path(START,END)
	graph.remove_point(END)
	graph.remove_point(START)
	for i in range(1,path.size()):
		if start.distance_squared_to(path[i]) > 0.0001: return path[i]
	return start

func can_step(start: Vector2, dest: Vector2) -> bool:
	for box in boxes:
		if not is_finite(Bolt.footprint_entry(start,dest-start,box.get_center(),box.size*0.5)): continue
		if start != start.clamp(box.position,box.end): return false
		var escape := _outside(start)
		if dest.distance_squared_to(escape) >= start.distance_squared_to(escape): return false
	return true
