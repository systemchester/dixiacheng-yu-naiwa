extends "res://world/boss_enemy.gd"

signal guard_absorbed(restored: int)
signal guard_reflected(damage: int, source_x: float)

signal chamber_hit(source_x: float)
signal rite_hit(source_x: float, blockable: bool)

const Chamber := preload("res://world/knight_chamber.gd")
var chamber: Chamber
const WIND_RUSH_REACH := 310.0
const RITES := {
	"relic_wind": ["风影突袭 · 侧移",Color("#78dfb5")],
	"relic_guard": ["盾阵反击 · 绕背",Color("#8fc8ed")],
	"relic_frost": ["寒刃劈斩 · 当心追踪冰刺",Color("#85e7ff")],
	"relic_ember": ["焰刃劈斩 · 留意陨石",Color("#ff8750")],
	"relic_light": ["誓剑劈斩 · 勿久视",Color("#ffe798")],
	"apophis": ["血瞳双斩 · 避开剑痕",Color("#e779ca")],
}
var guard_absorbs := false
var guard_duration := 0.0
var guard_remaining := 0.0
var followups := 0
var delay := 0.0
var slash_center := Vector2.ZERO
var veil_cooldown := 0.0
var veil_left := 0.0
var veil_goal := Vector2.ZERO

func _ready() -> void:
	super._ready()
	signature.draw.connect(_draw_rite_impact)
	match species:
		"relic_guard":
			guard_duration = randf_range(1.5,2.0)
			guard_remaining = guard_duration
		"relic_wind":
			speed *= 3.0
			attack_rate = 1.65
			rush_speed = 730.0
			veil_cooldown = randf_range(5.0,8.0)
		"relic_ember": signature.impact_override = Pattern.IMPACTS[Pattern.Kind.FURNACE]
		"relic_light","apophis": signature.impact_override = Pattern.IMPACTS[Pattern.Kind.STAR]
		"relic_frost": signature.impact_override = Pattern.IMPACTS[Pattern.Kind.ROOTS]
	if species in ["relic_wind","relic_frost","relic_ember","relic_light"] and is_instance_valid(prey):
		chamber = Chamber.new()
		add_child(chamber)

func _draw_rite_impact() -> void:
	if not signature.landing or not signature.visible: return
	var t := signature.progress
	if species == "apophis" and not signature.zones.is_empty():
		var strip: PackedVector2Array = signature.zones[0]
		var start := (strip[0]+strip[3])*0.5
		var end := (strip[1]+strip[2])*0.5
		signature.draw_line(start,end,Color("#ffc4ed",1-t),maxf(1,8*(1-t)),true)

func _pursue(offset: Vector2, delta: float) -> bool:
	if veil_left > 0.0:
		_walk(veil_goal,delta)
		return true
	if not next_heavy or pace > 0:
		return super._pursue(offset,delta)
	face = 1 if offset.x >= 0 else -1
	var in_range := absf(offset.x) <= 350 and absf(offset.y) <= 95
	match species:
		"relic_guard","relic_frost","relic_ember","relic_light": in_range = absf(offset.x) <= 137 and absf(offset.y) <= 32
		"relic_wind": in_range = absf(offset.x) <= WIND_RUSH_REACH and absf(offset.y) <= 17
	if not in_range:
		_walk(prey.position + Vector2(-face*72,0),delta)
		return true
	if _can_wind_up():
		swing_clip = &"heavy"
		swing_contact = motion.contact_phase(swing_clip)
		pace = 2.2
		counter()
	return false

func _prepare_signature() -> void:
	# The warning stays fixed when the hero moves. Both slashes share one locked center.
	signature.prepare(Pattern.Kind.RELIC,global_position,face,false,RITES[species][1])
	match species:
		"relic_wind":
			aim = Vector2(face,0)
			art.self_modulate.a = 0.33
			var end_x := clampf(position.x + face * WIND_RUSH_REACH,bounds.position.x,bounds.end.x)
			signature.zones.append(signature._beam(Vector2.ZERO,Vector2(end_x-position.x,0),18))
		"relic_guard","relic_ember","relic_light","relic_frost":
			signature.zones.append(signature._beam(Vector2.ZERO,Vector2(face*147,0),36))
		"apophis":
			slash_center = prey.global_position
			_mark_cut(false)
	signature.queue_redraw()

func _mark_cut(second: bool) -> void:
	signature.global_position = slash_center
	signature.zones.clear()
	var axis := Vector2(168, -60 if second else 60)
	signature.zones.append(signature._beam(-axis,axis,16))
	signature.show()

func release_rite() -> void:
	art.self_modulate.a = 1.0
	match species:
		"relic_wind":
			rush_left = WIND_RUSH_REACH / rush_speed
			rush_hit = false
		"apophis":
			_strike_mark()
			followups = 1
			delay = 0.68
		_:
			_strike_mark()

func _strike_mark() -> void:
	if not signature.contains_point(prey.global_position): return
	rite_hit.emit(global_position.x,species in ["relic_guard","apophis"])

func receive_weapon_hit(damage: int, direction: int, launch: float, source_x: float, grip := false) -> bool:
	if guard_absorbs:
		_absorb_hit(damage,true)
		return false
	if species == "relic_guard" and telegraph > 0 and next_heavy and (source_x-global_position.x)*face >= 0:
		ward_flash = 0.18
		return false
	return super.receive_weapon_hit(damage,direction,launch,source_x,grip)

func _absorb_hit(amount: int, reflect: bool) -> void:
	if dead or amount <= 0: return
	var restored := mini(amount,max_hp-hp)
	if restored > 0:
		hp += restored
		health_changed.emit(hp)
	guard_absorbed.emit(restored)
	if reflect:
		guard_reflected.emit(clampi(ceili(amount * 0.50),2,20),global_position.x)

func receive_hit(damage: int, direction: int, launch := 0.0, bleed := true) -> void:
	if guard_absorbs:
		_absorb_hit(damage,true)
		return
	super.receive_hit(damage,direction,launch,bleed)

func _bleed_hit() -> void:
	if guard_absorbs:
		_absorb_hit(BLEED_DAMAGE,false)
		return
	super._bleed_hit()

func receive_vent_hit(amount: int) -> void:
	if guard_absorbs:
		_absorb_hit(amount,false)
		return
	super.receive_vent_hit(amount)

func _physics_process(delta: float) -> void:
	if species == "relic_wind" and not dead and not Journey.changing and is_instance_valid(prey):
		_update_wind_veil(delta)
	if species == "relic_guard" and not dead and not Journey.changing and is_instance_valid(prey) and prey.action != &"defeat":
		guard_remaining -= delta
		while guard_remaining <= 0.0:
			guard_absorbs = not guard_absorbs
			guard_duration = randf_range(1.5,2.0)
			guard_remaining += guard_duration
	super._physics_process(delta)
	if dead or Journey.changing or not is_instance_valid(prey): return
	if followups == 0: return
	delay -= delta
	if species == "apophis":
		_mark_cut(true)
		signature.advance(1-delay/0.68,false)
	if delay > 0: return
	followups -= 1
	_strike_mark()
	shockwave = AFTER_IMPACT
	signature.land(prey.ha_enabled)

func _cancel_telegraph() -> void:
	followups = 0
	if veil_left > 0.0: _reveal_wind_knight()
	if is_instance_valid(art): art.self_modulate.a = 1
	super._cancel_telegraph()

func _can_wind_up() -> bool:
	return veil_left <= 0.0 and super._can_wind_up()

func _update_wind_veil(delta: float) -> void:
	if veil_left > 0.0:
		if veil_left <= delta or prey.action == &"defeat" or pull_active or airborne:
			_reveal_wind_knight()
		else:
			veil_left -= delta
		return
	veil_cooldown -= delta
	if veil_cooldown > 0.0 or prey.action == &"defeat" or telegraph > 0.0 or rush_left > 0.0 or recovery_left > 0.0 or shockwave > 0.0 or airborne or pull_active or hurt_left > 0.0: return
	var side := -1 if position.x >= prey.position.x else 1
	veil_goal = (prey.position + Vector2(side*145,randf_range(-20,20))).clamp(bounds.position,bounds.end)
	veil_left = randf_range(1.2,1.7)
	art.hide()
	shadow.hide()

func _reveal_wind_knight() -> void:
	veil_left = 0.0
	veil_cooldown = randf_range(5.0,8.0)
	pace = maxf(pace,0.45*attack_rate)
	art.show()
	shadow.show()

func tell_text() -> String:
	if next_heavy and telegraph > 0: return RITES[species][0]
	if followups > 0: return "剑痕折返"
	return super.tell_text()

func tell_color() -> Color:
	if telegraph > 0 or followups > 0: return RITES[species][1]
	return super.tell_color()
