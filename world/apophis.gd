extends "res://world/relic_boss.gd"

signal form_revealed(portrait: Texture2D)
signal unsealing_started
signal skeletons_called(count: int)

enum Form { SEALED, RETURNING, AWAKENING, UNBOUND }
const SECOND_CLIPS := preload("res://art/journey/motions/apophis_unbound/actions.tres")
const PORTRAIT := preload("res://art/journey/motions/apophis_unbound/portrait.png")
const RECALL_TIME := 1.55
const AWAKEN_TIME := 2.25
const REVEAL_LIFT := 70.0
const FX := preload("res://effects/apophis_fx.gd")
const GROWTH := 1.22
var form := Form.SEALED
var transition_time := 0.0
var recall_from := Vector2.ZERO
var falling_blades: Array[Sprite2D] = []
var sealed_scale := Vector2.ONE
enum Rite { RING, CROSS, QUAKE, RAIN, GATE }
const RITE_NAMES := ["噬魂剑环 · 进圈或远离","十字剑痕 · 避开交线","葬魂震地 · 起跳","血瞳追剑 · 移出落点","万刃封门 · 穿过空隙"]
const RITE_COLORS := [Color("#e371cf"),Color("#e371cf"),Color("#ff8a6e"),Color("#ff5288"),Color("#bca0ff")]
const CAST_TIMES := [0.60,0.65,0.90,0.62,0.86]
var rite := Rite.QUAKE
var remaining_rites: Array[int] = []
var first_rite := true
var rain_strike := 0
var special_rest := 0.0
const LEGION_THRESHOLDS := [0.75,0.35]
var legion_wave := 0
var calling_dead := false

func _exit_tree() -> void:
	_clear_blades()

func _clear_blades() -> void:
	for blade in falling_blades:
		if is_instance_valid(blade):
			blade.get_parent().hide()
			blade.get_parent().queue_free()
	falling_blades.clear()

func _add_blade(at: Vector2, height: float) -> void:
	var anchor := Node2D.new()
	get_parent().add_child(anchor)
	anchor.global_position = signature.to_global(at)
	falling_blades.append(FX.summoned_blade(anchor,PORTRAIT,height))

func _advance_blades() -> void:
	if falling_blades.is_empty(): return
	if not signature.visible or dead:
		_clear_blades()
		return
	for blade in falling_blades:
		FX.pose_blade(blade,signature.progress,signature.landing)

func _transitioning() -> bool:
	return form == Form.RETURNING or form == Form.AWAKENING

func _damage(amount: int) -> void:
	if _transitioning(): return
	if form != Form.SEALED or amount < hp:
		super._damage(amount)
		return
	form = Form.RETURNING
	hp = 0
	health_changed.emit(hp)
	_cancel_telegraph()
	signature.hide()
	release_pull()
	airborne = false
	breaking_fall = false
	air_hits = 0
	air_speed = 0
	air_elevation = 0
	pull_x = 0
	knockback_speed = 0
	rush_left = 0
	shockwave = 0
	hurt_left = 0
	hit_grace = 0
	opening_left = 0
	recovery_left = 0
	bleed_left = 0
	flash = 0
	wobble = 0
	art.modulate = Color.WHITE
	art.position = Vector2.ZERO
	art.z_index += 1
	art.rotation = 0
	_bleed_mat.set_shader_parameter("strength",0.0)
	sealed_scale = art.scale
	recall_from = position
	motion.clips = SECOND_CLIPS
	motion.pose(&"recall",0)
	FX.wave(self,Vector2.ZERO,Vector2(86,32),0.46)

func receive_weapon_hit(damage: int, direction: int, launch: float, source_x: float, grip := false) -> bool:
	if _transitioning(): return false
	return super.receive_weapon_hit(damage,direction,launch,source_x,grip)

func receive_hit(damage: int, direction: int, launch := 0.0, bleed := true) -> void:
	if not _transitioning(): super.receive_hit(damage,direction,launch,bleed)

func expose_opening() -> void:
	if not _transitioning(): super.expose_opening()

func _physics_process(delta: float) -> void:
	if not _transitioning():
		if form == Form.UNBOUND and not Journey.changing:
			special_rest = maxf(0,special_rest-delta)
		super._physics_process(delta)
		_advance_blades()
		return
	if Journey.changing: return
	var previous := transition_time
	transition_time += delta
	# The walkable floor and the room backdrop share their horizontal midpoint.
	var center := bounds.get_center()
	if form == Form.RETURNING:
		var phase := minf(transition_time/RECALL_TIME,1)
		position = recall_from.lerp(center,smoothstep(0.10,0.96,phase))
		art.position.y = -REVEAL_LIFT*smoothstep(0.0,0.92,phase)-16*sin(PI*phase)
		motion.pose(&"recall",phase)
		if phase > 0.16 and phase < 0.90 and floori(transition_time/0.13)>floori(previous/0.13):
			FX.afterimage(self,art)
		if phase >= 1:
			form = Form.AWAKENING
			unsealing_started.emit()
			transition_time = 0
			motion.pose(&"awaken",0)
			var hilt := art.position+Vector2.UP*float(get_meta("hit_height"))*0.53
			FX.eclipse(self,hilt,1.55)
			FX.wave(self,hilt,Vector2(98,68),0.82,true)
		return
	position = center
	var t := minf(transition_time/AWAKEN_TIME,1)
	var reveal := smoothstep(0.12,0.82,t)
	art.position.y = -REVEAL_LIFT*(1.0-smoothstep(0.74,1,t))-7*sin(PI*reveal)
	art.scale = sealed_scale*(lerpf(1,GROWTH,reveal)+0.06*sin(PI*smoothstep(0.56,0.88,t)))
	motion.pose(&"awaken",reveal)
	if previous < AWAKEN_TIME*0.57 and t >= 0.57:
		FX.wave(self,art.position+Vector2.UP*float(get_meta("hit_height"))*0.53,Vector2(110,81),0.55)
	if previous < AWAKEN_TIME*0.84 and t >= 0.84:
		FX.wave(self,Vector2.ZERO,Vector2(150,53),0.54)
	if t < 1: return
	form = Form.UNBOUND
	art.z_index -= 1
	title = "魔剑阿波菲斯 · 解封"
	set_meta("hit_height",float(get_meta("hit_height"))*GROWTH)
	set_meta("hit_radius",float(get_meta("hit_radius"))*GROWTH)
	motion.resting_texture = PORTRAIT
	motion.resting_offset = Vector2(0,-PORTRAIT.get_height()*0.5)
	motion.pose(&"idle",0)
	max_hp = maxi(1,roundi(max_hp*0.70))
	hp = max_hp
	next_heavy = true
	pace = 0.75
	form_revealed.emit(PORTRAIT)
	health_changed.emit(hp)

func _pursue(offset: Vector2, delta: float) -> bool:
	if form == Form.UNBOUND and rain_strike == 0 and legion_wave < LEGION_THRESHOLDS.size() and hp <= max_hp * LEGION_THRESHOLDS[legion_wave] and pace <= 0 and _can_wind_up():
		calling_dead = true
		next_heavy = true
		swing_clip = &"heavy"
		swing_contact = motion.contact_phase(swing_clip)
		pace = 2.7
		counter()
		return false
	if form == Form.UNBOUND and rain_strike > 0:
		if prey.action in [&"down",&"hurt",&"defeat"]:
			rain_strike = 0
		elif _can_wind_up():
			next_heavy = true
			swing_clip = &"heavy"
			swing_contact = motion.contact_phase(swing_clip)
			counter()
			return false
		else:
			return false
	if form == Form.UNBOUND and special_rest <= 0 and pace <= 0:
		next_heavy = true
	return super._pursue(offset,delta)

func _choose_rite() -> void:
	if remaining_rites.is_empty():
		remaining_rites.assign(Rite.values())
		remaining_rites.shuffle()
		if first_rite:
			first_rite = false
			remaining_rites.erase(Rite.QUAKE)
			remaining_rites.push_back(Rite.QUAKE)
		elif remaining_rites.back() == rite:
			remaining_rites.reverse()
	rite = remaining_rites.pop_back()

func windup_time() -> float:
	if calling_dead: return 1.05
	return CAST_TIMES[rite] if form == Form.UNBOUND and next_heavy else super.windup_time()

func _prepare_signature() -> void:
	_clear_blades()
	if form != Form.UNBOUND:
		super._prepare_signature()
		return
	if calling_dead:
		signature.prepare(Pattern.Kind.RELIC,global_position,face,false,Color("#ba77ff"))
		FX.wave(self,Vector2.ZERO,Vector2(98,35),windup_time(),true)
		return
	if rain_strike == 0: _choose_rite()
	var at: Vector2 = prey.global_position
	if rite == Rite.RING: at = global_position.move_toward(at,95)
	signature.prepare(Pattern.Kind.RELIC,at,face,false,RITE_COLORS[rite])
	signature.impact_override = Pattern.IMPACTS[Pattern.Kind.BELL if rite == Rite.QUAKE else Pattern.Kind.STAR]
	match rite:
		Rite.RING:
			signature.zones.append(signature._ellipse(Vector2.ZERO,Vector2(150,64)))
			signature.hollow = signature._ellipse(Vector2.ZERO,Vector2(62,27))
		Rite.CROSS:
			for depth: float in [-58,58]:
				var extent := Vector2(152,depth)
				signature.zones.append(signature._beam(-extent,extent,12))
		Rite.QUAKE:
			signature.zones.append(signature._ellipse(Vector2.ZERO,Vector2(245,102)))
		Rite.RAIN:
			rain_strike += 1
			_add_blade(Vector2.ZERO,164.0)
			signature.zones.append(signature._ellipse(Vector2.ZERO,Vector2(56,30)))
		Rite.GATE:
			# The opening always lies toward the room interior, even against a wall.
			var gap_y := 42.0 if prey.position.y <= bounds.get_center().y else -42.0
			for edges: Vector2 in [Vector2(-160,gap_y-21),Vector2(gap_y+21,160)]:
				var mid := (edges.x+edges.y)*0.5
				signature.zones.append(signature._beam(Vector2(-208,mid),Vector2(208,mid),(edges.y-edges.x)*0.5))
				var floor_at := signature.to_local(get_parent().to_global(bounds.position))
				var left := maxf(-208,floor_at.x)
				var right := minf(208,floor_at.x+bounds.size.x)
				var top := maxf(edges.x,floor_at.y)
				var bottom := minf(edges.y,floor_at.y+bounds.size.y)
				if bottom <= top or right <= left: continue
				var columns := maxi(1,roundi((right-left)/120.0))
				for i in columns:
					_add_blade(Vector2(lerpf(left,right,(i+0.5)/columns),(top+bottom)*0.5),118.0)

func release_rite() -> void:
	if form != Form.UNBOUND:
		super.release_rite()
		return
	if calling_dead:
		calling_dead = false
		legion_wave += 1
		skeletons_called.emit(3+legion_wave)
		special_rest = 3.2
		return
	for blade in falling_blades:
		FX.blade_impact(blade.get_parent(),AFTER_IMPACT)
	var hits_before := Journey.hits_taken
	FX.wave(self,art.position+Vector2.UP*float(get_meta("hit_height"))*0.54,Vector2(49,38),0.28)
	if rite != Rite.QUAKE or prey.elevation <= 0:
		_strike_mark()
	match rite:
		Rite.RING:
			FX.wave(signature,Vector2.ZERO,Vector2(150,64),AFTER_IMPACT,false,0.55)
		Rite.QUAKE:
			FX.wave(signature,Vector2.ZERO,Vector2(245,102),AFTER_IMPACT)
		Rite.CROSS, Rite.GATE:
			for strip in signature.zones:
				var a := (strip[0]+strip[3])*0.5
				var b := (strip[1]+strip[2])*0.5
				var radii := Vector2(a.distance_to(b),strip[0].distance_to(strip[3]))*0.5
				FX.wave(signature,(a+b)*0.5,radii,AFTER_IMPACT,false,0.12,(b-a).angle())
		Rite.RAIN:
			FX.wave(signature,Vector2.ZERO,Vector2(56,30),AFTER_IMPACT)
	if rite == Rite.QUAKE:
		FX.ground_fronts(signature, 240.0, Vector2(1.15, 1.25), AFTER_IMPACT)
	if rain_strike >= 3 or Journey.hits_taken != hits_before: rain_strike = 0
	special_rest = 3.6 if hp*2 <= max_hp else 4.8

func _cancel_telegraph() -> void:
	_clear_blades()
	calling_dead = false
	rain_strike = 0
	super._cancel_telegraph()

func _draw_rite_impact() -> void:
	if form != Form.UNBOUND:
		super._draw_rite_impact()
	elif rite == Rite.CROSS and signature.landing and signature.visible:
		for strip in signature.zones:
			signature.draw_line((strip[0]+strip[3])*0.5,(strip[1]+strip[2])*0.5,Color("#ffd3fa",1-signature.progress),4,true)

func tell_text() -> String:
	if calling_dead: return "亡骨集结"
	if form == Form.RETURNING: return "魔剑归位"
	if form == Form.AWAKENING: return "封印解除"
	if form == Form.UNBOUND and next_heavy and telegraph > 0:
		if rite == Rite.RAIN: return "血瞳追剑 %d/3 · 移出落点" % rain_strike
		return RITE_NAMES[rite]
	return super.tell_text()
