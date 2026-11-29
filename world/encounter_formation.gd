extends RefCounted

# All positions here are feet on the room floor, including the landing point at a gate.
var floor_area: Rect2
var obstacles: Array[Rect2] = []
var arrival := Vector2.INF
var occupied := PackedVector2Array()

func _init(bounds: Rect2, covers: Array[Node]) -> void:
	floor_area = bounds.grow(-12)
	for cover in covers:
		avoid(cover.global_position,cover.HALF+Vector2(13,9))

func avoid(center: Vector2, half_size: Vector2) -> void:
	obstacles.append(Rect2(center-half_size,half_size*2))

func _free(point: Vector2) -> bool:
	for obstacle in obstacles:
		if obstacle.has_point(point): return false
	if arrival.is_finite():
		var gap := point-arrival
		if gap.length_squared() < 115*115 or (gap/Vector2(174,88)).length_squared() < 1: return false
	for other in occupied:
		if ((point-other)/Vector2(62,33)).length_squared() < 1: return false
	return true

func _nearest(desired: Vector2) -> Vector2:
	var point := desired.clamp(floor_area.position,floor_area.end)
	if _free(point): return point
	var nearest := Vector2.INF
	var best := INF
	for y in range(ceili(floor_area.position.y),floori(floor_area.end.y)+1,8):
		for x in range(ceili(floor_area.position.x),floori(floor_area.end.x)+1,12):
			var candidate := Vector2(x,y)
			var distance := candidate.distance_squared_to(point)
			if distance < best and _free(candidate):
				best = distance
				nearest = candidate
	return nearest

func place_player(desired: Vector2) -> Vector2:
	arrival = _nearest(desired)
	return arrival

func place_enemy(desired: Vector2) -> Vector2:
	var point := _nearest(desired)
	occupied.append(point)
	return point
