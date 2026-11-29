extends "res://world/enemy.gd"

const Spell := preload("res://world/elemental_spell.gd")
const IceFocus := preload("res://world/ice_focus.gd")
const StormMark := preload("res://world/storm_mark.gd")
const NAMES := ["闪电哥布林","火女法师","冰女法师"]
const FAMILIES := ["storm_goblin","fire_sorceress","ice_sorceress"]
enum Formation { SINGLE, THUNDER_RING, FIRE_FAN, ICE_PINCER }
const RING_AXES := Vector2(82,50)
const PINCER_REACH := 96.0
signal spell_prepared(spell: Spell)
signal spell_released(kind: int)
signal ice_focus_changed(at: Vector2, caption: String)

var element := 0
var casts := 0
var next_spell := Spell.Kind.LIGHTNING
var pending: Array[Spell] = []
var cast_tell := ""
var counter_with_firewall := false
var ice_focus: IceFocus
var missed_volleys := 0
var volley_hit := false

func _pursue(offset: Vector2, delta: float) -> bool:
	if absf(offset.x) > 2: face = 1 if offset.x > 0 else -1
	if pace <= 0 and offset.length() < 320 and _can_wind_up():
		prepare_cast()
		return false
	var from_hero := -face
	var goal := prey.global_position + Vector2(from_hero*205,32 if casts%2 else -32)
	_walk(goal.clamp(bounds.position,bounds.end),delta)
	return true

func prepare_cast() -> void:
	if dead or telegraph > 0 or opening_left > 0: return
	var focus := prey.global_position
	var travel := prey.get_real_velocity()
	var to_boss := global_position-focus
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var grow_focus := false
	var relay := false
	var formation := Formation.SINGLE
	cast_tell = ""
	match element:
		1:
			next_spell = Spell.Kind.FIREBALL if casts%2 == 0 else Spell.Kind.FIREWALL
			if counter_with_firewall:
				counter_with_firewall = false
				next_spell = Spell.Kind.FIREWALL
				cast_tell = "地火反制"
			elif prey.is_guarding_from(global_position.x) or Combat.blocked(covers,global_position,focus) or to_boss.length()<75:
				next_spell = Spell.Kind.FIREWALL
			elif absf(travel.y)>60:
				next_spell = Spell.Kind.FIREWALL
				focus = _lead_point(travel*0.38,covers)
				cast_tell = "火墙截路"
			elif casts%4 == 2 and to_boss.length() >= 145:
				formation = Formation.FIRE_FAN
				next_spell = Spell.Kind.FIREBALL
				cast_tell = "三岔焰弹"
		2:
			next_spell = Spell.Kind.ICE_DROP if casts%2 == 0 else Spell.Kind.ICE_SPIKES
			if is_instance_valid(ice_focus) and ice_focus.hp>0 and ice_focus.pulses.is_empty() and ice_focus.global_position.distance_to(focus)<=255:
				next_spell = Spell.Kind.ICE_SPIKES
				relay = true
				cast_tell = "冰晶连刺"
			elif prey.elevation>20:
				next_spell = Spell.Kind.ICE_DROP
				var airtime: float = (prey.lift_speed+sqrt(prey.lift_speed**2+2*prey.gravity*prey.elevation))/prey.gravity
				focus = _lead_point(travel*minf(0.5,airtime),covers)
				cast_tell = "坠冰封落点"
			elif travel.dot(to_boss.normalized())>135 and to_boss.length()<230:
				next_spell = Spell.Kind.ICE_SPIKES
				focus = _lead_point(travel*0.34,covers)
				cast_tell = "冰刺拦截"
			elif hp*2<=max_hp and casts%3==0 and to_boss.length()>=140 and not is_instance_valid(ice_focus):
				var midpoint := global_position.lerp(focus,0.54)
				if _can_grow_focus(midpoint):
					focus = midpoint
					next_spell = Spell.Kind.ICE_SPIKES
					grow_focus = true
					cast_tell = "凝结冰晶"
			elif casts%4 == 2 and not is_instance_valid(ice_focus) and focus.x-PINCER_REACH >= bounds.position.x and focus.x+PINCER_REACH <= bounds.end.x:
				formation = Formation.ICE_PINCER
				next_spell = Spell.Kind.ICE_SPIKES
				cast_tell = "霜牙合围"
		_:
			next_spell = Spell.Kind.LIGHTNING
			var ring_distance := (to_boss/RING_AXES).length()
			if casts%3 == 1 and missed_volleys < 2 and ring_distance >= 0.55 and ring_distance <= 1.35:
				formation = Formation.THUNDER_RING
				cast_tell = "护身雷环"
	next_heavy = false
	var tracking := next_spell == Spell.Kind.LIGHTNING and missed_volleys>=2
	var double_lightning := next_spell == Spell.Kind.LIGHTNING and hp*2 <= max_hp and not tracking and formation == Formation.SINGLE
	swing_clip = &"heavy" if formation != Formation.SINGLE or double_lightning or tracking or next_spell in [Spell.Kind.FIREWALL,Spell.Kind.ICE_SPIKES] else &"cast"
	swing_contact = motion.contact_phase(swing_clip)
	counter()
	if formation != Formation.SINGLE:
		_mark_formation(formation,focus)
	elif tracking:
		cast_tell = "追踪引雷"
		missed_volleys = 0
		_mark(focus,StormMark.TRACK_DELAY,true)
	elif relay:
		var start := ice_focus.global_position
		var direction := start.direction_to(focus)
		if direction.is_zero_approx(): direction = global_position.direction_to(start)
		var step := direction*maxf(38,start.distance_to(focus)/3.0)
		for i in range(1,4):
			var at := (start+step*i).clamp(bounds.position,bounds.end)
			if not pending.is_empty() and pending.back().global_position.distance_to(at)<20: break
			var spell := _mark(at,(i-1)*0.31)
			spell.relay_order = i
			ice_focus.pulses.append(spell)
		ice_focus.pulses.back().tree_exiting.connect(ice_focus.melt)
		ice_focus_changed.emit(start,"击碎冰晶可断连刺")
	else:
		var spell := _mark(focus)
		if grow_focus: spell.spikes_formed.connect(_grow_focus.bind(spell),CONNECT_ONE_SHOT)
	if double_lightning:
		var radius: Vector2 = Spell.RADII[Spell.Kind.LIGHTNING]
		var lead := (travel/radius).normalized()*radius*2.2
		if travel.length()<50:
			lead = Vector2(68 if focus.x<bounds.get_center().x else -68,12)
		# Choose a distinct second footprint even when the visible route ends at a wall.
		for offset: Vector2 in [lead,-lead,Vector2(0,48),Vector2(0,-48)]:
			var second := _lead_point(offset,covers)
			if ((second-focus)/radius).length()<1.45: continue
			_mark(second,0.42)
			cast_tell = "二连落雷"
			break
	casts += 1
	if next_spell==Spell.Kind.LIGHTNING and not tracking:
		volley_hit = false
		for spell in pending:
			spell.lightning_finished.connect(_lightning_finished.bind(casts,spell==pending.back()))
	pace = 1.85 if hp*2 <= max_hp else 2.45

func _mark_formation(formation: Formation, focus: Vector2) -> void:
	match formation:
		Formation.THUNDER_RING:
			# Leave the centre safe. Clamping edge bolts would change the shape.
			for i in 8:
				var at := global_position+Vector2.from_angle(TAU*i/8.0)*RING_AXES
				if bounds.has_point(at):
					_mark(at)
		Formation.FIRE_FAN:
			var muzzle := global_position+Vector2(face*24,0)
			var aim_line := focus-muzzle
			for angle: float in [-18.0,18.0]:
				_mark(muzzle+aim_line.rotated(deg_to_rad(angle)))
			_mark(focus,0.34)
		Formation.ICE_PINCER:
			for sign_x: float in [-1.0,1.0]:
				_mark(focus+Vector2(sign_x*PINCER_REACH,0)).relay_order = 1
			_mark(focus,0.52).relay_order = 2

func _lightning_finished(hit_hero: bool, volley: int, last_bolt: bool) -> void:
	if volley!=casts or dead: return
	volley_hit = volley_hit or hit_hero
	if last_bolt: missed_volleys = 0 if volley_hit else missed_volleys+1

func _lead_point(motion_vector: Vector2, covers: Array) -> Vector2:
	var start := prey.global_position
	var step := motion_vector.limit_length(78.0)
	var fraction := 1.0
	for cover in covers:
		if cover.hp<=0 or cover.is_queued_for_deletion(): continue
		fraction = minf(fraction,_cover_entry(cover,get_parent().to_local(start),step))
	return (start+step*fraction).clamp(bounds.position,bounds.end)

func _can_grow_focus(at: Vector2) -> bool:
	var margin := IceFocus.HALF+Vector2(18,13)
	var area := Rect2(at-margin,margin*2)
	if not bounds.encloses(area) or area.has_point(prey.global_position): return false
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		if area.has_point(mob.global_position+Vector2(mob.pull_x,0)): return false
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if cover.hp>0 and area.intersects(Rect2(cover.global_position-cover.HALF,cover.HALF*2)): return false
	return true

func _grow_focus(spell: Spell) -> void:
	if dead or Journey.changing or is_instance_valid(ice_focus) or not _can_grow_focus(spell.global_position): return
	ice_focus = IceFocus.new()
	ice_focus.position = get_parent().to_local(spell.global_position)
	get_parent().add_child(ice_focus)
	fallen.connect(ice_focus.melt,CONNECT_ONE_SHOT)
	ice_focus.broken.connect(_shatter_focus)
	spell.queue_free()

func _shatter_focus() -> void:
	var interrupted := false
	for pulse in ice_focus.pulses:
		if not is_instance_valid(pulse) or pulse.is_queued_for_deletion(): continue
		if not pulse.spent and pulse.frame <= Spell.LAST_HIT[pulse.kind]: interrupted = true
		pulse.queue_free()
	if interrupted and not dead:
		if not pending.is_empty() and pending[0] in ice_focus.pulses: _cancel_telegraph()
		recovery_left = 0
		expose_opening()
	ice_focus_changed.emit(ice_focus.global_position,"连刺中断 · 破绽" if interrupted else "冰晶击碎")
	ice_focus = null

func _mark(at: Vector2, delay := 0.0, tracking := false) -> Spell:
	var spell: Spell = StormMark.new() if tracking else Spell.new()
	spell.kind = next_spell
	spell.target = prey
	spell.shooter = self
	spell.launch_x = global_position.x
	spell.wait_left = delay
	spell.position = global_position + Vector2(face*24,0) if next_spell == Spell.Kind.FIREBALL else at
	spell.direction = spell.position.direction_to(at)
	if spell.direction.is_zero_approx(): spell.direction = Vector2(face,0)
	get_parent().add_child(spell)
	pending.append(spell)
	spell_prepared.emit(spell)
	return spell

func release_spell() -> void:
	for i in range(pending.size()-1,-1,-1):
		if not is_instance_valid(pending[i]) or pending[i].is_queued_for_deletion(): pending.remove_at(i)
	if pending.is_empty(): return
	var channeling := is_instance_valid(ice_focus) and pending[0] in ice_focus.pulses
	var guiding_thunder := pending[0] is StormMark
	if guiding_thunder:
		recovery_left = StormMark.TRACK_DELAY+Spell.FIRST_HIT[Spell.Kind.LIGHTNING]/Spell.FPS+0.12
		recovery_duration = recovery_left
	elif next_spell == Spell.Kind.FIREBALL:
		# Hold the casting pose long enough for a mid-range parry to reach its source.
		recovery_left = 0.82
		recovery_duration = recovery_left
	elif channeling:
		recovery_left = pending.back().wait_left+(Spell.LAST_HIT[Spell.Kind.ICE_SPIKES]+1)/Spell.FPS
		recovery_duration = recovery_left
	for spell in pending:
		spell.launched = true
	pending.clear()
	spell_released.emit(next_spell)

func struck_by_own_fireball() -> void:
	_cancel_telegraph()
	expose_opening()
	counter_with_firewall = true

func _cancel_telegraph() -> void:
	for spell in pending:
		if is_instance_valid(spell): spell.queue_free()
	pending.clear()
	super._cancel_telegraph()

func tell_text() -> String:
	if telegraph > 0: return cast_tell if not cast_tell.is_empty() else Spell.TITLES[next_spell]
	return super.tell_text()

func tell_color() -> Color:
	if telegraph > 0: return Spell.COLORS[next_spell]
	return super.tell_color()

