extends "res://world/dungeon_cover.gd"

const Spell := preload("res://world/elemental_spell.gd")
const STRENGTH := 24
const LIFETIME := 7.0

var visual: Sprite2D
var time_left := LIFETIME
var pulses: Array[Spell] = []

func _ready() -> void:
	hp = STRENGTH
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	super._ready()
	visual = Spell.sequence(self,Spell.Kind.ICE_SPIKES,16,16,0)
	broken.connect(_burst)

func _physics_process(delta: float) -> void:
	if hp <= 0 or is_queued_for_deletion(): return
	time_left -= delta
	if time_left <= 0 and pulses.is_empty(): melt()
	var glow := Color.WHITE
	if not pulses.is_empty(): glow = Color(0.68,0.91,1,1)
	elif time_left < 1: glow.a = 0.65+0.35*absf(sin(time_left*8))
	visual.modulate = glow
	visual.scale = Vector2.ONE * float(Spell.SCALE[Spell.Kind.ICE_SPIKES])*lerpf(0.66,1.0,clampf((LIFETIME-time_left)/0.18,0,1))

func strike(amount: int, direction := 0) -> void:
	super.strike(amount,direction)
	if hp > 0 and hp < STRENGTH: Spell.PixelFX.grid(visual,Vector2(128,128),6,26,26,0)

func _burst() -> void:
	visual.hide()
	var crystal := Spell.sequence(self,Spell.Kind.ICE_DROP,18,35,38)
	crystal.modulate.a = 0.75

func melt() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or hp <= 0: return
	hp = 0
	if is_in_group("dungeon_cover"): remove_from_group("dungeon_cover")
	set_deferred("collision_layer",0)
	queue_free()

func _draw() -> void:
	# The collision base also draws generic wooden cover; the crystal has its own visual.
	pass
