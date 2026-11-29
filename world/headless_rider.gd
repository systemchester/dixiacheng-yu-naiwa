extends "res://world/boss_enemy.gd"

signal sweep_contact(source_x: float)

const TURNS := 2
const TURN_TIME := 0.70
const TRAVEL_SPEED := 147.0
const TELL_COLOR := Color("#82e4ed")
enum LineCharge { READY, WINDUP, RIDING }
const LINE_REACH := 560.0
const LINE_SPEED := 790.0
const LINE_HALF_WIDTH := 23.0
const LINE_STRIDE := 245.0
var line_state := LineCharge.READY
var line_end := Vector2.ZERO
var line_start := Vector2.ZERO
var line_rest := 0.0
const PixelFX := preload("res://effects/pixel_fx.gd")
const SLASH_SHEET := preload("res://art/pixelfx/earth_swing.png")
const SLASH_CELL := Vector2(136,104)
const SLASH_TIP := Vector2(77,74)
const SLASH_TAIL := Vector2(22,54)
# Cutting edge in each left-facing spin cell (350×400), starting at full extension.
# Samples 2–4 continue the path behind the horse and cloak.
const AXE_EDGE := [Vector2(29,159),Vector2(52,217),Vector2(111,206),Vector2(192,170),
	Vector2(223,146),Vector2(236,100),Vector2(216,73),Vector2(142,49),Vector2(84,76),Vector2(38,128)]

var sweep_rest := 3.2
var sweep_winding := false
var sweep_elapsed := -1.0
var sweep_direction := Vector2.LEFT
var hit_turn := -1
var sweep_radius: Vector2
var blade_trail: Sprite2D

func _ready() -> void:
	super._ready()
	sweep_radius = Vector2(0.63,0.24)*float(get_meta("hit_height"))
	blade_trail = PixelFX.tile(art,SLASH_SHEET,Rect2(Vector2(2*SLASH_CELL.x,0),SLASH_CELL),SLASH_TIP)
	PixelFX.grid(blade_trail,SLASH_CELL,6,2,4,15,true)
	blade_trail.hide()
	counter_swing.connect(_launch_line_charge)

func _pursue(offset: Vector2, delta: float) -> bool:
	if sweep_elapsed >= 0: return false
	if pace <= 0 and line_rest <= 0 and offset.length() >= 280 and offset.length() <= LINE_REACH and _can_wind_up():
		face = 1 if offset.x > 0 else -1
		aim = offset.normalized()
		var travel := rush_warning_vector(_reach_to_wall())
		if travel.length() >= 110:
			line_end = position+travel
			line_state = LineCharge.WINDUP
			line_rest = 6.5
			next_heavy = false
			swing_clip = &"line_brace"
			swing_contact = 1.0
			counter()
			return false
	if sweep_rest > 0 or pace > 0 or absf(offset.x) > 275 or absf(offset.y) > 74 or not _can_wind_up():
		return super._pursue(offset,delta)
	face = 1 if offset.x >= 0 else -1
	sweep_direction = Vector2(face,clampf(offset.y/maxf(absf(offset.x),70),-0.35,0.35)).normalized()
	sweep_winding = true
	sweep_rest = 8.0
	next_heavy = false
	swing_clip = &"spin_raise"
	swing_contact = 1.0
	counter()
	signature.prepare(Pattern.Kind.RELIC,global_position,face,false,TELL_COLOR)
	signature.zones.append(signature._ellipse(_sweep_center(),sweep_radius))
	return false

func release_sweep() -> bool:
	if not sweep_winding: return false
	sweep_winding = false
	sweep_elapsed = 0.0
	hit_turn = -1
	if prey.ha_enabled: $AxeWhoosh.play()
	return true

func _physics_process(delta: float) -> void:
	sweep_rest = maxf(0,sweep_rest-delta)
	line_rest = maxf(0,line_rest-delta)
	if line_state != LineCharge.READY and (Journey.changing or not is_instance_valid(prey) or prey.action == &"defeat"):
		_cancel_telegraph()
	super._physics_process(delta)
	if line_state == LineCharge.RIDING:
		if rush_left <= 0:
			_end_line_charge()
		else:
			motion.pose(&"line_thrust",fmod(position.distance_to(line_start)/LINE_STRIDE,1.0))
			if int(rush_left / 0.045) != int((rush_left + delta) / 0.045):
				EnemyAttackFx.spawn_afterimage(get_parent(), art, Color("#82e4ed66"), 0.20)
		queue_redraw()
	if not sweep_winding and sweep_elapsed < 0: return
	if dead or Journey.changing or not is_instance_valid(prey) or prey.action == &"defeat" or airborne or pull_active or opening_left > 0:
		_cancel_telegraph()
		return
	signature.show()
	signature.global_position = global_position
	if sweep_winding:
		signature.advance(1.0-telegraph/TELEGRAPH_TIME,false)
		return
	var old_turn := floori(sweep_elapsed/TURN_TIME)
	sweep_elapsed += delta
	if sweep_elapsed >= TURNS*TURN_TIME:
		_end_sweep()
		return
	var turn := floori(sweep_elapsed/TURN_TIME)
	if turn != old_turn and prey.ha_enabled: $AxeWhoosh.play()
	_walk(position+sweep_direction*80,delta,TRAVEL_SPEED/maxf(1,speed))
	signature.global_position = global_position
	signature.advance(0.12,false)
	var phase := fmod(sweep_elapsed,TURN_TIME)/TURN_TIME
	motion.pose(&"spin",phase)
	_pose_blade_trail(phase)
	var radial := (prey.global_position-global_position-_sweep_center())/sweep_radius
	var blade := Vector2(face*cos(TAU*phase),sin(TAU*phase))
	if hit_turn != turn and radial.length_squared() <= 1.0 and (radial.length_squared()<0.08 or blade.dot(radial.normalized())>0.62):
		if not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position):
			hit_turn = turn
			sweep_contact.emit(global_position.x)

func _pose_blade_trail(phase: float) -> void:
	var sample := phase*AXE_EDGE.size()
	var frame := floori(sample)
	var head: Vector2 = AXE_EDGE[frame]
	var previous: Vector2 = AXE_EDGE[posmod(frame-1,AXE_EDGE.size())]
	var older: Vector2 = AXE_EDGE[posmod(frame-2,AXE_EDGE.size())]
	# Keep the bright end on the displayed axe while the fading end draws in.
	var tail := previous.lerp(older,lerpf(0.58,0.25,fmod(sample,1.0)))
	var chord := head-tail
	var along := chord.normalized()
	var source := SLASH_TIP-SLASH_TAIL
	var stretch := chord.length()/source.length()
	var basis := Transform2D(along*stretch,Vector2(along.y,-along.x)*clampf(stretch*0.65,0.35,0.95),art.get_rect().position+head)
	var mirror := Transform2D.FLIP_X if art.flip_h else Transform2D.IDENTITY
	blade_trail.transform = mirror*basis*Transform2D(-source.angle(),Vector2.ZERO)
	blade_trail.show_behind_parent = frame in [2,3,4,5,6]
	var remaining := TURNS*TURN_TIME-sweep_elapsed
	blade_trail.self_modulate.a = smoothstep(0,0.045,sweep_elapsed)*smoothstep(0,0.07,remaining)
	blade_trail.show()

func _sweep_center() -> Vector2:
	# 骑斧向马首伸得更远，将预警和判定一起前移。
	return Vector2(face*sweep_radius.x*0.21,0)

func _reach_to_wall() -> float:
	var reach := LINE_REACH
	for axis in 2:
		if is_zero_approx(aim[axis]): continue
		var wall := bounds.end[axis] if aim[axis] > 0 else bounds.position[axis]
		reach = minf(reach,(wall-position[axis])/aim[axis])
	return reach

func _launch_line_charge(_heavy: bool) -> void:
	if line_state != LineCharge.WINDUP: return
	line_state = LineCharge.RIDING
	swing_clip = &"line_thrust"
	line_start = position
	rush_hit = false
	rush_speed = LINE_SPEED
	rush_left = position.distance_to(line_end)/LINE_SPEED
	recovery_left = rush_left*attack_rate+0.45
	recovery_duration = recovery_left
	if prey.ha_enabled: $AxeWhoosh.play()

func _rush_player_entry(start: Vector2, finish: Vector2) -> float:
	if line_state != LineCharge.RIDING: return super._rush_player_entry(start,finish)
	# Damage sweeps only the portion of the warned strip crossed this tick.
	var target := prey.position-start
	var local_feet := Vector2(target.dot(aim),aim.cross(target))
	return Bolt.footprint_entry(Vector2.ZERO,Vector2(start.distance_to(finish),0),local_feet,Vector2(0,LINE_HALF_WIDTH))

func _end_line_charge() -> void:
	line_state = LineCharge.READY
	rush_speed = RUSH_SPEED
	rush_left = 0
	pace = maxf(pace,1.25)
	queue_redraw()

func _end_sweep() -> void:
	sweep_winding = false
	sweep_elapsed = -1.0
	blade_trail.hide()
	$AxeWhoosh.stop()
	signature.hide()
	pace = maxf(pace,1.05)

func _cancel_telegraph() -> void:
	if line_state != LineCharge.READY: _end_line_charge()
	if sweep_winding or sweep_elapsed >= 0: _end_sweep()
	super._cancel_telegraph()

func ordinary_swing() -> bool:
	return line_state == LineCharge.READY and not sweep_winding and sweep_elapsed < 0 and super.ordinary_swing()

func tell_text() -> String:
	if line_state != LineCharge.READY: return "贯阵突袭 · 侧移"
	if sweep_winding: return "回旋骑斩 · 侧移"
	if sweep_elapsed >= 0: return "回旋骑斩"
	return super.tell_text()

func _draw() -> void:
	super._draw()
	if line_state != LineCharge.READY:
		var reach := position.distance_to(line_end)
		if reach > 1:
			draw_set_transform(Vector2.ZERO,aim.angle(),Vector2.ONE)
			var strip := Rect2(Vector2(0,-LINE_HALF_WIDTH),Vector2(reach,2*LINE_HALF_WIDTH))
			draw_rect(strip,Color("#d848334a"))
			draw_rect(strip,Color("#ffad73"),false,2)
			for x in range(34,int(reach)-8,48):
				var tip := Vector2(x,0)
				draw_polyline(PackedVector2Array([tip+Vector2(-10,-6),tip,tip+Vector2(-10,6)]),Color("#ffe3b9"),2,true)
			draw_set_transform(Vector2.ZERO)
	if sweep_winding:
		var tip := sweep_direction*minf(235,position.distance_to((position+sweep_direction*235).clamp(bounds.position,bounds.end)))
		draw_dashed_line(Vector2.ZERO,tip,TELL_COLOR,2,9)
		for angle: float in [-0.52,0.52]:
			draw_line(tip,tip-sweep_direction.rotated(angle)*12,TELL_COLOR,2)
