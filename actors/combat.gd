extends RefCounted

const Bolt := preload("res://world/spell_bolt.gd")

enum Technique { COUNTER = 1, BACK = 2, AERIAL = 4 }
const COUNTER_BONUS := 25
const BACK_BONUS := 15
const AERIAL_BONUS := 10
const SLAM_REACH := 180.0
const SLAM_EXTRA_DEPTH := 6.0
const WAVE_RADIUS := Vector2(59,36)
const ERUPTION_RADIUS := 150.0
const AREA_DEPTH := 48.0
const DRAW_RADIUS := Vector2(196,52)
const SOUL_BURST_REACH := 150.0
const BLOOD_REACH_PER_CHARGE := 18.0

static func technique_bonus(flags: int) -> int:
	var percent := COUNTER_BONUS if flags & Technique.COUNTER else 0
	if flags & Technique.BACK: percent += BACK_BONUS
	if flags & Technique.AERIAL: percent += AERIAL_BONUS
	return percent

# Coordinates use the feet on the floor plane. Elevation is measured upwards.
# launch 为挑空强度：0.0 不挑空，1.0 上挑整挑，中间值按比例给小浮空。
# mark_fx=true 时命中目标身上叠加觉醒挂刀标记特效（循环、最长 15s、重复命中刷新）。
static func strike(tree: SceneTree, origin: Vector2, facing: int, reach: float, elevation: float, damage: int, launch := 0.0, mark_fx := false, finisher := false, on_body_contact := Callable(), confirm_defeat := false, single_grip := false, extra_depth := 0.0, blade_center := Vector2.INF) -> int:
	var count := 0
	var covers := tree.get_nodes_in_group("dungeon_cover")
	var obstacle := first_cover(covers,origin,origin+Vector2(facing*reach,0)) if elevation<54 else null
	var shields: Array[Node] = []
	if launch <= 0 and elevation < 54:
		shields = screening_shields(tree,origin,facing,reach,covers)
	for wheel in tree.get_nodes_in_group("sluice_wheels"):
		wheel.strike_wheel(origin,facing,reach,elevation,covers)
	for bomb in tree.get_nodes_in_group("incoming_oil_bombs"):
		bomb.try_bat(origin,facing,reach,elevation,covers)
	for wire in tree.get_nodes_in_group("hunting_wires"):
		wire.try_cut(origin,facing,reach,elevation,covers)
	for keeper in tree.get_nodes_in_group("active_briar_buds"):
		keeper.prune(origin,facing,reach,25+extra_depth,elevation,covers)
	for loom in tree.get_nodes_in_group("star_looms"):
		loom.cut(origin,facing,reach,25+extra_depth,elevation,covers)
	var contacts := _strike_contacts(tree,origin,facing,reach,elevation,covers,shields,single_grip,extra_depth)
	for target in contacts:
		var struck_body := true
		if blade_center.is_finite() and target.has_method("receive_blade_contact"):
			struck_body = target.receive_blade_contact(damage, facing, launch, origin.x, single_grip, blade_center)
		elif target.has_method("receive_weapon_hit"):
			if single_grip and target.has_method("pull_toward"):
				struck_body = target.receive_weapon_hit(damage,facing,launch,origin.x,true)
			else:
				struck_body = target.receive_weapon_hit(damage,facing,launch,origin.x)
		else:
			target.receive_hit(damage,facing,launch)
		if finisher and struck_body and target.has_method("knock_back"):
			target.knock_back(facing)
		elif struck_body and target.has_method("nudge_back"):
			var airborne_target: bool = "airborne" in target and target.airborne
			target.nudge_back(facing, 95.0 if airborne_target else (140.0 if launch > 0.0 else 120.0))
		if mark_fx and struck_body:
			AwakenMarkFx.apply(target)
		if struck_body and on_body_contact.is_valid() and (confirm_defeat or target.is_in_group("fighter_targets")):
			on_body_contact.call(target)
		count += 1
	if is_instance_valid(obstacle): obstacle.strike(damage,facing)
	for seal in tree.get_nodes_in_group("abyss_seals"):
		if seal.try_hit(origin,facing,reach,25+extra_depth,elevation,damage,covers): count += 1
	return count

## 喷流只击中同线身体，木栅先挡喷流，再由飞出的敌人真正撞碎。
static func soul_burst(tree: SceneTree, origin: Vector2, facing: int, damage: int, mark_fx: bool, charges := 0) -> void:
	var covers := tree.get_nodes_in_group("dungeon_cover")
	var reach := SOUL_BURST_REACH+charges*BLOOD_REACH_PER_CHARGE
	var shields := screening_shields(tree,origin,facing,reach,covers)
	for body in _strike_contacts(tree,origin,facing,reach,0,covers,shields):
		var foot_x := body.global_position.x
		if "pull_x" in body: foot_x += body.pull_x
		if (foot_x-origin.x)*facing < 0: continue
		var landed := true
		if body.has_method("receive_weapon_hit"):
			landed = body.receive_weapon_hit(damage,facing,0,origin.x)
		else:
			body.receive_hit(damage,facing,0)
		if landed and mark_fx: AwakenMarkFx.apply(body)

static func screening_shields(tree: SceneTree, origin: Vector2, facing: int, reach: float, covers: Array, depth := 27.0) -> Array[Node]:
	var shields: Array[Node] = []
	for guard in tree.get_nodes_in_group("shield_bearers"):
		if guard.can_screen(origin,facing,reach,depth) and not blocked(covers,origin,guard.global_position):
			shields.append(guard)
	return shields

# 剑尖先碰到身体前缘。两具身体同时接触时，优先抓与剑线更齐的目标。
static func body_contact_order(ahead: float, depth: float, radius: float) -> Vector3:
	return Vector3(maxf(0.0,ahead-radius),absf(depth),ahead)

static func _strike_contacts(tree: SceneTree, origin: Vector2, facing: int, reach: float, elevation: float, covers: Array, shields: Array, single_grip := false, extra_depth := 0.0) -> Array[Node2D]:
	var contacts: Array[Node2D] = []
	var nearest := Vector3.INF
	for target in tree.get_nodes_in_group("fighter_targets"):
		if not target is Node2D or not target.has_method("receive_hit"):
			continue
		var foot: Vector2 = target.global_position
		if "pull_x" in target: foot.x += target.pull_x
		var offset: Vector2 = foot - origin
		var ahead := offset.x * facing
		var half_width := float(target.get_meta("hit_radius", 22.0))
		var half_depth := float(target.get_meta("hit_depth", 27.0))
		var height := float(target.get_meta("hit_height", 128.0))
		if ahead < -half_width or ahead > reach + half_width:
			continue
		var feet := 0.0
		if "air_elevation" in target:
			feet = target.air_elevation
		if absf(offset.y) <= half_depth + extra_depth and elevation <= feet + height and elevation + 104 >= feet:
			if elevation < 54 and blocked(covers, origin, foot):
				continue
			if shields.any(func(guard): return guard.screens_ally(origin,target)):
				continue
			if single_grip:
				var order := body_contact_order(ahead,offset.y,half_width)
				if ahead < 0 or order >= nearest: continue
				nearest = order
				contacts.clear()
			contacts.append(target)
	return contacts

static func first_cover(covers: Array, start: Vector2, end: Vector2) -> Node2D:
	var nearest: Node2D
	var first := INF
	for cover in covers:
		if cover.hp<=0 or cover.is_queued_for_deletion(): continue
		var entry := Bolt.footprint_entry(start,end-start,cover.global_position,cover.HALF)
		if entry<first:
			first=entry
			nearest=cover
	return nearest

## 肩撞沿地面只碰到最前面的实体。纵深、空中高度与武器判定共用。
static func shoulder_contact(tree: SceneTree, origin: Vector2, facing: int, reach: float) -> Node2D:
	var covers := tree.get_nodes_in_group("dungeon_cover")
	var obstacle := first_cover(covers,origin,origin+Vector2(facing*reach,0))
	var shields := screening_shields(tree,origin,facing,reach,covers)
	var bodies := _strike_contacts(tree,origin,facing,reach,0,covers,shields,true)
	if bodies.is_empty(): return obstacle
	var front := bodies[0]
	if obstacle:
		var cover_edge: float = (obstacle.global_position.x-origin.x)*facing - obstacle.HALF.x
		var body_edge: float = (front.global_position.x+front.pull_x-origin.x)*facing-float(front.get_meta("hit_radius",22))
		if cover_edge <= body_edge: return obstacle
	return front

static func blocked(covers: Array, start: Vector2, end: Vector2, padding := 0.0) -> bool:
	for cover in covers:
		if cover.blocks_segment(start, end, padding):
			return true
	return false

static func _strike_area_props(tree: SceneTree, origin: Vector2, radius: float, depth: float, elevation: float, damage: int, covers: Array) -> void:
	for loom in tree.get_nodes_in_group("star_looms"):
		loom.cut(origin,0,radius,depth,elevation,covers)
	for keeper in tree.get_nodes_in_group("active_briar_buds"):
		keeper.prune(origin,0,radius,depth,elevation,covers)
	for wire in tree.get_nodes_in_group("hunting_wires"):
		var gap: Vector2 = (wire.global_position-origin).abs()
		if elevation < wire.HEIGHT and gap.x <= radius and gap.y <= depth+wire.HALF.y:
			wire.sever()
	for cover in covers:
		var distance: Vector2 = (cover.global_position - origin).abs()
		if distance.x <= radius + cover.HALF.x and distance.y <= depth + cover.HALF.y:
			cover.strike(damage,signi(roundi(cover.global_position.x-origin.x)))

static func draw_slash(tree: SceneTree, origin: Vector2, facing: int, damage: int, mark_fx: bool, reach_scale: float = 1.0) -> bool:
	# reach_scale 只放大横向判定（蓄力 0→1 对应 1.0→2.0），纵深固定。
	var radius := Vector2(DRAW_RADIUS.x * reach_scale, DRAW_RADIUS.y)
	var covers := tree.get_nodes_in_group("dungeon_cover")
	var shields := screening_shields(tree,origin,1,radius.x,covers)
	shields.append_array(screening_shields(tree,origin,-1,radius.x,covers))
	var victims: Array[Node2D] = []
	for target in tree.get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = target.global_position
		if "pull_x" in target: feet.x += target.pull_x
		if ((feet-origin)/radius).length_squared()>1: continue
		if "air_elevation" in target and target.air_elevation>94: continue
		if blocked(covers,origin,feet) or shields.any(func(guard): return guard.screens_ally(origin,target)): continue
		victims.append(target)
	var landed := false
	for target in victims:
		var direction := int(signf(target.global_position.x-origin.x))
		if direction==0: direction=facing
		if target.has_method("receive_weapon_hit"):
			if not target.receive_weapon_hit(damage,direction,0,origin.x): continue
		else:
			target.receive_hit(damage,direction)
		landed = true
		if mark_fx: AwakenMarkFx.apply(target)
	for seal in tree.get_nodes_in_group("abyss_seals"):
		seal.try_hit(origin,0,radius.x,radius.y,0,damage,covers)
	_strike_area_props(tree,origin,radius.x,radius.y,0,damage,covers)
	return landed

## 裂波斩是围绕被抓者转动的刀环，地面投影、纵向刀幅都随其位置判定。
static func strike_wave_ring(tree: SceneTree, center: Vector2, height: float, damage: int, mark_fx: bool) -> void:
	const HALF_HEIGHT := 25.0
	var covers := tree.get_nodes_in_group("dungeon_cover")
	for body in tree.get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = body.global_position
		if "pull_x" in body: feet.x += body.pull_x
		if ((feet-center)/WAVE_RADIUS).length_squared() > 1: continue
		var bottom: float = body.air_elevation if "air_elevation" in body else 0.0
		var top := bottom+float(body.get_meta("hit_height",128.0))
		if bottom > height+HALF_HEIGHT or top < height-HALF_HEIGHT: continue
		if blocked(covers,center,feet): continue
		body.receive_hit(damage,1 if feet.x>=center.x else -1,0,false)
		if mark_fx: AwakenMarkFx.apply(body)
	# 本击先判定掩体后的身体，再破坏掩体；下一击可穿过新缺口。
	var low_edge := height-HALF_HEIGHT
	if low_edge <= 54:
		_strike_area_props(tree,center,WAVE_RADIUS.x,WAVE_RADIUS.y,low_edge,damage,covers)
	for seal in tree.get_nodes_in_group("abyss_seals"):
		seal.try_hit(center,0,WAVE_RADIUS.x,WAVE_RADIUS.y,low_edge,damage,covers)

## 以原点为中心的范围命中（怒气爆发）；方向为从中心向外。
static func strike_area(tree: SceneTree, origin: Vector2, radius: float, elevation: float, damage: int, launch := 0.0, bleed := false, mark_fx := false, series := 0, on_body_contact := Callable(), damage_limit := Callable()) -> int:
	var count := 0
	var covers := tree.get_nodes_in_group("dungeon_cover")
	_strike_area_props(tree,origin,radius,AREA_DEPTH,elevation,damage,covers)
	for target in tree.get_nodes_in_group("fighter_targets"):
		if not target is Node2D or not target.has_method("receive_hit"):
			continue
		var offset: Vector2 = (target as Node2D).global_position - origin
		if "pull_x" in target: offset.x += target.pull_x
		if absf(offset.y) > AREA_DEPTH or absf(offset.x) > radius:
			continue
		var direction: int = 1 if offset.x >= 0.0 else -1
		var amount := damage
		if damage_limit.is_valid():
			amount = mini(amount,damage_limit.call(target))
			if amount <= 0: continue
		if series != 0 and target.has_method("receive_series_hit"):
			target.receive_series_hit(amount,direction,launch,bleed,series)
		else:
			target.receive_hit(amount,direction,launch,bleed)
		if on_body_contact.is_valid() and target.is_in_group("fighter_targets"):
			on_body_contact.call(target)
		if mark_fx:
			AwakenMarkFx.apply(target)
		count += 1
	for seal in tree.get_nodes_in_group("abyss_seals"):
		if seal.try_hit(origin,0,radius,AREA_DEPTH,elevation,damage,covers): count += 1
	return count
