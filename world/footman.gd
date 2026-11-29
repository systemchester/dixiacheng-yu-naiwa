extends "res://world/enemy.gd"

const SupplyJar := preload("res://world/supply_jar.gd")
var supply: SupplyJar
var supply_swing := false
var seeking_supply := false
var lit_keg: PowderKeg
var fuse_evasion: Evasion

func flee_lit_keg(keg: PowderKeg) -> void:
	lit_keg = keg
	fuse_evasion = Evasion.new()

func _cancel_telegraph() -> void:
	super._cancel_telegraph()
	supply_swing = false
	seeking_supply = false

func ordinary_swing() -> bool:
	return not supply_swing and not is_instance_valid(marked_attack) and super.ordinary_swing()

func _can_break_jar(from: Vector2, facing: int) -> bool:
	if not is_instance_valid(supply) or supply.state!=SupplyJar.State.SEALED: return false
	var gap := supply.global_position-from
	if gap.x*facing<0 or absf(gap.x)>70 or absf(gap.y)>14: return false
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	covers.erase(supply)
	return not Combat.blocked(covers,from,supply.global_position)

func release_supply_swing() -> void:
	if _can_break_jar(global_position,face): supply.strike(1,face)
	supply_swing = false
	regroup_side = 0

func _seek_supply(delta: float) -> bool:
	seeking_supply = false
	if not is_instance_valid(supply) or supply.state==SupplyJar.State.EMPTY or hp*2>max_hp: return false
	var gap := supply.global_position-global_position
	if gap.length()>195: return false
	face = 1 if gap.x>=0 else -1
	seeking_supply = true
	if supply.state==SupplyJar.State.OPEN:
		if gap.length_squared()>12: _walk(supply.global_position,delta,1.15)
		supply.take_draught(self)
	elif _can_break_jar(global_position,face):
		if pace<=0 and _can_wind_up():
			supply_swing = true
			swing_clip = &"attack"
			swing_contact = motion.contact_phase(swing_clip)
			counter()
			pace = 1.5
	else:
		for side in [face,-face]:
			var spot := supply.global_position-Vector2(side*43,0)
			if bounds.has_point(spot) and _can_break_jar(spot,side):
				_walk(spot,delta,1.15)
				return true
		seeking_supply = false
		return false
	return true

# Only a blow that actually met the front guard teaches this fighter to circle.
func met_guard() -> void:
	var side: int = -prey.facing
	if pincer_rest > 0 or not _side_has_space(side,56): return
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally != self and not ally.pincer_path.is_empty() and ally.flank_side == side: return
	var finish := prey.position + Vector2(side*56,0)
	pincer_path = _crossing_path(finish,get_tree().get_nodes_in_group("dungeon_cover"))
	if pincer_path.is_empty(): return
	pincer_path.append(finish)
	pincer_anchor = prey.position
	flank_side = side
	pincer_rest = 5.5

func _pursue(offset: Vector2, delta: float) -> bool:
	if is_instance_valid(lit_keg) and lit_keg.hp>0:
		var refuge := fuse_evasion.destination(get_tree(),position,bounds,0.15)
		if refuge.is_finite():
			pincer_path.clear()
			regroup_side = 0
			face = 1 if offset.x>=0 else -1
			_walk(refuge,delta,1.35)
			return true
	if _seek_supply(delta):
		pincer_path.clear()
		return true
	if _avoid_wave_ring(delta) or _avoid_blood_jet(offset,delta): return true
	if not pincer_path.is_empty():
		if prey.position.distance_to(pincer_anchor)>42 or pincer_rest<2.0:
			pincer_path.clear()
		else:
			face = 1 if offset.x>0 else -1
			while not pincer_path.is_empty() and position.distance_to(pincer_path[0])<5:
				pincer_path.remove_at(0)
			if not pincer_path.is_empty():
				_walk(pincer_path[0],delta,1.18)
				return true
		regroup_side = 0
	if pace <= 0 and tactic_rest <= 0 and _try_throw_stone(offset): return false
	return super._pursue(offset,delta)

func _avoid_wave_ring(delta: float) -> bool:
	if prey.action != &"wave_grab" or not prey._wave_holds_target(): return false
	var victim: Node2D = prey.wave_victim
	var center := victim.global_position + Vector2(victim.pull_x,0)
	var radial := (global_position-center)/Combat.WAVE_RADIUS
	if radial.length_squared()>1.6: return false
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,center,global_position): return false
	if radial.is_zero_approx(): radial = Vector2.DOWN if position.y<bounds.get_center().y else Vector2.UP
	face = 1 if center.x>global_position.x else -1
	var direction := radial.normalized()
	for escape in [direction, direction.orthogonal(), -direction.orthogonal()]:
		var site: Vector2 = center + escape*Combat.WAVE_RADIUS*1.20
		if not bounds.has_point(get_parent().to_local(site)) or Combat.blocked(covers,global_position,site,5): continue
		if radial.length_squared()<1.35:
			_walk(get_parent().to_local(site),delta,1.25)
		return true
	return false

func _avoid_blood_jet(offset: Vector2, delta: float) -> bool:
	if prey.action!=&"soul_hand" or prey.blood_charges==0 or not is_instance_valid(prey.absorb_target): return false
	var ahead: float = -offset.x*prey.facing
	var reach: float = Combat.SOUL_BURST_REACH+Combat.BLOOD_REACH_PER_CHARGE*prey.blood_charges
	var depth := float(get_meta("hit_depth",27.0))
	if ahead<0 or ahead>reach+float(get_meta("hit_radius",22.0)) or absf(offset.y)>depth+16: return false
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,prey.position,position): return false
	var side := -signf(offset.y)
	if is_zero_approx(side): side = 1.0 if position.y<bounds.get_center().y else -1.0
	for direction: float in [side,-side]:
		var spot := Vector2(position.x,prey.position.y+direction*(depth+13))
		if not bounds.has_point(spot) or Combat.blocked(covers,position,spot,6): continue
		face = -prey.facing
		if absf(position.y-spot.y)>2: _walk(spot,delta,1.25)
		return true
	return false

func _try_throw_stone(offset: Vector2) -> bool:
	var distance := absf(offset.x)
	if distance < 132 or distance > 340 or absf(offset.y) > 100: return false
	var landing := prey.global_position
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var retreating: bool = prey.action in [&"dodge",&"backstep_cut"] and prey.elevation > 4 and absf(prey.get_real_velocity().x)>60
	if retreating:
		# Follow the visible motion for a short lead. The marker stays where it was set.
		var step := Vector2(clampf(prey.get_real_velocity().x*0.18,-78,78),0)
		var fraction := 1.0
		for cover in covers:
			fraction = minf(fraction,Bolt.footprint_entry(landing,step,cover.global_position,cover.HALF+Vector2(12,5)))
		landing += step*fraction
	elif prey.sprinting or prey.action == &"jump":
		landing += (prey.velocity*0.26).limit_length(52)
	landing = landing.clamp(bounds.position,bounds.end)
	var low_cover := false
	for cover in covers:
		if not cover.blocks_segment(global_position,landing): continue
		# A thrown stone clears a low wooden fence, but not a pillar or a landing inside it.
		if cover.get_script() != FixedCover or not cover.barricade or Rect2(cover.global_position-cover.HALF,cover.HALF*2).grow(8).has_point(landing): return false
		low_cover = true
	var ally_engaged := false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == self: continue
		var gap: Vector2 = ally.global_position-landing
		if (gap/Vector2(48,27)).length_squared() <= 1: return false
		if gap.length() < 110: ally_engaged = true
	if not (low_cover or ally_engaged or distance >= 205 or retreating or prey.sprinting or prey.action == &"jump"): return false
	return _prepare_mark(MarkedAttack.Kind.STONE,landing)

func tell_text() -> String:
	if is_instance_valid(lit_keg) and lit_keg.hp>0 and fuse_evasion.refuge.is_finite() and hurt_left<=0: return "避开引信"
	if supply_swing: return "砸罐"
	if seeking_supply and is_instance_valid(supply) and supply.state!=SupplyJar.State.EMPTY: return "抢补给"
	if not dead and not pincer_path.is_empty(): return "绕后"
	return super.tell_text()
