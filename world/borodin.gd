extends "res://world/boss_enemy.gd"

signal hammer_landed(at: Vector2)
signal guards_called
signal hammer_raised
signal spin_contact(source_x: float)

enum Spin { OFF, WINDUP, SWEEP }
const SPIN_WINDUP := 0.85
const SPIN_TURN := 0.9
const SPIN_REVOLUTIONS := 3
const SPIN_REACH_PER_HEIGHT := Vector2(1.15,0.25)
const SPIN_SHEET := preload("res://art/pixelfx/draw_slash.png")
const PixelFX := preload("res://effects/pixel_fx.gd")
const SPIN_SHADER := preload("res://effects/royal_spin.gdshader")
# Hammer face centers measured in the 1338 × 632 spin cells, relative to the foot pivot.
const SPIN_HEAD := [
	Vector2(-550,-309), Vector2(-592,-308), Vector2(-539,-309), Vector2(-454,-309),
	Vector2(-267,-309), Vector2(-38,-309), Vector2(220,-309), Vector2(315,-309),
	Vector2(374,-309), Vector2(314,-309), Vector2(243,-309), Vector2(149,-309),
	Vector2(45,-309), Vector2(-160,-309), Vector2(-260,-309), Vector2(-409,-309),
	Vector2(-500,-309),
]
const SPIN_ARC_SIZE := Vector2(475, 82)
var spin_radius := Vector2.ZERO
var spin_trails: Array[Sprite2D] = []
var spin_material := ShaderMaterial.new()
var spin_phase := Spin.OFF
var spin_elapsed := 0.0
var spin_heading := 0.0
var last_spin_hit := -1
var spin_after_slams := 2

# Distance from the planted foot to the hammer face on the contact frame.
const HAMMER_CONTACT_X := 375.0
var slams := 0
var summons := 0

func _ready() -> void:
	super._ready()
	attack_rate = 0.67
	spin_radius = SPIN_REACH_PER_HEIGHT * float(get_meta("hit_height"))
	spin_material.shader = SPIN_SHADER
	for layer in 2:
		var trail := PixelFX.tile(art,SPIN_SHEET,Rect2(0,416*layer,208,104),Vector2(104,66))
		trail.material = spin_material
		trail.show_behind_parent = layer == 0
		trail.hide()
		spin_trails.append(trail)

func _pursue(offset: Vector2, delta: float) -> bool:
	if spin_phase != Spin.OFF: return false
	face = 1 if offset.x >= 0 else -1
	if pace > 0:
		var goal := prey.position + Vector2(-face*104,0)
		if position.distance_to(goal) < 18: return false
		_walk(goal,delta)
		return true
	next_heavy = not ((summons == 0 and slams >= 1) or (summons == 1 and slams >= 2 and hp*2 <= max_hp))
	if next_heavy and slams >= spin_after_slams:
		spin_after_slams = slams + 2
		spin_phase = Spin.WINDUP
		spin_elapsed = 0.0
		spin_heading = offset.angle()
		last_spin_hit = -1
		signature.prepare(Pattern.Kind.RELIC,global_position,face,false,Color("#efa154"))
		signature.zones.append(signature._ellipse(Vector2.ZERO,spin_radius))
		return false
	swing_clip = &"heavy" if next_heavy else &"summon"
	swing_contact = motion.contact_phase(swing_clip)
	pace = 2.05
	counter()
	if next_heavy: hammer_raised.emit()
	return false

func _prepare_signature() -> void:
	signature.prepare(Pattern.Kind.RELIC,global_position,face,false,Color("#e7b775"))

func release_command(heavy: bool) -> void:
	if dead or not is_instance_valid(prey) or prey.action == &"defeat": return
	if heavy:
		slams += 1
		hammer_landed.emit(global_position+Vector2(face*HAMMER_CONTACT_X*art.scale.x,0))
	else:
		summons += 1
		guards_called.emit()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if spin_phase == Spin.OFF: return
	if dead or Journey.changing or not is_instance_valid(prey) or prey.action == &"defeat" or airborne or pull_active:
		_end_spin()
		return
	spin_elapsed += delta
	if spin_phase == Spin.WINDUP:
		if spin_elapsed < SPIN_WINDUP:
			signature.show()
			signature.advance(spin_elapsed / SPIN_WINDUP,false)
			motion.pose(&"heavy",0.20 * spin_elapsed / SPIN_WINDUP)
			return
		spin_phase = Spin.SWEEP
		spin_elapsed -= SPIN_WINDUP
		for trail in spin_trails:
			trail.show()
	if spin_elapsed >= SPIN_TURN * SPIN_REVOLUTIONS:
		_end_spin()
		return
	var offset := prey.global_position - global_position
	if offset.length_squared() > 1.0:
		spin_heading = rotate_toward(spin_heading,offset.angle(),1.55 * delta)
	_walk(position + Vector2.from_angle(spin_heading)*90.0,delta,1.95)
	signature.global_position = global_position
	signature.show()
	signature.advance(0.10,false)
	var phase := fmod(spin_elapsed,SPIN_TURN)/SPIN_TURN
	motion.pose(&"spin",phase)
	_pose_spin_trails(phase)
	spin_material.set_shader_parameter("turn",phase)
	var time_left := SPIN_TURN * SPIN_REVOLUTIONS - spin_elapsed
	spin_material.set_shader_parameter("strength",smoothstep(0.0,0.07,spin_elapsed)*smoothstep(0.0,0.14,time_left))
	var turn := floori(spin_elapsed / SPIN_TURN)
	if turn != floori((spin_elapsed-delta)/SPIN_TURN) and prey.ha_enabled:
		$SpinWhoosh.play()
	# 第一帧锤头在面朝的一侧，随后扫过身前、另一侧和背后。
	var radial: Vector2 = (prey.global_position-global_position)/spin_radius
	var hammer := Vector2(face*cos(TAU*phase),sin(TAU*phase))
	var in_arc := radial.length_squared()<0.09 or hammer.dot(radial.normalized())>0.68
	if last_spin_hit != turn and in_arc and radial.length_squared()<=1.0:
		if not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,prey.global_position):
			last_spin_hit = turn
			spin_contact.emit(global_position.x)

func _pose_spin_trails(phase: float) -> void:
	var index := mini(floori(phase * SPIN_HEAD.size()), SPIN_HEAD.size() - 1)
	var head: Vector2 = SPIN_HEAD[index] * Vector2(-face, 1)
	var angle := TAU * phase
	var x := 76.0 * cos(angle)
	# Match the projected ellipse in royal_spin.gdshader at the end of its bright stroke.
	var tip := Vector2(x, 19.0 * sin(angle) - 0.12 * x)
	var stretch := SPIN_ARC_SIZE / Vector2(76,19) * Vector2(face,1)
	for trail in spin_trails:
		trail.scale = stretch
		trail.position = head - tip * stretch
	spin_trails[1].show_behind_parent = index >= 11 and index <= 14

func _end_spin() -> void:
	spin_phase = Spin.OFF
	for trail in spin_trails: trail.hide()
	$SpinWhoosh.stop()
	pace = maxf(pace,1.1)
	signature.hide()

func _cancel_telegraph() -> void:
	if spin_phase != Spin.OFF: _end_spin()
	super._cancel_telegraph()

func tell_text() -> String:
	if spin_phase == Spin.WINDUP: return "旋风锤 · 拉开距离"
	if spin_phase == Spin.SWEEP: return "旋风追击"
	if telegraph > 0: return "王锤震地 · 起跳" if next_heavy else "王令 · 近卫列阵"
	return super.tell_text()
