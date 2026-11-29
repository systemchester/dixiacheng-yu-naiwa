extends "res://arena/dummy.gd"

signal fallen
signal health_changed(current: int)
signal rush_contact(origin_x: float)
signal slammed(direction: int, damage: int)
const Bolt := preload("res://world/spell_bolt.gd")
const KNOCKBACK_SPEED := 445.0
const KNOCKBACK_DECEL := 1500.0
const WALL_REBOUND_MIN_SPEED := 180.0
const WALL_REBOUND_RETENTION := 0.64
var knockback_speed := 0.0
enum ChargeImpact { BODY, BRACED, SHIELD_BROKEN }
signal rush_clash(ally: Node2D, damage: int, impact: ChargeImpact)
signal throw_clash(ally: Node2D, damage: int, impact: ChargeImpact)
var thrown_body := false
var wall_rebound := false
signal rush_obstacle(cover: Node2D, breached: bool)
const FixedCover := preload("res://world/dungeon_cover.gd")
const CoverNavigation := preload("res://world/cover_navigation.gd")
var navigation: CoverNavigation
const RUSH_IMPACT := FixedCover.CHARGE_DAMAGE
const FONT = preload("res://arena/ui_font.tres")
const Motion = preload("res://world/monster_motion.gd")
const ArmorOutline = preload("res://effects/enemy_armor_outline.gd")
const MarkedAttack := preload("res://world/marked_attack.gd")
var marked_attack: MarkedAttack
var tactic_rest := 1.4
const Pattern = preload("res://world/boss_pattern.gd")
const Brambles := preload("res://world/brambles.gd")
const Evasion := preload("res://world/trap_evasion.gd")
const Ward := preload("res://world/astral_ward.gd")
const RECOVERY := 0.32
const MELEE_REACH := 100.0
const PowderKeg := preload("res://world/powder_keg.gd")
const SporeMushroom := preload("res://world/spore_cap.gd")
const MELEE_DEPTH := 33.0
const HURT_TIME := 0.30
const DEFAULT_GROUND_ESCAPE_HITS := 9
const AIR_ESCAPE_HITS := 10
const COMBO_ESCAPE_ARMOR := 1.1
var melee_reach := MELEE_REACH
var body_size_multiplier := 1.0
var species := ""
var motion: Motion
var swing_clip: StringName = &"attack"
var swing_contact := 0.6
var recovery_left := 0.0
var recovery_duration := RECOVERY
var armor_left := 0.0
var combo_hits := 0
var last_hit_series := 0
var repeated_pulse := false
var ground_escape_hits := DEFAULT_GROUND_ESCAPE_HITS
var combo_window := 0.0
var hurt_left := 0.0
var prey: CharacterBody2D
var title := ""
var max_hp := 50
var hp := 50
var speed := 90.0
var boss := false
var caster := false
var wary_of_reflection := false
var cast_sidestep_left := 0.0
var cast_sidestep_y := 0.0
var charger := false
var flanker := false
var trap_evasion: Evasion
var avoiding_cart := false
var ward: Ward
var tried_ward := false
var ward_retreat_left := 0.0
var ward_flash := 0.0
var flank_side := 0
const PINCER_WINDOW := 2.5
const PINCER_REST := 1.15
var pincer_path := PackedVector2Array()
var pincer_anchor := Vector2.ZERO
var pincer_rest := 0.0
var dodge_left := 0.0
var dodge_rest := 0.0
var dodge_goal := Vector2.ZERO
var retreat_left := 0.0
var regroup_side := 0
var support_spot := Vector2.INF
var waiting_to_follow := false
var wary_goal := Vector2.ZERO
var wary_left := 0.0
var rush_left := 0.0
var rush_hit := false
var last_blocker: Node2D
var checking_shield := false
var yielding_to: Node2D
var passing_point := Vector2.ZERO
const RUSH_SPEED := 455.0
var rush_speed := RUSH_SPEED
const RUSH_TIME := 0.39
const RUSH_BODY := Vector2(24,17)
var aim := Vector2.LEFT
var lane := 0.0
var pace := 0.0
var stride := 0.0
var face := -1
var bounds: Rect2
var dead := false
var shockwave := 0.0
var quake_center := Vector2.ZERO
var signature: Pattern
var signature_kind := Pattern.Kind.ROOTS
const AFTER_IMPACT := 0.31
const OPENING_DURATION := 1.35
var _applied_squash := Vector2.ONE
var _strike_burst := 0.0
var _strike_burst_total := 0.22
var _strike_heavy := false
var _strike_caster := false
var _warden_strikes := 0

func _sync_hit_squash() -> void:
	pass

func _apply_squash(squash: Vector2) -> void:
	if not is_instance_valid(art):
		return
	var target := Vector2.ONE if species in ["borodin", "apophis"] else squash * _hit_squash
	if target.is_equal_approx(_applied_squash):
		return
	if not is_zero_approx(_applied_squash.x) and not is_zero_approx(_applied_squash.y):
		art.scale = Vector2(art.scale.x / _applied_squash.x, art.scale.y / _applied_squash.y)
	_applied_squash = target
	art.scale = Vector2(art.scale.x * target.x, art.scale.y * target.y)

func _reset_attack_pose() -> void:
	_strike_burst = 0.0
	_apply_squash(Vector2.ONE)

func _afterimage_tint() -> Color:
	if boss or caster:
		return Color(Journey.DUNGEONS[Journey.dungeon].glow, 0.42)
	return Color("#ff8a5e6b")

func _ready() -> void:
	super._ready()
	attack_sway_enabled = not boss
	if navigation == null: navigation = CoverNavigation.new()
	if boss:
		signature = Pattern.new()
		add_child(signature)
		next_heavy = true
	motion = Motion.new(art, species)
	motion.pose(&"idle",0.0)
	art.add_child(ArmorOutline.new())
	hp = max_hp
	struck.connect(_damage)
	bleed_tick.connect(_damage)
	counter_swing.connect(func(heavy: bool):
		recovery_left = RECOVERY
		_strike_heavy = heavy or boss
		_strike_caster = caster and not ordinary_swing()
		_strike_burst_total = 0.28 if _strike_heavy else 0.20
		_strike_burst = _strike_burst_total
		if (_strike_heavy or charger or _strike_caster) and not dead and is_inside_tree():
			EnemyAttackFx.spawn_afterimage(get_parent(), art, _afterimage_tint(), 0.18)
		if caster and wary_of_reflection and not ordinary_swing():
			# Move off the firing line after the next cast. The bolt keeps its locked aim.
			wary_of_reflection = false
			cast_sidestep_left = clampf(position.distance_to(prey.position)/180.0,0.75,1.55)
			cast_sidestep_y = clampf(position.y+(46 if position.y < bounds.get_center().y else -46),bounds.position.y,bounds.end.y)
		if charger:
			rush_left = RUSH_TIME
			rush_hit = false
			recovery_left = 0.65 + RUSH_TIME
		elif flanker:
			retreat_left = 0.67 if species == "briar_badger" else 0.47
			flank_side = 0
		elif not boss and not caster:
			# Leave the attack lane during cooldown, especially when a second fighter is closing.
			regroup_side = 1 if prey.position.y < bounds.get_center().y else -1
		if heavy and boss:
			shockwave = AFTER_IMPACT
			recovery_left = 0.72
			signature.land(prey.ha_enabled)
		recovery_duration = recovery_left)
	# Schedule attacks by range in this script. The base class animates the wind-up.
	attack_clock = INF

func weapon_technique(source_x: float) -> int:
	if dead:
		return 0
	var flags := super.weapon_technique(source_x)
	if rush_left > 0.0:
		flags |= Combat.Technique.COUNTER
	# Reject feet that overlap so point-blank swings cannot earn a side bonus by rounding.
	if (source_x-global_position.x-pull_x) * face < -12.0:
		flags |= Combat.Technique.BACK
	return flags

func has_super_armor() -> bool:
	return not dead and opening_left <= 0 and ((boss and not airborne and not pull_active) or armor_left > 0)

func receive_series_hit(damage: int, direction: int, launch: float, bleed: bool, series: int) -> void:
	# 同一次喷发只积累一次普通怪脱连计数，首领继续逐段判断受身。
	repeated_pulse = last_hit_series == series
	last_hit_series = series
	receive_hit(damage,direction,launch,bleed)
	repeated_pulse = false

func receive_hit(damage: int, direction: int, launch: float = 0.0, bleed: bool = true) -> void:
	if dead:
		return
	if damage > 0 and _is_warded():
		damage = maxi(1,roundi(damage*0.5))
		ward_flash = 0.2
	if not repeated_pulse and not boss and not pull_active and damage > 0 and opening_left <= 0 and armor_left <= 0:
		combo_hits = combo_hits + 1 if combo_window > 0 else 1
		combo_window = HIT_GRACE + 0.1
		# 允许地面与空中完整连段并大量浮空追打，仅在长时间连击后短暂脱身。
		if combo_hits >= (AIR_ESCAPE_HITS if airborne else ground_escape_hits):
			combo_hits = 0
			armor_left = COMBO_ESCAPE_ARMOR
			hit_grace = 0
			hurt_left = 0
			wobble = 0
			release_pull()
			knockback_speed = 0
			thrown_body = false
			driven_down = false
			if airborne: air_speed = minf(air_speed,-240)
	super.receive_hit(damage,direction,launch,bleed)

func _stagger(launch: float) -> void:
	wall_rebound = false
	recovery_left = 0
	dodge_left = 0
	pincer_path.clear()
	rush_left = 0
	retreat_left = 0
	cast_sidestep_left = 0
	hurt_left = HURT_TIME
	super._stagger(launch)

func expose_opening() -> void:
	if boss and not dead:
		opening_left = OPENING_DURATION
		queue_redraw()

func ordinary_swing() -> bool:
	return swing_clip == &"attack" and not caster and not charger

func parry_cue_active() -> bool:
	return telegraph > 0 and telegraph <= prey.PARRY_WINDOW and ordinary_swing()

func blade_obstacle() -> Node2D:
	return Combat.first_cover(get_tree().get_nodes_in_group("dungeon_cover"),global_position,global_position+Vector2(face*melee_reach,0))

func melee_reaches(feet: Vector2,_height: float) -> bool:
	var offset := feet-global_position
	return offset.x*face >= 0 and offset.x*face <= melee_reach and absf(offset.y) <= MELEE_DEPTH

func parried() -> void:
	retreat_left = 0
	regroup_side = 0
	recovery_left = 0
	super.parried()

# A witness needs both a view of the clash and an open step away from the hero.
func wary_step_from(clash: Vector2, covers: Array) -> Vector2:
	if dead or telegraph > 0 or recovery_left > 0 or hurt_left > 0 or hit_grace > 0 or opening_left > 0 or airborne or pull_active or knockback_speed != 0 or retreat_left > 0 or wary_left > 0:
		return Vector2.INF
	if position.distance_to(prey.position) > 152 or (clash.x-position.x)*face < -18 or Combat.blocked(covers,position,clash):
		return Vector2.INF
	var away := 1 if position.x >= prey.position.x else -1
	var side := 1 if position.y >= prey.position.y else -1
	for depth in [side,-side]:
		var spot := (position+Vector2(away*52,depth*29)).clamp(bounds.position,bounds.end)
		if spot.distance_to(prey.position) < position.distance_to(prey.position)+24: continue
		if not Combat.blocked(covers,position,spot,8): return spot
	return Vector2.INF

func take_wary_step(spot: Vector2) -> void:
	wary_goal = spot
	wary_left = 0.56
	regroup_side = 0
	dodge_left = 0
	pincer_path.clear()
	flank_side = 0

func receive_vent_hit(amount: int) -> void:
	if dead: return
	flash = maxf(flash,0.12)
	_damage(amount)

func knock_back(direction: int) -> void:
	if boss or has_super_armor() or pull_active or absf(pull_x) > 2: return
	wall_rebound = false
	thrown_body = false
	knockback_speed = direction*KNOCKBACK_SPEED
	set_physics_process(true)

func nudge_back(direction: int, speed := 125.0) -> void:
	if dead or boss or has_super_armor() or pull_active or absf(pull_x) > 2: return
	wall_rebound = false
	thrown_body = false
	var target := direction * speed
	if is_zero_approx(knockback_speed) or signi(roundi(knockback_speed)) == direction:
		knockback_speed = direction * maxf(absf(knockback_speed), speed)
	else:
		knockback_speed = target

func drive_down() -> void:
	if dead or boss or has_super_armor(): return
	super.drive_down()
	if driven_down: knockback_speed = 0

func pull_toward(offset_x: float) -> void:
	if dead or has_super_armor(): return
	if not pull_active:
		_cancel_telegraph()
		wall_rebound = false
		rush_left = 0
		retreat_left = 0
		knockback_speed = 0
		thrown_body = false
		pincer_path.clear()
	super.pull_toward(offset_x)

func _advance_pull(delta: float) -> void:
	var destination := position
	destination.x += move_toward(pull_x,pull_target_x,260.0*delta)
	if is_finite(pull_lane):
		destination.y += move_toward(global_position.y,pull_lane,VORTEX_LANE_SPEED*delta)-global_position.y
	var step := destination.clamp(bounds.position,bounds.end)-position
	pull_x = 0
	if step.is_zero_approx(): return
	var fraction := 1.0
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		fraction = minf(fraction,_cover_entry(cover,position,step))
	position += step*fraction
	pull_target_x -= step.x*fraction

func spit_out(direction: int, downward := false) -> void:
	if dead or has_super_armor(): return
	wall_rebound = false
	super.spit_out(direction,downward)
	# Dungeon bodies use the same swept collision as a finishing blow.
	knockback_speed = spit_speed*(0.5 if boss else 1.0)
	thrown_body = true
	spit_speed = 0

func _slide_back(delta: float) -> void:
	if pull_active or absf(spit_speed) > 0:
		knockback_speed = 0.0
		return
	var duration := minf(delta,absf(knockback_speed)/KNOCKBACK_DECEL)
	var next_speed := move_toward(knockback_speed,0,KNOCKBACK_DECEL*duration)
	var direction := int(signf(knockback_speed))
	var dest := clampf(position.x+(knockback_speed+next_speed)*0.5*duration,bounds.position.x,bounds.end.x)
	var step := Vector2(dest-position.x,0)
	var first := INF
	var obstacle: Node2D
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if (cover.position.x-position.x)*direction < 0: continue
		var entry := Bolt.footprint_entry(position,step,cover.position,cover.HALF+Vector2(12,4))
		if entry < first:
			first = entry
			obstacle = cover
	var bystander: Node2D
	if thrown_body:
		for ally in get_tree().get_nodes_in_group("fighter_targets"):
			if ally == self: continue
			if absf(ally.air_elevation-air_elevation)>54 and not (ally.has_method("can_catch_high_throw") and ally.can_catch_high_throw(air_elevation,direction)): continue
			var footprint := RUSH_BODY
			if ally.boss: footprint.x = maxf(footprint.x,ally.get_meta("hit_radius",RUSH_BODY.x))
			var entry := _rush_entry(position,position+step,ally.position+Vector2(ally.pull_x,0),footprint)
			if entry < first:
				first = entry
				bystander = ally
	var initial_speed := absf(knockback_speed)
	position += step*minf(1,first)
	knockback_speed = next_speed
	if bystander:
		knockback_speed = 0
		var damage := mini(12,bystander.hp)
		var impact: ChargeImpact = bystander.receive_charge_impact(damage,Vector2(direction,0))
		throw_clash.emit(bystander,0 if impact==ChargeImpact.BRACED else damage,impact)
	elif obstacle:
		knockback_speed = 0
		wall_rebound = false
		obstacle.strike(12,direction)
		var amount := mini(FixedCover.SPIKE_IMPACT if obstacle is FixedCover and obstacle.spiked else 8,hp)
		if amount > 0: receive_cart_hit(amount,direction)
		if thrown_body and not dead and not boss and not has_super_armor() and obstacle.get_script()==FixedCover and not obstacle.barricade:
			var distance := absf(step.x)*first
			var impact_speed := sqrt(maxf(0,initial_speed*initial_speed-2*KNOCKBACK_DECEL*distance))
			if impact_speed >= WALL_REBOUND_MIN_SPEED:
				thrown_body = false
				wall_rebound = true
				knockback_speed = -direction*impact_speed*WALL_REBOUND_RETENTION
				airborne = true
				air_elevation = maxf(1,air_elevation)
				air_speed = 250
		slammed.emit(direction,amount)
	elif dest == bounds.position.x or dest == bounds.end.x:
		knockback_speed = 0
	if knockback_speed == 0: thrown_body = false
	queue_redraw()

func receive_cart_hit(amount: int, direction: int) -> void:
	receive_vent_hit(amount)
	if dead or has_super_armor(): return
	pincer_path.clear()
	_cancel_telegraph()
	rush_left = 0.0
	retreat_left = 0.0
	sway_dir = direction
	wobble = 1.0
	hurt_left = HURT_TIME
	hit_grace = maxf(hit_grace,HURT_TIME)

func receive_charge_impact(amount: int, travel: Vector2) -> ChargeImpact:
	if amount > 0: receive_cart_hit(amount,1 if travel.x >= 0 else -1)
	return ChargeImpact.BODY

func _damage(amount: int) -> void:
	if dead:
		return
	hp = maxi(0, hp - amount)
	health_changed.emit(hp)
	if hp == 0:
		dead = true
		_cancel_telegraph()
		opening_left = 0.0
		if signature:
			signature.hide()
		remove_from_group("fighter_targets")
		set_physics_process(knockback_speed != 0)
		fallen.emit()
		var fade := create_tween()
		if motion.has_clip(&"death"):
			art.rotation = 0.0
			art.modulate = Color.WHITE
			_bleed_mat.set_shader_parameter("strength",0.0)
			motion.pose(&"death",0.0)
			fade.tween_method(func(t: float): motion.pose(&"death",t),0.0,1.0,0.85)
			fade.parallel().tween_property(art,"position:y",0.0,0.24)
		fade.tween_property(self, "modulate:a", 0.0, 0.22)
		fade.tween_callback(queue_free)
	queue_redraw()

func _can_wind_up() -> bool:
	if is_instance_valid(prey) and prey.action == &"defeat": return false
	var count := 0
	for other in get_tree().get_nodes_in_group("fighter_targets"):
		if other != self and other.get("telegraph") != null and other.telegraph > 0:
			count += 1
	return count < 2

func _prepare_mark(kind: MarkedAttack.Kind, at: Vector2) -> bool:
	if dead or telegraph > 0 or opening_left > 0 or pace > 0 or tactic_rest > 0 or not _can_wind_up(): return false
	at = at.clamp(bounds.position,bounds.end)
	var count := 0
	for mark: MarkedAttack in get_tree().get_nodes_in_group(MarkedAttack.TACTICAL_GROUP):
		if mark.is_queued_for_deletion() or mark.resolved: continue
		count += 1
		var spacing: Vector2 = MarkedAttack.RADII[kind] + MarkedAttack.RADII[mark.kind]
		if ((at-mark.global_position)/spacing).length_squared() < 1 or count >= 2: return false
	marked_attack = MarkedAttack.new()
	marked_attack.kind = kind
	marked_attack.position = get_parent().to_local(at)
	get_parent().add_child(marked_attack)
	face = 1 if prey.global_position.x >= global_position.x else -1
	swing_clip = &"cast" if caster else &"attack"
	swing_contact = motion.contact_phase(swing_clip)
	counter()
	pace = 2.2
	tactic_rest = 4.8 if caster else 4.0
	return true

func _is_warded() -> bool:
	return is_instance_valid(ward) and ward.protects(global_position+Vector2(pull_x,0),air_elevation)

func _seek_ward(delta: float) -> bool:
	if not trap_evasion or not is_instance_valid(ward) or not ward.powered or ward.hp <= 0:
		return false
	if _is_warded():
		ward_retreat_left = 0.0
		return false
	if not tried_ward and hp*2 <= max_hp and position.distance_to(ward.position) < 250:
		tried_ward = true
		ward_retreat_left = 1.75
	if ward_retreat_left <= 0: return false
	ward_retreat_left = maxf(0,ward_retreat_left-delta)
	var side := 1 if position.x >= ward.position.x else -1
	var goal := ward.position+Vector2(side*72,lane)
	face = 1 if goal.x >= position.x else -1
	_walk(goal,delta)
	return true

func counter() -> void:
	if opening_left > 0.0:
		return
	if boss and next_heavy and telegraph <= 0.0:
		_prepare_signature()
	super.counter()

func _prepare_signature() -> void:
	quake_center = position
	var enraged := hp * 2 <= max_hp
	if is_instance_valid(prey) and signature_kind in [Pattern.Kind.ROOTS,Pattern.Kind.STAR]:
		quake_center = position.move_toward(prey.position,215.0 if enraged else 160.0)
	signature.prepare(signature_kind,get_parent().to_global(quake_center),face,enraged,Journey.DUNGEONS[Journey.dungeon].glow)

func _cancel_telegraph() -> void:
	_reset_attack_pose()
	if is_instance_valid(marked_attack):
		marked_attack.hide()
		marked_attack.queue_free()
		marked_attack = null
	super._cancel_telegraph()
	wary_left = 0
	if signature and shockwave <= 0.0:
		signature.hide()

func _walk(goal: Vector2, delta: float, speed_factor := 1.0) -> void:
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	navigation.configure(bounds,covers)
	goal = navigation.next_point(position,goal)
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("fighter_targets"):
		if other == self or other.air_elevation >= 54:
			continue
		var apart := position - Vector2(other.position)
		var distance := apart.length()
		if is_zero_approx(distance):
			push.y += 37 if get_instance_id()>other.get_instance_id() else -37
		elif distance < 37:
			push += apart / distance * (37 - distance)
	var next := position.move_toward(goal,speed * speed_factor * delta * Brambles.speed_factor(get_tree(),global_position))
	var spread := (next + push.limit_length(44) * delta).clamp(bounds.position,bounds.end)
	if navigation.can_step(position,spread):
		position = spread
	elif navigation.can_step(position,next):
		position = next

# First contact along the locked path, measured as a fraction of this step.
func _rush_entry(start: Vector2, finish: Vector2, feet: Vector2, footprint := RUSH_BODY) -> float:
	var from := (start-feet)/footprint
	var travel := (finish-start)/footprint
	if travel.is_zero_approx() or from.dot(travel) > 0: return INF
	if from.length_squared() <= 1.0: return 0.0
	var entry := Geometry2D.segment_intersects_circle(from,from+travel,Vector2.ZERO,1.0)
	return entry if entry >= 0 else INF

func _give_charge_room(delta: float) -> bool:
	if not trap_evasion: return false
	if not is_instance_valid(yielding_to) or yielding_to.dead or (yielding_to.telegraph <= 0 and yielding_to.rush_left <= 0):
		yielding_to = null
		var covers := get_tree().get_nodes_in_group("dungeon_cover")
		for ally in get_tree().get_nodes_in_group("fighter_targets"):
			if not ally.charger or ally.telegraph <= 0 or ally.TELEGRAPH_TIME-ally.telegraph < 0.10: continue
			var end: Vector2 = ally.position+ally.aim*RUSH_TIME*RUSH_SPEED
			if not is_finite(_rush_entry(ally.position,end,position)) or not ally._breachable_lane(covers,position): continue
			var at: Vector2 = Geometry2D.get_closest_point_to_segment(position,ally.position,end)
			var normal: Vector2 = ally.aim.orthogonal()
			var side := 1 if (position-at).dot(normal) >= 0 else -1
			for direction in [side,-side]:
				var point := (at+normal*float(direction)*36).clamp(bounds.position,bounds.end)
				if absf((point-at).dot(normal)) < 28 or Combat.blocked(covers,position,point): continue
				yielding_to = ally
				passing_point = point
				break
			if yielding_to: break
	if not yielding_to: return false
	_walk(passing_point,delta,1.4)
	return true

func _weak_fence(cover: Node2D) -> bool:
	return cover.get_script() == FixedCover and cover.barricade and cover.hp > 0 and cover.hp <= RUSH_IMPACT

func _cover_entry(cover: Node2D, start: Vector2, travel: Vector2) -> float:
	var entry := Bolt.footprint_entry(start,travel,cover.position,cover.HALF+Vector2(9,9))
	if entry == 0:
		var relative: Vector2 = start-cover.position
		var outward: Vector2 = relative-relative.clamp(-cover.HALF,cover.HALF)
		if not outward.is_zero_approx() and outward.dot(travel) >= 0: return INF
	return entry

func _breachable_lane(covers: Array, target: Vector2) -> bool:
	for cover in covers:
		if not _weak_fence(cover) and is_finite(_cover_entry(cover,position,target-position)): return false
	return true

func rush_warning_vector(distance := RUSH_SPEED*RUSH_TIME) -> Vector2:
	var travel := (position+aim*distance).clamp(bounds.position,bounds.end)-position
	var stop := 1.0
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if not _weak_fence(cover): stop = minf(stop,_cover_entry(cover,position,travel))
	return travel*stop

func _rush_player_entry(start: Vector2, finish: Vector2) -> float:
	return _rush_entry(start,finish,prey.position)

# True when the charge ends against another body or solid cover.
func _rush(delta: float) -> bool:
	var step := minf(delta,rush_left)
	rush_left -= step
	var start := position
	var next := (start + aim * rush_speed * step).clamp(bounds.position,bounds.end)
	var travel := next-start
	var ally_hit: Node2D
	var obstacle: Node2D
	var nearest := INF
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self or ally.air_elevation >= 53: continue
		var entry := _rush_entry(position,next,ally.position+Vector2(ally.pull_x,0))
		if entry < nearest:
			nearest = entry
			ally_hit = ally
	var fences: Array[Dictionary] = []
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		var entry := _cover_entry(cover,start,travel)
		if not is_finite(entry): continue
		if _weak_fence(cover):
			fences.append({"cover":cover,"entry":entry})
		elif entry <= nearest:
			nearest = entry
			obstacle = cover
	var stop := start+travel*minf(nearest,1.0)
	fences.sort_custom(func(a,b): return a.entry < b.entry)
	for fence in fences:
		if fence.entry >= nearest: break
		fence.cover.strike(RUSH_IMPACT,int(signf(aim.x)))
		rush_obstacle.emit(fence.cover,true)
	for plate in get_tree().get_nodes_in_group("dungeon_pressure_plates"):
		plate.press_from_charge(start,stop)
	var player_entry := _rush_player_entry(start,next)
	if not rush_hit and player_entry < nearest:
		rush_hit = true
		rush_contact.emit(start.x+travel.x*player_entry-aim.x*24)
	position = stop
	if int(rush_left / 0.055) != int((rush_left + step) / 0.055):
		EnemyAttackFx.spawn_afterimage(get_parent(), art, Color("#ffaa7066"), 0.18)
	if obstacle:
		rush_left = 0
		obstacle.strike(RUSH_IMPACT,int(signf(aim.x)))
		if obstacle.get_script() == FixedCover:
			if not obstacle.barricade:
				recovery_left = 0
				opening_left = OPENING_DURATION
			rush_obstacle.emit(obstacle,false)
	elif ally_hit:
		rush_left = 0.0
		recovery_left = 0.0
		opening_left = 0.85
		var damage := 0 if ally_hit.boss else maxi(1,roundi(max_hp*0.18))
		var impact: ChargeImpact = ally_hit.receive_charge_impact(damage,aim)
		if impact == ChargeImpact.BRACED:
			damage = 0
			opening_left = OPENING_DURATION
			last_blocker = ally_hit
		rush_clash.emit(ally_hit,damage,impact)
	return obstacle != null or ally_hit != null

func _heads_into_shield(start: Vector2) -> bool:
	var direction: Vector2 = start.direction_to(prey.position)
	if direction.x*last_blocker.face > -0.55: return false
	var end := start+direction*RUSH_SPEED*RUSH_TIME
	return is_finite(_rush_entry(start,end,last_blocker.position+Vector2(last_blocker.pull_x,0)))

func _choose_charge_angle(delta: float) -> bool:
	if not is_instance_valid(last_blocker) or last_blocker.dead or last_blocker.guard_left <= 0: return false
	if not _heads_into_shield(position): return false
	checking_shield = true
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var best := Vector2.INF
	var cost := INF
	for depth in [-25,25]:
		var point := Vector2(position.x,clampf(prey.position.y+depth,bounds.position.y,bounds.end.y))
		var distance := position.distance_squared_to(point)
		if distance >= cost or _heads_into_shield(point) or Combat.blocked(covers,point,prey.position): continue
		best = point
		cost = distance
	if best.is_finite(): _walk(best,delta,1.25)
	return true

func _dodge_blade(offset: Vector2, delta: float, waves_only := false) -> bool:
	if dodge_left <= 0:
		if not waves_only and prey.action == &"eruption" and dodge_rest > 0 and absf(offset.y) > Combat.AREA_DEPTH and (prey.last_frame < prey.ERUPTION_CONTACT_FRAME or prey.eruption_tick_left > 0):
			# 绕过血柱后沿外侧逼近，最后一段结束再切回玩家所在的线。
			_walk(Vector2(prey.position.x,position.y),delta)
			return true
		if not waves_only and prey.action == &"soul_grasp" and prey.soul_grasp_absorb_left > 0 and dodge_rest > 0 and absf(offset.y) > prey.SOUL_GRASP_DEPTH:
			# 已绕开吸口就沿外线靠近，玩家松键后恢复包抄。
			_walk(Vector2(prey.position.x,position.y),delta)
			return true
		if dodge_rest > 0:
			# Keep the sidestep until the painted front crosses our x coordinate.
			for wave in get_tree().get_nodes_in_group("dodgeable_waves"):
				var crossing := Vector2(global_position.x,wave.global_position.y)
				if not wave.is_queued_for_deletion() and absf(global_position.y-crossing.y) > wave.DEPTH and wave.threatens(crossing):
					return true
			return false
		var clearance := 32.0
		var danger_lane := prey.position.y
		var approaching_wave: Node2D
		for wave in get_tree().get_nodes_in_group("dodgeable_waves"):
			if not wave.is_queued_for_deletion() and wave.threatens(global_position):
				approaching_wave = wave
				break
		if approaching_wave:
			danger_lane = get_parent().to_local(approaching_wave.global_position).y
		elif waves_only:
			return false
		elif prey.action == &"eruption":
			if prey.last_frame < 1 or prey.last_frame >= prey.ERUPTION_CONTACT_FRAME: return false
			if absf(offset.x) > Combat.ERUPTION_RADIUS or absf(offset.y) < 28 or absf(offset.y) > Combat.AREA_DEPTH: return false
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position): return false
			clearance = Combat.AREA_DEPTH+6
		elif prey.action == &"slam" and prey.elevation > 6 and prey.lift_speed < 0:
			var fall_time: float = (prey.lift_speed+sqrt(prey.lift_speed*prey.lift_speed+2*prey.gravity*prey.elevation))/prey.gravity
			var landing_x: float = clampf(prey.position.x+prey.velocity.x*fall_time,bounds.position.x,bounds.end.x)
			var ahead: float = (position.x-landing_x)*prey.facing
			var half_width := float(get_meta("hit_radius",22.0))
			var half_depth := float(get_meta("hit_depth",27.0)) + Combat.SLAM_EXTRA_DEPTH
			if ahead < -half_width or ahead > Combat.SLAM_REACH + half_width or absf(offset.y) > half_depth: return false
			clearance = half_depth + 5.0
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),prey.position,position): return false
		elif prey.action == &"silver_fall" and prey.elevation > 0:
			if (offset/prey.silver_radius).length_squared() > 1: return false
			clearance = prey.silver_radius.y+4
		elif prey.action == &"soul_grasp":
			var ahead: float = -offset.x*prey.facing
			if prey.last_frame < 1 or prey.soul_grasp_absorb_left <= 0 or ahead < 32 or ahead > prey.SOUL_GRASP_PULL_RANGE: return false
			if absf(offset.y) < 38 or absf(offset.y) > prey.SOUL_GRASP_DEPTH: return false
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position): return false
			clearance = prey.SOUL_GRASP_DEPTH+6
		elif prey.action == &"wave_grab":
			# Only a scout near the outer lip can see the scoop and clear the blade in time.
			var ahead: float = -offset.x*prey.facing
			if prey.last_frame != 1 or ahead < 44 or ahead > prey.WAVE_GRAB_REACH.x or absf(offset.y)<15 or absf(offset.y)>prey.WAVE_GRAB_REACH.y: return false
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position): return false
		elif prey.action == &"scoop":
			# 刀尖侧面的敌人能从压低剑身的动作读出捞斩，贴身和正中线仍然危险。
			var ahead: float = -offset.x*prey.facing
			var hit: Array = prey.HITS[&"scoop"][0]
			if prey.last_frame < 2 or prey.last_frame >= hit[0] or ahead < 72 or ahead > hit[1]: return false
			var depth := float(get_meta("hit_depth",27))
			if absf(offset.y) < depth*0.45 or absf(offset.y) > depth: return false
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position): return false
			clearance = depth+5
		elif prey.action in [&"full_moon",&"charge_finish"]:
			var ahead: float = -offset.x*prey.facing
			var contact_frame := 3 if prey.action == &"charge_finish" else 4
			if prey.last_frame < 1 or prey.last_frame >= contact_frame or ahead < 32 or ahead > 150 or absf(offset.y)>27: return false
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position): return false
		elif prey.action == &"triple_cut":
			# 看到前一刀挥出才向旁边撤，能被下一刀折向追上。
			if prey.rush_cut_stage >= 2 or prey.last_frame < prey.TRIPLE_CONTACT[prey.rush_cut_stage]: return false
			var ahead: float = -offset.x*prey.facing
			if ahead < 52 or ahead > 178 or absf(offset.y) > 26: return false
			if Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position): return false
		else:
			if prey.action not in [&"jump",&"air_cut"] or prey.elevation < 30 or prey.lift_speed <= 0: return false
			var in_front: float = -offset.x * prey.facing
			if in_front < 22 or in_front > 138 or absf(offset.y) > 25: return false
		var side := 1 if position.y >= danger_lane else -1
		var covers := get_tree().get_nodes_in_group("dungeon_cover")
		for direction in [side,-side]:
			var goal := (position + Vector2(0,maxf(46,clearance)*direction)).clamp(bounds.position+Vector2.ONE,bounds.end-Vector2.ONE)
			if not bounds.has_point(goal) or absf(goal.y-danger_lane) < clearance: continue
			if covers.any(func(cover): return cover.blocks_segment(position,goal,8)): continue
			if not _dodge_lane_free(goal): continue
			dodge_goal = goal
			dodge_left = 0.27
			dodge_rest = 3.0
			break
	if dodge_left <= 0: return false
	dodge_left = maxf(0,dodge_left-delta)
	_walk(dodge_goal,delta,1.8)
	return true

func _dodge_lane_free(goal: Vector2) -> bool:
	var direction := signf(goal.y-position.y)
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self or not ally is Node2D: continue
		var relative: Vector2 = ally.global_position-global_position
		if absf(relative.x) >= 26: continue
		if relative.y*direction > 0 and absf(relative.y) < absf(goal.y-position.y)+12: return false
	return true

func _side_has_space(side: int, distance: float) -> bool:
	var x: float = prey.position.x+side*distance
	return x >= bounds.position.x and x <= bounds.end.x

func _crossing_path(finish: Vector2, covers: Array) -> PackedVector2Array:
	var first := 1 if position.y > prey.position.y else -1
	if absf(position.y-prey.position.y) < 7: first = 1 if prey.position.y < bounds.get_center().y else -1
	for direction in [first,-first]:
		var depth: float = prey.position.y+direction*49
		var entry := Vector2(position.x,depth)
		var exit := Vector2(finish.x,depth)
		if depth < bounds.position.y or depth > bounds.end.y: continue
		if Combat.blocked(covers,position,entry,9) or Combat.blocked(covers,entry,exit,9) or Combat.blocked(covers,exit,finish,9): continue
		return PackedVector2Array([entry,exit])
	return PackedVector2Array()

func _try_pincer(offset: Vector2, delta: float) -> bool:
	# Commit to the observed position. A player who moves out of it breaks the setup.
	if not pincer_path.is_empty() and (prey.position.distance_to(pincer_anchor) > 45 or pincer_rest < PINCER_REST):
		pincer_path.clear()
		flank_side = 0
	if pincer_path.is_empty():
		if pincer_rest > 0 or absf(offset.x) < 36 or absf(offset.x) > 153 or absf(offset.y) > 66: return false
		var side := 1 if offset.x > 0 else -1
		var finish := prey.position+Vector2(side*54,0)
		if not _side_has_space(side,54): return false
		var covers := get_tree().get_nodes_in_group("dungeon_cover")
		var has_front := false
		for ally in get_tree().get_nodes_in_group("fighter_targets"):
			if ally == self: continue
			if not ally.pincer_path.is_empty() and ally.flank_side == side: return false
			if ally.pull_active and offset.x * prey.facing < 0 and ally.position.distance_to(prey.position) < 92:
				has_front = true
				continue
			var holding: bool = ally.is_in_group("shield_bearers") and ally.guard_left > 0
			if not holding and not (ally.telegraph > 0 and ally.ordinary_swing()): continue
			if ally.melee_reaches(prey.position,prey.elevation) and ally.face == side and not Combat.blocked(covers,ally.position,prey.position):
				has_front = true
		if not has_front: return false
		pincer_path = _crossing_path(finish,covers)
		if not pincer_path.is_empty():
			pincer_anchor = prey.position
			flank_side = side
			pincer_rest = PINCER_WINDOW + PINCER_REST
	if pincer_path.is_empty(): return false
	while not pincer_path.is_empty() and position.distance_to(pincer_path[0]) < 5:
		pincer_path.remove_at(0)
	if pincer_path.is_empty(): return false
	_walk(pincer_path[0],delta,1.18)
	return true

func _coordinate_melee(offset: Vector2, delta: float) -> bool:
	if absf(offset.x)>240 or absf(offset.y)>80: return false
	var party := get_tree().get_nodes_in_group("fighter_targets")
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var has_front := false
	for ally in party:
		if ally==self or ally.telegraph<=0 or not ally.ordinary_swing(): continue
		if not ally.melee_reaches(prey.global_position,prey.elevation): continue
		if Combat.blocked(covers,global_position,ally.global_position) or Combat.blocked(covers,ally.global_position,prey.global_position): continue
		if ally.face==face:
			has_front = absf(offset.x)>=28
		elif pace<=0 and offset.x!=0 and absf(offset.x)<=melee_reach-24 and absf(offset.y)<=27:
			if not Combat.blocked(covers,global_position,prey.global_position):
				waiting_to_follow = true
				return true
	if not has_front: return false
	var side := 1 if position.y>=prey.position.y else -1
	var best_cost := INF
	for backstep: float in [70.0,110.0]:
		for depth: int in [side,-side]:
			var spot := prey.position + Vector2(-face*backstep,depth*43)
			if not bounds.has_point(spot) or Combat.blocked(covers,spot,spot,9): continue
			var cost := position.distance_to(spot) + (backstep-70)*1.25
			for ally in party:
				if ally==self: continue
				if ally.support_spot.distance_squared_to(spot)<34*34:
					cost = INF
					break
				if ally.air_elevation<54 and ally.position.distance_squared_to(spot)<30*30: cost += 45
			if cost<best_cost:
				best_cost = cost
				support_spot = spot
	if not support_spot.is_finite(): return false
	_walk(support_spot,delta)
	return true

func _pursue(offset: Vector2, delta: float) -> bool:
	face = 1 if offset.x > 0 else -1
	if flanker and _dodge_blade(offset,delta): return true
	if flanker:
		if prey.action == &"rebound":
			pincer_path.clear()
		elif _try_pincer(offset,delta): return true
		if flank_side != 0 and not _side_has_space(flank_side,48):
			flank_side = -flank_side
	if cast_sidestep_left > 0:
		cast_sidestep_left = maxf(0.0,cast_sidestep_left-delta)
		_walk(Vector2(position.x,cast_sidestep_y),delta)
		return true
	if regroup_side != 0:
		if pace > 0.65 and absf(offset.x) < 145:
			_walk(prey.position + Vector2(-face*114,regroup_side*42),delta)
			return true
		regroup_side = 0
	if not (caster or charger or flanker or boss) and _coordinate_melee(offset,delta): return true
	var reach: float = 275.0 if caster else (173.0 if charger else melee_reach - 24.0)
	var far_quake := boss and next_heavy
	if far_quake:
		reach = 215 if hp * 2 <= max_hp else 157
	var aligned := absf(offset.x) <= reach and absf(offset.y) <= (65 if far_quake else (50 if caster else 27))
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var clear := not Combat.blocked(covers,position,prey.global_position)
	if charger and not clear: clear = _breachable_lane(covers,prey.global_position)
	if flanker and flank_side != 0 and face == flank_side and absf(offset.x) > 42:
		aligned = false
	if flanker and prey.action == &"rebound":
		aligned = false
		flank_side = -prey.facing
		if not _side_has_space(flank_side,48): flank_side = -flank_side
	if aligned and (clear or far_quake) and pace <= 0 and _can_wind_up():
		if charger and _choose_charge_angle(delta): return true
		aim = offset.normalized() if not offset.is_zero_approx() else Vector2(face,0)
		var warden_heavy := species == "chain_warden" and (_warden_strikes % 2 == 1)
		if species == "chain_warden":
			_warden_strikes += 1
		swing_clip = &"cast" if caster else (&"heavy" if charger or (boss and next_heavy) or warden_heavy else &"attack")
		swing_contact = motion.contact_phase(swing_clip)
		counter()
		pace = 2.9 if caster or charger else (1.9 if boss else 2.25)
		if species == "niulai_boss": pace = 1.2 if hp * 2 <= max_hp else 1.55
	else:
		var distance := 200.0 if caster else (138.0 if charger else minf(55.0,melee_reach-34.0))
		var goal := prey.global_position + Vector2(-face*distance,lane)
		if flanker:
			if flank_side == 0:
				flank_side = -prey.facing
				if not _side_has_space(flank_side,48):
					flank_side = -flank_side
			goal = prey.global_position + Vector2(flank_side*54,lane)
			# Commit to the crossing lane until we are past the player. Otherwise the
			# diagonal shortcut passes straight through the player's sword arm.
			if (position.x-prey.position.x)*flank_side < 15 and absf(offset.x) < 160:
				var pass_y := clampf(prey.position.y + (46 if prey.position.y < bounds.get_center().y else -46),bounds.position.y,bounds.end.y)
				goal.y = pass_y
				if absf(position.y-pass_y) > 13 and absf(offset.x) > 32:
					goal.x = position.x
		if not clear:
			goal = prey.global_position
		_walk(goal,delta)
		return true
	return false

func _retreat(delta: float) -> void:
	_walk(position + Vector2(-face*65,35 if lane >= 0 else -35),delta)

func _physics_process(delta: float) -> void:
	support_spot = Vector2.INF
	waiting_to_follow = false
	tactic_rest = maxf(0,tactic_rest-delta)
	armor_left = maxf(0,armor_left-delta)
	combo_window = maxf(0,combo_window-delta)
	checking_shield = false
	var sliding := knockback_speed != 0.0
	if sliding:
		_slide_back(delta)
		if dead and knockback_speed == 0: set_physics_process(false)
	if dead or not is_instance_valid(prey):
		return
	var previous_position := position
	var offset := prey.global_position - global_position
	pace = maxf(0.0, pace - delta * attack_rate)
	pincer_rest = maxf(0.0,pincer_rest-delta)
	dodge_rest = maxf(0,dodge_rest-delta)
	if hurt_left > 0 or airborne or pull_active: dodge_left = 0
	ward_flash = maxf(0.0,ward_flash-delta)
	recovery_left = maxf(0.0, recovery_left - delta * attack_rate)
	hurt_left = maxf(0.0, hurt_left - delta)
	shockwave = maxf(0.0, shockwave - delta)
	var stepping := false
	var refuge := Vector2.INF
	avoiding_cart = false
	var free_to_move: bool = prey.action != &"defeat" and not sliding and telegraph <= 0 and recovery_left <= 0 and opening_left <= 0 and not airborne and not pull_active and hit_grace <= 0.0
	if trap_evasion and free_to_move:
		refuge = trap_evasion.destination(get_tree(),global_position,bounds,0.16 if flanker else 0.24)
		if not refuge.is_finite():
			for cart in get_tree().get_nodes_in_group("rolling_mine_carts"):
				if cart.is_queued_for_deletion(): continue
				refuge = cart.escape_point(global_position,bounds,0.12 if flanker else 0.19)
				if refuge.is_finite():
					avoiding_cart = true
					break
	if rush_left > 0:
		_rush(delta)
	elif refuge.is_finite():
		if position.distance_squared_to(refuge) > 4.0:
			if absf(refuge.x-position.x) > 2: face = 1 if refuge.x > position.x else -1
			_walk(refuge,delta,1.35)
			stepping = true
	elif retreat_left > 0 and not airborne and not pull_active and hit_grace <= 0.0:
		retreat_left = maxf(0,retreat_left-delta)
		_retreat(delta)
		stepping = true
	elif free_to_move:
		if wary_left > 0:
			face = 1 if offset.x > 0 else -1
			_walk(wary_goal,delta,1.35)
			stepping = true
		else:
			stepping = _give_charge_room(delta) or _seek_ward(delta) or _pursue(offset,delta)
	wary_left = maxf(0,wary_left-delta)
	var winding := telegraph > 0.0
	super._physics_process(delta)
	if not airborne: wall_rebound = false
	if signature and signature.visible:
		if telegraph > 0.0 and next_heavy:
			signature.advance(1.0-telegraph/windup_time(),false)
		elif shockwave > 0.0:
			signature.advance(1.0-shockwave/AFTER_IMPACT,true)
		else:
			signature.hide()
	shadow.scale.x *= float(get_meta("hit_height")) / 150.0 if boss else 0.52 * body_size_multiplier
	shadow.scale.y *= body_size_multiplier
	position = position.clamp(bounds.position, bounds.end)
	var distance_walked := previous_position.distance_to(position)
	stepping = stepping and distance_walked > 0.005
	art.flip_h = face > 0
	_strike_burst = maxf(0.0, _strike_burst - delta)
	if hurt_left > 0.0 or airborne:
		motion.pose(&"hurt",minf(0.8,1.0 - hurt_left / HURT_TIME) if airborne else 1.0 - hurt_left / HURT_TIME)
	elif telegraph > 0.0:
		motion.pose(swing_clip,swing_contact * (1.0 - telegraph / windup_time()))
	elif winding and (recovery_left > 0 or rush_left > 0):
		# Show the marked strike on the release tick, before the charge takes over.
		motion.pose(swing_clip, swing_contact)
	elif rush_left > 0.0 and motion.has_clip(&"rush"):
		motion.pose(&"rush",1.0 - rush_left / RUSH_TIME)
	elif recovery_left > 0.0:
		motion.pose(swing_clip,swing_contact + (1.0 - swing_contact) * (1.0 - recovery_left / recovery_duration))
	elif opening_left > 0.0:
		motion.pose(&"hurt",0.62)
	else:
		# Scale the gait by ground travel so slowing in a crowd also slows the feet.
		var clip_delta := distance_walked / (95.0 if boss else 80.0) if stepping else delta
		motion.loop(&"walk" if stepping else &"idle",clip_delta)
	if stepping and not motion.has_clip(&"walk"):
		stride += delta * 12
		art.position.y -= absf(sin(stride)) * 5
	var spin_active: bool = get("spin_phase") != null and int(get("spin_phase")) != 0
	if not dead and hurt_left <= 0.0 and not airborne and not pull_active and opening_left <= 0.0 and not spin_active:
		if telegraph > 0.0:
			if attack_sway_enabled:
				var wind_frac := 1.0 - clampf(telegraph / maxf(windup_time(), 0.01), 0.0, 1.0)
				var coil := smoothstep(0.0, 0.88, wind_frac)
				if caster and not ordinary_swing():
					art.position.x -= float(face) * (5.0 + 3.5 * coil)
					art.position.y -= 3.0 * coil
					art.rotation += -float(face) * 0.06 * coil
					_apply_squash(Vector2(1.0 - 0.06 * coil, 1.0 + 0.07 * coil))
				else:
					var pull_back := 11.0 if charger else 9.5
					art.position.x -= float(face) * pull_back * coil
					art.position.y += 2.5 * coil
					art.rotation += -float(face) * 0.09 * coil
					_apply_squash(Vector2(1.0 + 0.07 * coil, 1.0 - 0.08 * coil))
			else:
				_apply_squash(Vector2.ONE)
		elif _strike_burst > 0.0:
			var burst_u := 1.0 - clampf(_strike_burst / maxf(_strike_burst_total, 0.01), 0.0, 1.0)
			var snap := pow(1.0 - burst_u, 1.8)
			if rush_left > 0.0:
				art.rotation += float(face) * 0.14
				_apply_squash(Vector2(1.10, 0.92))
			elif _strike_caster:
				art.position.x -= float(face) * 9.0 * snap
				art.rotation += -float(face) * 0.11 * snap
				_apply_squash(Vector2(1.0 - 0.08 * snap, 1.0 + 0.09 * snap))
			else:
				var lunge_px := 15.0 if boss else (16.0 if charger else 13.5)
				art.position.x += float(face) * lunge_px * snap
				art.position.y += 2.0 * sin(minf(burst_u * 2.2, 1.0) * PI)
				art.rotation += float(face) * (0.08 if boss else 0.14) * snap
				_apply_squash(Vector2(1.0 + 0.13 * snap, 1.0 - 0.10 * snap))
		else:
			_apply_squash(Vector2.ONE)
	else:
		_reset_attack_pose()
	queue_redraw()

func tell_text() -> String:
	if is_instance_valid(marked_attack): return MarkedAttack.TITLES[marked_attack.kind]
	if avoiding_cart: return "让开矿轨"
	if wary_left > 0: return "避其锋芒"
	if waiting_to_follow and not dead and hurt_left<=0: return "伺机夹击"
	if checking_shield: return "避开盾面"
	if dodge_left > 0: return "侧闪"
	if not pincer_path.is_empty() and not airborne and not pull_active: return "侧翼包抄"
	if opening_left > 0: return "失衡" if charger else "破绽"
	if telegraph > 0:
		if boss and next_heavy: return Pattern.TITLES[signature_kind]
		if charger: return "冲锋"
		if caster: return "施法"
		var obstacle := blade_obstacle()
		if obstacle is SporeMushroom and ordinary_swing(): return "挥击 · 可诱出孢雾"
		return "挥击 · 可诱爆" if obstacle is PowderKeg and not obstacle.burning and ordinary_swing() else "挥击"
	return ""

func tell_color() -> Color:
	if is_instance_valid(marked_attack): return MarkedAttack.COLORS[marked_attack.kind]
	return Color("#ffe299") if opening_left > 0 else Color("#ffd092")

func _draw() -> void:
	super._draw()
	if absf(knockback_speed) > 40:
		var momentum := absf(knockback_speed)/KNOCKBACK_SPEED
		var behind := -signf(knockback_speed)
		for i in 3:
			var at := Vector2(behind*(6+5*i),3-i*6)
			draw_line(at,at+Vector2(behind*momentum*(17+5*i),1),Color(0.91,0.78,0.63,0.54*momentum),2,true)
	if dead: return
	if ward_flash > 0 and _is_warded():
		draw_set_transform(art.position+Vector2(0,-37),0,Vector2(0.75,1))
		draw_arc(Vector2.ZERO,42,0,TAU,40,Color(Ward.LIGHT,ward_flash/0.2),2.5,true)
		draw_set_transform(Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)
	if charger:
		if telegraph > 0:
			var end := rush_warning_vector()
			var edge := aim.orthogonal()*RUSH_BODY.y
			var dist := end.length()
			if dist > 1:
				var fill_frac := 1.0 - clampf(telegraph / maxf(windup_time(), 0.01), 0.0, 1.0)
				var fill_end := end * fill_frac
				draw_colored_polygon(PackedVector2Array([-edge,end-edge,end+edge,edge]),Color("#e574512e"))
				draw_colored_polygon(PackedVector2Array([-edge,fill_end-edge,fill_end+edge,edge]),Color("#ff9b5938"))
				for side in [-1,1]:
					var margin := edge*float(side)
					draw_line(margin,end+margin,Color("#f5a35eb8"),1.4,true)
				draw_dashed_line(Vector2.ZERO,end,Color("#ffe7b5"),2,9)
				for k in 3:
					var chevron := end * clampf(fposmod(fill_frac + float(k) / 3.0, 1.0), 0.1, 0.95)
					var fwd := aim * 9.0
					var perp := aim.orthogonal() * 7.0
					draw_polyline(PackedVector2Array([chevron - fwd + perp, chevron, chevron - fwd - perp]), Color("#fff1ccbb"), 1.8, true)
			if dist < RUSH_SPEED*RUSH_TIME-0.1: draw_line(end-edge,end+edge,Color("#ffcd87"),3,true)
		elif rush_left > 0:
			for k in 3:
				var sy := -18.0 - float(k) * 12.0
				var len_k := 48.0 - float(k) * 9.0
				draw_line(Vector2(-face * len_k, sy), Vector2(face * 8.0, sy), Color("#ffcf8acc"), 2.4 - k * 0.4, true)
	if caster and (telegraph <= 0 or not ordinary_swing()):
		var glow: Color = Journey.DUNGEONS[Journey.dungeon].glow
		if is_instance_valid(marked_attack): glow = MarkedAttack.COLORS[marked_attack.kind]
		var orb_at := art.position + Vector2(face * 24, -51)
		if telegraph > 0:
			var prog := 1.0 - clampf(telegraph / maxf(windup_time(), 0.01), 0.0, 1.0)
			var rot := prog * TAU * 1.4
			draw_arc(orb_at, 13.0 - 4.0 * prog, rot, rot + PI * 0.72, 16, Color(glow.lightened(0.35), 0.75), 1.8, true)
			draw_arc(orb_at, 13.0 - 4.0 * prog, rot + PI, rot + PI * 1.72, 16, Color(Color.WHITE, 0.7), 1.5, true)
			for i in 4:
				var spark_ang := float(i) * PI * 0.5 + rot * 0.5
				var spark_r := lerpf(22.0, 4.0, prog)
				var sp := orb_at + Vector2(cos(spark_ang), sin(spark_ang)) * spark_r
				draw_line(sp, orb_at.lerp(sp, 0.65), Color(glow.lightened(0.5), 0.85), 1.6, true)
			draw_arc(orb_at, 8.5 + 3.5 * (1.0 - prog), 0.0, TAU, 20, Color(glow, 0.68), 1.6, true)
			draw_circle(orb_at, 6.5 + (2.0 if prog > 0.72 else 0.0), Color.WHITE)
		draw_circle(orb_at, 6 if telegraph > 0 else 4, glow)
		if telegraph > 0 and not is_instance_valid(marked_attack):
			var prog := 1.0 - clampf(telegraph / maxf(windup_time(), 0.01), 0.0, 1.0)
			var beam_origin := Vector2(0, -46)
			var beam_end := aim * 150.0 + beam_origin
			draw_line(beam_origin, beam_end, Color(glow, 0.20 + 0.14 * prog), 8.0, true)
			draw_dashed_line(beam_origin, beam_end, Color(glow.lightened(0.38), 0.88), 2, 6)
			var marker := beam_origin.lerp(beam_end, prog)
			var dir_beam := aim.normalized()
			var ortho := dir_beam.orthogonal()
			draw_polyline(PackedVector2Array([marker - dir_beam * 6.0 + ortho * 5.0, marker, marker - dir_beam * 6.0 - ortho * 5.0]), Color(Color.WHITE, 0.82), 1.6, true)
	if telegraph > 0 and ordinary_swing():
		var travel := Vector2(face*melee_reach,0)
		var extent := 1.0
		var obstacle := blade_obstacle()
		if obstacle:
			extent = Bolt.footprint_entry(global_position,travel,obstacle.global_position,obstacle.HALF)
		var end := travel*extent
		var prog := 1.0 - clampf(telegraph / maxf(windup_time(), 0.01), 0.0, 1.0)
		if end.length_squared()>1.0:
			var band := Vector2(0.0, 11.0)
			draw_colored_polygon(PackedVector2Array([-band, end - band, end + band, band]), Color("#ff764822"))
			draw_colored_polygon(PackedVector2Array([-band, end * prog - band, end * prog + band, band]), Color("#ff985a38"))
			draw_line(Vector2.ZERO,end,Color("#342632cf"),3.5,true)
			draw_dashed_line(Vector2.ZERO,end,Color("#ffd099"),1.8,7,true)
			var sweep_pt := end * prog
			draw_polyline(PackedVector2Array([sweep_pt + Vector2(-face * 6.0, -5.0), sweep_pt, sweep_pt + Vector2(-face * 6.0, 5.0)]), Color("#fff3cfbb"), 1.8, true)
			draw_polyline(PackedVector2Array([end + Vector2(-face * 8.0, -6.0), end, end + Vector2(-face * 8.0, 6.0)]), Color("#ffe6ba"), 2.2, true)
		if parry_cue_active():
			draw_parry_glint(art.position+Vector2(face*38,-48))
		else:
			var wind_glint := art.position + Vector2(-face * 12.0 * (1.0 - prog), -46.0)
			draw_arc(wind_glint, lerpf(10.0, 4.5, prog), 0.0, TAU, 14, Color("#ffcf8799"), 1.5, true)
	elif telegraph > 0 and not is_instance_valid(marked_attack) and not (boss and next_heavy):
		draw_arc(Vector2(face * 32, -2),27,0,TAU,24,Color("#ff9d42"),2.4,true)
		draw_circle(Vector2(face * 32, -2),25,Color("#ff9d421f"))
