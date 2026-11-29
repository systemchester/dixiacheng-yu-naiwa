extends Node2D

signal contact(source_x: float, blockable: bool)
signal spikes_formed
signal lightning_finished(hit_hero: bool)

const PixelFX := preload("res://effects/pixel_fx.gd")
var visual: Sprite2D

enum Kind { LIGHTNING, FIREBALL, FIREWALL, ICE_DROP, ICE_SPIKES }
const TITLES := ["定点落雷","飞火球","烈焰火墙","坠冰","冰晶地刺"]
const SHEETS := [preload("res://art/journey/elemental/lightning.png"),preload("res://art/journey/elemental/fireball.png"),preload("res://art/journey/elemental/firewall.png"),preload("res://art/journey/elemental/ice_drop.png"),preload("res://art/journey/elemental/ice_spikes.png")]
const COLORS := [Color("#88f2ff"),Color("#ffa046"),Color("#ff823d"),Color("#acdfff"),Color("#62d7ff")]
const LAST_FRAME := [19,25,37,35,34]
const FIRST_HIT := [7,3,12,18,8]
const LAST_HIT := [13,25,30,22,26]
const FOOT_Y := [124,64,81,98,100]
const SCALE := [1.45,1.42,1.65,1.30,1.35]
const RADII := [Vector2(35,22),Vector2(22,16),Vector2(77,20),Vector2(57,26),Vector2(58,23)]
const HEIGHT := [175,65,40,170,55]
const FPS := 28.0
const FIREBALL_SPEED := 460.0
const Bolt := preload("res://world/spell_bolt.gd")
const CombatRules := preload("res://actors/combat.gd")

var kind: Kind
var shooter: Node2D
var target: CharacterBody2D
var direction := Vector2.RIGHT
var launch_x := 0.0
var launched := false
var age := 0.0
var spent := false
var hurt_hero := false
var frame := 0
var wait_left := 0.0
var warning_time := 0.0
var relay_order := 0
@onready var warning := Node2D.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	warning_time = shooter.telegraph+wait_left+FIRST_HIT[kind]/FPS
	warning.z_index = 12
	add_child(warning)
	warning.draw.connect(_draw_warning)
	add_to_group("marked_attacks")

func _first_cover(travel: Vector2) -> float:
	var fraction := INF
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if cover.hp>0 and not cover.is_queued_for_deletion():
			fraction = minf(fraction,Bolt.footprint_entry(global_position,travel,cover.global_position,cover.HALF))
	return fraction

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion(): return
	if not is_instance_valid(shooter) or shooter.dead or not is_instance_valid(target) or Journey.changing:
		queue_free()
		return
	if not launched:
		warning.queue_redraw()
		return
	if wait_left > 0:
		wait_left = maxf(0,wait_left-delta)
		warning.queue_redraw()
		return
	if not visual:
		visual = sequence(self,kind,0,LAST_FRAME[kind],FPS)
		if kind == Kind.FIREBALL:
			visual.position = Vector2(0,-41)
			visual.scale.x *= -1 if direction.x < 0 else 1
			visual.rotation = (-direction).angle() if direction.x < 0 else direction.angle()
	age += delta
	var previous_frame := frame
	frame = floori(age*FPS)
	if previous_frame < FIRST_HIT[kind] and frame >= FIRST_HIT[kind] and is_inside_tree() and get_parent() != null:
		EnemyAttackFx.spawn_burst(get_parent(), global_position, RADII[kind], COLORS[kind], 2)
	if frame > LAST_FRAME[kind]:
		if kind == Kind.LIGHTNING: lightning_finished.emit(hurt_hero)
		queue_free()
		return
	var before := global_position
	var hit_cover := false
	if kind == Kind.FIREBALL:
		var travel := direction*FIREBALL_SPEED*delta
		var fraction := _first_cover(travel)
		hit_cover = is_finite(fraction)
		global_position += travel*minf(1.0,fraction)
	var clears_spikes: bool = kind == Kind.ICE_SPIKES and target.elevation > HEIGHT[Kind.ICE_SPIKES]
	if not spent and frame >= FIRST_HIT[kind] and frame <= LAST_HIT[kind] and not clears_spikes:
		var radii: Vector2 = RADII[kind]
		var closest := global_position/radii
		if before != global_position:
			closest = Geometry2D.get_closest_point_to_segment(target.global_position/radii,before/radii,global_position/radii)
		if closest.distance_squared_to(target.global_position/radii) <= 1.0:
			if kind != Kind.FIREBALL or not CombatRules.blocked(get_tree().get_nodes_in_group("dungeon_cover"),before,target.global_position):
				spent = true
				var origin_x := launch_x
				if kind == Kind.FIREBALL and not is_zero_approx(direction.x):
					origin_x = target.global_position.x-signf(direction.x)*22
				contact.emit(origin_x,kind == Kind.FIREBALL)
				if kind == Kind.FIREBALL: queue_free()
	if hit_cover: queue_free()
	if kind == Kind.ICE_SPIKES and previous_frame <= LAST_HIT[kind] and frame > LAST_HIT[kind]:
		spikes_formed.emit()
	if warning.visible:
		warning.visible = kind != Kind.FIREBALL and frame < FIRST_HIT[kind]
		warning.queue_redraw()

func _draw_warning() -> void:
	var ink: Color = COLORS[kind]
	if kind == Kind.FIREBALL:
		var travel: Vector2 = direction*FIREBALL_SPEED*(LAST_FRAME[kind]+1)/FPS
		var end := travel*minf(1.0,_first_cover(travel))
		if end.length_squared()>1:
			warning.draw_line(Vector2.ZERO,end,Color("#351b19ba"),5,true)
			warning.draw_line(Vector2.ZERO,end,Color(ink,0.22),9,true)
			warning.draw_dashed_line(Vector2.ZERO,end,Color(ink,0.94),2.2,9)
			warning.draw_circle(Vector2.ZERO, 6.0, Color(ink, 0.5))
		return
	var remaining: float = (shooter.telegraph if not launched and is_instance_valid(shooter) else 0.0)+wait_left+maxf(0,FIRST_HIT[kind]/FPS-age)
	var progress := clampf(1-remaining/maxf(0.01,warning_time),0,1)
	warning.draw_set_transform(Vector2.ZERO,0,Vector2(1,RADII[kind].y/RADII[kind].x))
	warning.draw_circle(Vector2.ZERO,RADII[kind].x,Color(ink,0.14 + progress * 0.14))
	warning.draw_arc(Vector2.ZERO,RADII[kind].x * (0.25 + 0.75 * progress),0,TAU,40,Color(ink,0.45),1.4,true)
	warning.draw_arc(Vector2.ZERO,RADII[kind].x,0,TAU,48,Color("#241b23"),4.5,true)
	warning.draw_arc(Vector2.ZERO,RADII[kind].x,0,TAU,48,Color(ink,0.78),1.8,true)
	if progress>0: warning.draw_arc(Vector2.ZERO,RADII[kind].x,-PI/2,-PI/2+TAU*progress,48,ink.lightened(0.45),3.4,true)
	if relay_order>0:
		warning.draw_set_transform(Vector2.ZERO)
		for i in relay_order:
			var center := Vector2((i-(relay_order-1)*0.5)*6,0)
			warning.draw_circle(center,3,Color("#172031"))
			warning.draw_circle(center,1.8,Color("#eafaff"))

static func sequence(parent: Node2D, spell_kind: Kind, first: int, last: int, fps: float, loop := false) -> Sprite2D:
	var cell := Vector2(128,128)
	var at := Vector2(first%6,floori(float(first)/6))*cell
	var sprite := PixelFX.tile(parent,SHEETS[spell_kind],Rect2(at,cell),Vector2(64,FOOT_Y[spell_kind]))
	sprite.scale = Vector2.ONE*float(SCALE[spell_kind])
	PixelFX.grid(sprite,cell,6,first,last,fps,loop)
	return sprite

