extends Node2D

const LIGHT := preload("res://art/sfx/blade_contact.wav")
const HEAVY := preload("res://art/sfx/crushing_contact.wav")
const GUARD := preload("res://art/sfx/parry_ring.wav")
const REFLECT_SOUND := preload("res://art/sfx/bolt_reflect.wav")
const SWING_CLIP := preload("res://art/swing.wav")
const HURT := preload("res://art/impact.wav")
const LandingBurst := preload("res://effects/landing_burst.gd")
@onready var player = $Actors/Player
var camera: Camera2D
@onready var contact_audio := AudioStreamPlayer.new()
@onready var blade_audio := AudioStreamPlayer.new()
@onready var thump_audio := AudioStreamPlayer.new()
@onready var accent_audio := AudioStreamPlayer.new()
@onready var enemy_swing_audio := AudioStreamPlayer.new()
@onready var landing_audio := AudioStreamPlayer.new()
var contact_gate := 0.0
enum Impact { NONE, TICK, LIGHT_HIT, HEAVY_HIT }
var _pending_impact := Impact.NONE
var _last_impact := Impact.NONE
var _pending_direction := 1
var _hitstop_left := 0.0
var _shake_left := 0.0
var _shake_total := 0.14
var _shake_strength := 0.0
var _zoom_left := 0.0
var _zoom_total := 0.10
var _zoom_boost := 0.0
var _direction := 1
var _previous_speed := 1.0

func _ready() -> void:
	add_child(contact_audio)
	add_child(blade_audio)
	add_child(thump_audio)
	add_child(accent_audio)
	add_child(enemy_swing_audio)
	landing_audio.stream = preload("res://art/sfx/body_landing.wav")
	landing_audio.volume_db = -3.0
	add_child(landing_audio)
	player.silver_landed.connect(func(at: Vector2, radius: Vector2):
		landing_feedback(at,radius,Color("#a8e0ff")))
	player.defended.connect(func(): _sound(GUARD, -3.5))
	player.grip_repelled.connect(func(at: Vector2):
		FlashFx.spawn(self,5,at,-player.facing,1.65,0.18,Color("#ffcb79"))
		_sound(GUARD,-5.0))
	player.rebound_evaded.connect(func():
		var tint := Color("#c1eee4")
		$Interface/HUD.show_world_number(player.global_position+Vector2(-31,-95),"受身回避",tint)
		FlashFx.spawn(self,5,player.global_position+Vector2(0,-27),player.facing,1.1,0.14,tint))

func _sound(clip: AudioStream, level: float) -> void:
	_play_clip(contact_audio,clip,level)

func _play_clip(channel: AudioStreamPlayer, clip: AudioStream, level: float, pitch_min := 0.94, pitch_max := 1.06) -> void:
	if not player.ha_enabled:
		return
	channel.stream = clip
	channel.volume_db = level
	channel.pitch_scale = randf_range(pitch_min, pitch_max)
	channel.play()

func play_enemy_swing(heavy := false) -> void:
	_play_clip(enemy_swing_audio, SWING_CLIP, -8.5 if heavy else -11.5, 0.74 if heavy else 0.88, 0.84 if heavy else 0.98)

func contact(amount: int, direction: int) -> void:
	var impact := Impact.LIGHT_HIT
	if player.resolving_awaken_tick or amount <= player._damage(8):
		impact = Impact.TICK
	elif amount >= player._damage(19):
		impact = Impact.HEAVY_HIT
	if impact > _pending_impact or (impact == _pending_impact and direction == player.facing):
		_pending_impact = impact
		_pending_direction = direction

func _play_contacts() -> void:
	var impact := _pending_impact
	_pending_impact = Impact.NONE
	if impact == Impact.NONE or (contact_gate > 0 and impact <= _last_impact):
		return
	_last_impact = impact
	contact_gate = 0.042
	var tick := impact == Impact.TICK
	var heavy := impact == Impact.HEAVY_HIT
	if heavy:
		_play_clip(blade_audio, HEAVY, -1.5, 0.88, 1.02)
		_play_clip(thump_audio, HURT, -3.0, 0.76, 0.88)
		_play_clip(accent_audio, GUARD, -11.5, 1.38, 1.54)
	elif tick:
		_play_clip(blade_audio, LIGHT, -8.5, 1.02, 1.16)
	else:
		_play_clip(blade_audio, LIGHT, -3.5, 0.94, 1.08)
		_play_clip(thump_audio, HURT, -7.0, 0.94, 1.08)
	if not tick:
		if _hitstop_left <= 0: _previous_speed = Engine.time_scale
		_hitstop_left = 0.068 if heavy else 0.042
		Engine.time_scale = _previous_speed * (0.04 if heavy else 0.07)
	shake(7.2 if heavy else (1.5 if tick else 3.8), 0.15 if heavy else 0.095, _pending_direction)
	zoom_kick(0.038 if heavy else (0.006 if tick else 0.018), 0.11 if heavy else 0.075)

func hurt_feedback(heavy: bool) -> void:
	_sound(HURT, -2.5 if heavy else -5.0)
	shake(6.5 if heavy else 3.8)
	zoom_kick(0.024 if heavy else 0.012, 0.11)

func landing_feedback(at: Vector2, radius := LandingBurst.RADIUS, tint := LandingBurst.GOLD) -> void:
	var dust := LandingBurst.new()
	dust.radius = radius
	dust.tint = tint
	add_child(dust)
	dust.global_position = at
	dust.z_index = -1
	if player.ha_enabled and not landing_audio.playing: landing_audio.play()
	shake(4.0,0.13)
	zoom_kick(0.018, 0.09)

func try_parry(attacker: Node2D) -> bool:
	if not player.try_timed_guard(attacker.global_position.x,attacker): return false
	attacker.parried()
	_sound(REFLECT_SOUND,-3.0)
	zoom_kick(0.035, 0.12)
	FlashFx.spawn(self,5,player.position+Vector2(player.facing*18,-46),player.facing,1.45,0.18,Color("#b7f6ff"))
	$Interface/HUD.show_world_number(player.global_position+Vector2(-30,-98),"精准招架",Color("#b7f6ff"))
	return true

func zoom_kick(boost := 0.02, duration := 0.10) -> void:
	if camera == null:
		return
	var current_boost := _zoom_boost * (_zoom_left / maxf(_zoom_total, 0.001)) if _zoom_left > 0.0 else 0.0
	if current_boost > boost:
		return
	_zoom_boost = boost
	_zoom_total = maxf(duration, 0.01)
	_zoom_left = _zoom_total

func shake(strength := 5.0, duration := 0.14, direction := 0) -> void:
	if _shake_strength * _shake_left / _shake_total > strength: return
	if direction != 0: _direction = direction
	_shake_strength = strength
	_shake_total = duration
	_shake_left = duration

func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.0001)
	contact_gate = maxf(0.0, contact_gate - real_delta)
	if _hitstop_left > 0.0:
		_hitstop_left = maxf(0.0, _hitstop_left - real_delta)
		if _hitstop_left == 0.0:
			Engine.time_scale = _previous_speed
	_play_contacts()
	if _shake_left > 0.0 and camera != null:
		_shake_left = maxf(0.0, _shake_left - real_delta)
		if _shake_left == 0.0:
			camera.offset = Vector2.ZERO
		else:
			var age := _shake_total - _shake_left
			camera.offset = Vector2(_direction * cos(age * 128.0), -0.45 * sin(age * 151.0)) * _shake_strength * _shake_left / _shake_total
	if _zoom_left > 0.0 and camera != null:
		_zoom_left = maxf(0.0, _zoom_left - real_delta)
		if _zoom_left == 0.0:
			camera.zoom = Vector2.ONE
		else:
			var k := _zoom_left / _zoom_total
			camera.zoom = Vector2.ONE * (1.0 + _zoom_boost * k)

func _exit_tree() -> void:
	if _hitstop_left > 0.0:
		Engine.time_scale = _previous_speed
