extends "res://world/enemy.gd"

signal alarm_sounded
signal alarm_stopped
signal alarm_started
const Gong := preload("res://world/watch_gong.gd")
enum Call { WAITING, RUNNING, RAISING, SPENT }
var call_state := Call.WAITING
var gong: Gong
var gear := Node2D.new()

func _ready() -> void:
	super._ready()
	add_child(gear)
	gear.draw.connect(_draw_mallet)
	counter_swing.connect(_ring)
	fallen.connect(gear.hide)
	fallen.connect(silence)
	if is_instance_valid(gong): gong.broken.connect(silence)

func alert() -> void:
	if call_state != Call.WAITING or dead or not is_instance_valid(gong) or gong.hp <= 0: return
	call_state = Call.RUNNING
	gong.alert = true
	gong.queue_redraw()
	alarm_started.emit()

func silence() -> void:
	var active := call_state in [Call.RUNNING,Call.RAISING]
	var raised := call_state == Call.RAISING
	call_state = Call.SPENT
	if raised: super._cancel_telegraph()
	if is_instance_valid(gong):
		gong.alert = false
		gong.queue_redraw()
	if active: alarm_stopped.emit()

func _pursue(offset: Vector2, delta: float) -> bool:
	if call_state != Call.RUNNING: return super._pursue(offset,delta)
	var side := 1 if position.x >= gong.position.x else -1
	var stand := gong.position+Vector2(side*40,0)
	face = -side
	if position.distance_to(stand) > 9:
		_walk(stand,delta,1.42)
		return true
	if _can_wind_up():
		call_state = Call.RAISING
		swing_clip = &"cast"
		swing_contact = motion.contact_phase(swing_clip)
		counter()
	return false

func _ring(_heavy: bool) -> void:
	if call_state != Call.RAISING: return
	call_state = Call.SPENT
	gong.alert = false
	gong.rang = true
	gong.queue_redraw()
	pace = 1.5
	alarm_sounded.emit()

func _cancel_telegraph() -> void:
	if call_state == Call.RAISING: silence()
	else: super._cancel_telegraph()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	if call_state == Call.RAISING: silence()
	super.pull_toward(offset_x)

func tell_text() -> String:
	if call_state == Call.RAISING: return "鸣锣 · 可打断"
	if call_state == Call.RUNNING: return "奔向警锣"
	return super.tell_text()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	gear.position = art.position+Vector2(face*18,-37)
	gear.scale.x = face
	gear.rotation = face*(-1.1 if call_state == Call.RAISING else -0.2)

func _draw_mallet() -> void:
	gear.draw_texture_rect(preload("res://art/field_props/mallet.webp"),Rect2(-7,-21,30,32),false)
