extends "res://world/enemy.gd"

signal flip_interrupted
enum Flip { NONE, WINDUP, FALL }
const WINDUP := 0.22
const COOLDOWN := 4.0
const SKY := Color("#ace8f4")
var flip := Flip.NONE
var windup_left := 0.0
var flip_rest := 0.0
var landing := Vector2.ZERO
const RESCUE_STEP_TIME := 0.18
const RESCUE_REST := 4.2
var rescue_rest := 0.0
var rescuing := false
var wary_of_reverse := false
var retreat_goal := Vector2.INF
var rescue_end := Vector2.ZERO
var lunge_caption := ""
var formation_tell := ""
const ROLL_WINDUP := 0.36
const ROLL_TIME := 0.28
var roll_left := 0.0
var roll_rest := 0.0
var roll_goal := Vector2.ZERO

func _ready() -> void:
	super._ready()
	driven_landing.connect(_prepare_roll)

func _prepare_roll(_at: Vector2) -> void:
	if dead or boss or not is_instance_valid(prey) or roll_rest > 0 or position.distance_to(prey.position)>150: return
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var away := signf(position.x-prey.position.x)
	var side := 1 if position.y>=prey.position.y else -1
	for depth in [side,-side]:
		var goal := (position+Vector2(away*21,depth*58)).clamp(bounds.position,bounds.end)
		if absf(goal.y-prey.position.y)<36 or absf(goal.y-position.y)<36: continue
		if Combat.blocked(covers,position,goal,9): continue
		roll_goal = goal
		roll_left = ROLL_WINDUP+ROLL_TIME
		roll_rest = 4.5
		hit_grace = maxf(hit_grace,roll_left)
		return

func _ground_roll(delta: float) -> void:
	if roll_left <= 0: return
	if dead or airborne or pull_active or knockback_speed!=0:
		roll_left = 0
		return
	var move_time := minf(roll_left,ROLL_TIME)
	roll_left = maxf(0,roll_left-delta)
	if roll_left >= move_time: return
	var step := position.lerp(roll_goal,1.0-roll_left/move_time)
	if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,step,9):
		roll_left = 0
		return
	position = step

func _sees_juggled_ally(offset: Vector2) -> bool:
	if absf(offset.x) < 98 or absf(offset.x) > 176 or absf(offset.y) > 23:
		return false
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,global_position,prey.global_position,9): return false
	var seen := false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self: continue
		if ally.get_script() == get_script() and ally.rescuing: return false
		if not ally.airborne or ally.air_elevation < 30 or ally.pull_active: continue
		var gap: Vector2 = ally.global_position + Vector2(ally.pull_x,0) - prey.global_position
		if absf(gap.x) <= 95 and absf(gap.y) <= 36 and not Combat.blocked(covers,global_position,ally.global_position):
			seen = true
	return seen

func _retreat_intercept(offset: Vector2) -> Vector2:
	if prey.action != &"backstep_cut" or prey.last_frame < 1 or prey.cut_connected: return Vector2.INF
	# 只追正在向斥候退来的剑士。下一步落点按眼前的速度估计，出招后锁定。
	var closing: float = -prey.get_real_velocity().x*prey.facing
	var gap: float = offset.x*prey.facing
	if closing < 70 or gap < 85 or gap > 184 or absf(offset.y)>20: return Vector2.INF
	var time_left: float = maxf(0,prey.DODGE_TIME-prey.dodge_cut_at-prey.elapsed)
	var landing_gap := gap-minf(closing*time_left,120)
	if landing_gap < 28: return Vector2.INF
	var advance := clampf(landing_gap-42,0,90)
	var goal := position+Vector2(prey.facing*advance,0)
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if not bounds.has_point(goal) or Combat.blocked(covers,position,prey.position,8): return Vector2.INF
	return goal

func _pursue(offset: Vector2, delta: float) -> bool:
	formation_tell = ""
	if rescue_rest <= 0 and pace <= 0 and _can_wind_up():
		var goal := _retreat_intercept(offset)
		if goal.is_finite():
			_start_lunge(offset,goal,"截击后跳")
			return false
		if _sees_juggled_ally(offset):
			var side := signf(offset.x)
			_start_lunge(offset,Vector2(prey.position.x-side*54,position.y),"援护突刺")
			return false
	if _react_to_mark(offset,delta): return true
	return super._pursue(offset,delta)

func _start_lunge(offset: Vector2, goal: Vector2, caption: String) -> void:
	face = 1 if offset.x > 0 else -1
	rescue_end = goal
	lunge_caption = caption
	pincer_path.clear()
	regroup_side = 0
	rescuing = true
	rescue_rest = RESCUE_REST
	pace = 2.25
	swing_clip = &"attack"
	swing_contact = motion.contact_phase(swing_clip)
	counter()

func _react_to_mark(offset: Vector2, delta: float) -> bool:
	for mark: MarkedAttack in get_tree().get_nodes_in_group(MarkedAttack.TACTICAL_GROUP):
		if mark.resolved or mark.is_queued_for_deletion(): continue
		var radius: Vector2 = MarkedAttack.RADII[mark.kind]
		var gap := global_position-mark.global_position
		var side := 1 if gap.y > 0 else -1
		var goal: Vector2
		if mark.kind == MarkedAttack.Kind.STONE:
			if (gap/(radius+Vector2(12,12))).length_squared() > 1: continue
			goal = mark.global_position+Vector2(gap.x,side*(radius.y+16))
			if not bounds.has_point(goal): goal.y -= 2*side*(radius.y+16)
			formation_tell = "避开落石"
		else:
			if is_instance_valid(mark.interceptor) and mark.interceptor != self: continue
			if offset.length() > 190 or melee_reaches(prey.global_position,prey.elevation): continue
			if not mark.hits_player(prey.global_position,prey.elevation): continue
			if absf(prey.velocity.y) > 45: side = 1 if prey.velocity.y > 0 else -1
			goal = mark.global_position+Vector2(clampf(gap.x,-42,42),side*(radius.y+18))
			if not bounds.has_point(goal): continue
			formation_tell = "封住侧路"
		if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,goal,8):
			formation_tell = ""
			continue
		if mark.kind != MarkedAttack.Kind.STONE: mark.interceptor = self
		face = 1 if offset.x > 0 else -1
		_walk(goal,delta,1.38)
		return true
	return false

func receive_weapon_hit(damage: int, direction: int, launch: float, source_x: float, grip := false) -> bool:
	var interrupted := flip != Flip.NONE
	var in_air := airborne and air_elevation >= 12
	var landed := super.receive_weapon_hit(damage,direction,launch,source_x,grip)
	if not landed: return false
	if interrupted:
		flip_interrupted.emit()
	elif (in_air or launch > 0) and airborne and not dead and flip_rest <= 0 and not pull_active:
		var away := 1 if position.x >= prey.position.x else -1
		var depth := 1 if position.y < bounds.get_center().y else -1
		var covers := get_tree().get_nodes_in_group("dungeon_cover")
		for side in [depth,-depth]:
			var point := (position+Vector2(away*49,side*39)).clamp(bounds.position,bounds.end)
			if absf(point.y-position.y) < 30 or Combat.blocked(covers,position,point,8): continue
			landing = point
			flip = Flip.WINDUP
			windup_left = WINDUP if in_air else 0.32
			flip_rest = COOLDOWN
			break
	return true

func _cancel_telegraph() -> void:
	flip = Flip.NONE
	roll_left = 0
	retreat_goal = Vector2.INF
	rescuing = false
	super._cancel_telegraph()

func remember_reverse_cut() -> void:
	wary_of_reverse = not dead

func landed_back_hit() -> void:
	if not wary_of_reverse: return
	var side := 1 if position.y >= prey.position.y else -1
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for depth in [side,-side]:
		var goal := (position+Vector2(-face*14,depth*48)).clamp(bounds.position,bounds.end)
		if absf(goal.y-prey.position.y)<36 or Combat.blocked(covers,position,goal,9): continue
		wary_of_reverse = false
		retreat_goal = goal
		return

func _retreat(delta: float) -> void:
	if retreat_goal.is_finite():
		if not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,retreat_goal,9):
			_walk(retreat_goal,delta,1.45)
			return
		retreat_goal = Vector2.INF
	super._retreat(delta)

func _physics_process(delta: float) -> void:
	if retreat_left<=0: retreat_goal = Vector2.INF
	roll_rest = maxf(0,roll_rest-delta)
	_ground_roll(delta)
	rescue_rest = maxf(0,rescue_rest-delta)
	if not dead and rescuing and telegraph <= RESCUE_STEP_TIME:
		var step := position.lerp(rescue_end,minf(1.0,delta/maxf(telegraph,delta)))
		if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,step,9):
			_cancel_telegraph()
			opening_left = 0.8
		else:
			position = step
	flip_rest = maxf(0,flip_rest-delta)
	if not airborne or driven_down or pull_active or knockback_speed != 0 or absf(spit_speed) > 0: flip = Flip.NONE
	if flip == Flip.WINDUP:
		windup_left -= delta
		if windup_left <= 0: flip = Flip.FALL
	if flip == Flip.FALL:
		# Match the landing marker to the same vertical integrator used by the dummy.
		var velocity := air_speed-0.5*AIR_GRAVITY*delta
		var remaining := (velocity+sqrt(velocity*velocity+2*AIR_GRAVITY*air_elevation))/AIR_GRAVITY
		var next := position.lerp(landing,minf(1.0,delta/maxf(delta,remaining)))
		if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),position,next,8):
			flip = Flip.NONE
		else:
			position = next
	super._physics_process(delta)
	if not dead and rescuing and telegraph <= 0:
		rescuing = false
		if not melee_reaches(prey.global_position,prey.elevation):
			retreat_left = 0
			opening_left = 0.8
	if flip != Flip.NONE and not airborne: flip = Flip.NONE
	if flip == Flip.FALL and not dead:
		art.rotation = face*0.55
	if roll_left > 0 and not dead:
		motion.pose(&"hurt",0.74)
		var twist := sin(PI*clampf(1.0-roll_left/ROLL_TIME,0,1))
		art.rotation = face*(0.28+0.52*twist)

func tell_text() -> String:
	if retreat_left>0 and retreat_goal.is_finite(): return "背袭侧撤"
	if roll_left > 0: return "准备翻身" if roll_left > ROLL_TIME else "侧滚起身"
	if rescuing: return lunge_caption
	if flip == Flip.WINDUP: return "准备侧翻"
	if flip == Flip.FALL: return "空中侧翻"
	if formation_tell != "" and telegraph <= 0 and hurt_left <= 0 and not dead: return formation_tell
	return super.tell_text()

func _draw() -> void:
	super._draw()
	if rescuing and not dead:
		var tip := rescue_end-position+Vector2(face*MELEE_REACH,0)
		for side in [-1,1]:
			var edge := Vector2(0,side*MELEE_DEPTH)
			draw_dashed_line(edge,tip+edge,Color(SKY,0.8),1.5,8,true)
		draw_polyline(PackedVector2Array([tip+Vector2(-face*8,-5),tip,tip+Vector2(-face*8,5)]),SKY,2,true)
	if dead or (flip == Flip.NONE and roll_left <= 0): return
	var end := (roll_goal if roll_left > 0 else landing)-position
	draw_dashed_line(Vector2.ZERO,end,Color(SKY,0.85),1.5,5,true)
	draw_set_transform(end,0,Vector2(1,0.42))
	draw_arc(Vector2.ZERO,13,0,TAU,24,SKY,2,true)
	draw_set_transform(Vector2.ZERO)
