extends RefCounted

const Cover := preload("res://world/dungeon_cover.gd")
const DEPTH := 25.0
const FENCE_DAMAGE := 18
var direction := 1
var reach := 205.0
var zones: Array[PackedVector2Array] = []
var shadows: Array[Rect2] = []
var blockers: Array[Node2D] = []
var receivers: Array[Node2D] = []

func _strip(front: float, back: float, low: float, high: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(front*direction,low),Vector2(back*direction,low),Vector2(back*direction,high),Vector2(front*direction,high)])

func trace(origin: Vector2, covers: Array[Node]) -> void:
	zones.clear()
	shadows.clear()
	blockers.clear()
	receivers.clear()
	var edges: Array[float] = [-DEPTH,DEPTH]
	var faces: Array[Rect2] = []
	var fixed: Array[Node2D] = []
	for cover in covers:
		if cover.get_script() != Cover or cover.hp <= 0: continue
		var relative: Vector2 = cover.global_position-origin
		var depth: float = cover.HALF.y
		var low := maxf(-DEPTH,relative.y-depth)
		var high := minf(DEPTH,relative.y+depth)
		var x: float = relative.x*direction-cover.HALF.x
		if low >= high or x >= reach or relative.x*direction <= 0: continue
		faces.append(Rect2(x,low,cover.HALF.x*2,high-low))
		fixed.append(cover)
		if not low in edges: edges.append(low)
		if not high in edges: edges.append(high)
	edges.sort()
	# Adjacent strips may see different front faces when two obstacles overlap.
	for i in range(edges.size()-1):
		var low := edges[i]
		var high := edges[i+1]
		var y := (low+high)*0.5
		var nearest := -1
		var stop := reach
		for j in faces.size():
			var face := faces[j]
			if y > face.position.y and y < face.end.y and face.position.x < stop:
				nearest = j
				stop = face.position.x
		if stop > -16: zones.append(_strip(-16,stop,low,high))
		if nearest < 0: continue
		var cover := fixed[nearest]
		if not cover in receivers: receivers.append(cover)
		var start := faces[nearest].end.x
		if start < reach:
			shadows.append(Rect2(Vector2(start*direction,low),Vector2((reach-start)*direction,high-low)).abs())
			blockers.append(cover)

func blocker_at(local_point: Vector2) -> Node2D:
	for i in shadows.size():
		if shadows[i].has_point(local_point) and is_instance_valid(blockers[i]): return blockers[i]
	return null

func scorch() -> void:
	for cover in receivers:
		if is_instance_valid(cover) and cover.barricade: cover.strike(FENCE_DAMAGE,direction)

func draw_strip(canvas: Node2D, zone: PackedVector2Array, progress: float, landing: bool) -> void:
	var from := (zone[0]+zone[3])*0.5
	var end := (zone[1]+zone[2])*0.5
	var length := absf(end.x-from.x)
	var depth := absf(zone[3].y-zone[0].y)
	if depth < 4 or length < 14 or (landing and progress >= 0.98): return
	if not landing:
		for x in range(13,floori(length)-5,30):
			var tip := from+Vector2(direction*(x+4*progress),0)
			var tail := tip-Vector2(5*direction,0)
			canvas.draw_polyline(PackedVector2Array([tail+Vector2.UP*2,tip,tail+Vector2.DOWN*2]),Color("#ffd29caa"),1.2,true)
		return
	var fade := 1.0-progress
	for x in range(8,floori(length)-12,18):
		var foot := from+Vector2(direction*x,0)
		var height := (10+0.34*depth+4*sin(x))*fade
		var tip := foot+Vector2(direction*(9+3*sin(x+progress*9)),-height)
		var back := foot-Vector2(direction*5,0)
		var front := foot+Vector2(direction*8,0)
		canvas.draw_colored_polygon(PackedVector2Array([back,foot+Vector2(-direction,-height*0.55),tip,front]),Color("#ff923b",fade))
		canvas.draw_colored_polygon(PackedVector2Array([foot,tip.lerp(front,0.35),front]),Color("#ffdf8d",fade))
