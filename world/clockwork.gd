extends "res://world/enemy.gd"

const WIND_TIME := 1.25
const SPRING := Color("#ffd477")
var summoner: Node2D
var wound := true
var winding_left := 0.0
var repair_rest := 3.0
@onready var indicator := Node2D.new()

func _ready() -> void:
	super._ready()
	indicator.z_index = 12
	add_child(indicator)
	indicator.draw.connect(_draw_spring)
	fallen.connect(indicator.hide)

func _can_reach_motor() -> bool:
	if not is_instance_valid(summoner) or summoner.dead or summoner.pull_active or summoner.airborne: return false
	var offset := summoner.global_position-global_position
	if (offset/Vector2(145,60)).length_squared()>1: return false
	return not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,summoner.global_position)

func _disconnect_motor() -> void:
	if is_instance_valid(summoner) and summoner.repair_unit==self:
		summoner.repair_unit = null
		summoner.repair_rest = 3.0
	winding_left = 0
	repair_rest = 3.0
	indicator.queue_redraw()

func _cancel_telegraph() -> void:
	if winding_left>0: _disconnect_motor()
	super._cancel_telegraph()

func _pursue(offset: Vector2, delta: float) -> bool:
	if winding_left>0: return false
	if wound and repair_rest<=0 and not Journey.changing and _can_reach_motor() and summoner.hp<summoner.max_hp and summoner.repair_rest<=0 and not is_instance_valid(summoner.repair_unit):
		if summoner.opening_left<=0 and summoner.call_left<=0 and summoner.telegraph<=0 and summoner.shockwave<=0 and not has_super_armor():
			summoner.repair_unit = self
			winding_left = WIND_TIME
			face = 1 if summoner.position.x>position.x else -1
			indicator.queue_redraw()
			return false
	return super._pursue(offset,delta)

func _physics_process(delta: float) -> void:
	repair_rest = maxf(0,repair_rest-delta)
	if winding_left>0:
		if dead or airborne or pull_active or Journey.changing or not _can_reach_motor() or summoner.repair_unit!=self:
			_disconnect_motor()
		else:
			winding_left = maxf(0,winding_left-delta)
			if winding_left<=0:
				wound = false
				var amount := mini(summoner.max_hp-summoner.hp,ceili(summoner.max_hp*0.05))
				summoner.hp += amount
				summoner.health_changed.emit(summoner.hp)
				summoner.motor_repaired.emit(amount)
				_disconnect_motor()
	super._physics_process(delta)
	if wound: indicator.queue_redraw()

func jam_motor(body: Node2D) -> bool:
	if not wound or body!=summoner or not is_instance_valid(summoner) or summoner.dead: return false
	wound = false
	_disconnect_motor()
	summoner.stall_motor()
	return true

func tell_text() -> String:
	return "回充 · 攻击打断" if winding_left>0 else super.tell_text()

func _draw_spring() -> void:
	if dead or not wound: return
	var at := Vector2(pull_x,-air_elevation-42)
	indicator.draw_circle(at,5,Color("#503214"))
	indicator.draw_arc(at,4,0,TAU,12,SPRING,2,true)
	if winding_left<=0 or not is_instance_valid(summoner): return
	var motor := to_local(summoner.global_position)+Vector2(0,-66)
	indicator.draw_line(at,motor,Color("#321b1dd9"),4,true)
	indicator.draw_dashed_line(at,motor,SPRING,2,6,true)
	var progress := 1-winding_left/WIND_TIME
	indicator.draw_circle(at.lerp(motor,progress),4,Color("#fff4ce"))
	indicator.draw_arc(motor,13,0,TAU,32,Color("#321b1dd9"),4,true)
	indicator.draw_arc(motor,13,-PI/2,-PI/2+TAU*progress,32,SPRING,2,true)
