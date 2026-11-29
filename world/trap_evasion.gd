extends RefCounted

const WARNING_GROUP := &"monster_hazard_warnings"
const EDGE_MARGIN := Vector2(12,7)
var threat: Node2D
var refuge := Vector2.INF

static func _inside(feet: Vector2, hazard: Node2D, margin := Vector2.ZERO) -> bool:
	return ((feet-hazard.global_position)/(hazard.radius+margin)).length_squared() <= 1.0

static func unsafe_site(point: Vector2, warnings: Array[Node], reaction := 0.0) -> bool:
	for hazard in warnings:
		if hazard.is_queued_for_deletion() or (reaction > 0 and hazard.warning_age() < reaction): continue
		if _inside(point,hazard,Vector2(3,2)):
			return true
	return false

func destination(tree: SceneTree, feet: Vector2, bounds: Rect2, reaction: float) -> Vector2:
	var warnings := tree.get_nodes_in_group(WARNING_GROUP)
	if is_instance_valid(threat) and threat in warnings and not threat.is_queued_for_deletion():
		if refuge.is_finite() and not unsafe_site(refuge,warnings):
			return refuge
	threat = null
	refuge = Vector2.INF
	for hazard in warnings:
		if not hazard.is_queued_for_deletion() and hazard.warning_age() >= reaction and _inside(feet,hazard,EDGE_MARGIN):
			threat = hazard
			break
	if threat == null:
		return refuge
	var covers := tree.get_nodes_in_group("dungeon_cover")
	var shortest := INF
	for hazard in warnings:
		if hazard.is_queued_for_deletion() or not _inside(feet,hazard,EDGE_MARGIN): continue
		for i in 16:
			var edge: Vector2 = hazard.global_position + Vector2.from_angle(i*TAU/16.0)*(hazard.radius+EDGE_MARGIN)
			var point := edge.clamp(bounds.position,bounds.end)
			var distance := feet.distance_squared_to(point)
			if distance >= shortest or unsafe_site(point,warnings): continue
			var clear := true
			for cover in covers:
				if cover.blocks_segment(feet,point,6):
					clear = false
					break
			if clear:
				shortest = distance
				refuge = point
	return refuge
