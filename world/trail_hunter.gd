extends "res://world/enemy.gd"

signal wire_set(wire: Node2D)
const Wire := preload("res://world/hunting_wire.gd")
var placing := false
var target_site := Vector2.ZERO
var next_wire := 0.0
var wire: Wire
var spool := Node2D.new()

func _ready() -> void:
	super._ready()
	add_child(spool)
	spool.draw.connect(_draw_spool)
	counter_swing.connect(_cast)
	fallen.connect(spool.hide)

func _pursue(offset: Vector2, delta: float) -> bool:
	face = 1 if offset.x > 0 else -1
	if is_instance_valid(wire) and not wire.spent:
		# Keep the line between us and the player. Give up the ambush once outflanked.
		if (prey.position.x-wire.position.x)*(position.x-wire.position.x)<0 and absf(prey.position.y-wire.position.y)<Wire.HALF.y+12:
			var hide_at := wire.position+Vector2(-face*76,0)
			if position.distance_to(hide_at) < 5: return false
			_walk(hide_at,delta)
			return true
	elif next_wire <= 0 and pace <= 0 and absf(offset.x) >= 112 and absf(offset.x) <= 290 and absf(offset.y) <= 72 and _can_wind_up():
		var site := position.lerp(prey.position,0.54)
		site.y = clampf(prey.position.y+clampf(prey.velocity.y*0.22,-22,22),bounds.position.y+Wire.HALF.y,bounds.end.y-Wire.HALF.y)
		if _can_place(site):
			target_site = site
			placing = true
			swing_clip = &"cast"
			swing_contact = motion.contact_phase(swing_clip)
			counter()
			next_wire = 4.5
			return false
	return super._pursue(offset,delta)

func _can_place(site: Vector2) -> bool:
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,position,site): return false
	for cover in covers:
		var gap: Vector2 = (cover.position-site).abs()
		if gap.x <= cover.HALF.x+Wire.HALF.x and gap.y <= cover.HALF.y+Wire.HALF.y: return false
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		var gap: Vector2 = (ally.position+Vector2(ally.pull_x,0)-site).abs()
		if gap.x <= Wire.HALF.x+15 and gap.y <= Wire.HALF.y+6: return false
	return true

func _cast(_heavy: bool) -> void:
	if not placing: return
	placing = false
	if not _can_place(target_site): return
	wire = Wire.new()
	wire.position = target_site
	wire.hunter = self
	wire.hero = prey
	get_parent().add_child(wire)
	wire_set.emit(wire)

func _cancel_telegraph() -> void:
	placing = false
	super._cancel_telegraph()

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	if placing: _cancel_telegraph()
	super.pull_toward(offset_x)

func _physics_process(delta: float) -> void:
	next_wire = maxf(0,next_wire-delta)
	super._physics_process(delta)
	spool.position = art.position+Vector2(-face*19,-37)
	spool.rotation = face*0.32

func tell_text() -> String:
	if placing: return "布索 · 可打断"
	return super.tell_text()

func _draw_spool() -> void:
	spool.draw_texture_rect(preload("res://art/field_props/spool.webp"),Rect2(-12,-11,24,30),false)

func _draw() -> void:
	super._draw()
	if not placing or dead: return
	var at := target_site-position
	draw_dashed_line(Vector2(face*17,-38),at-Vector2(0,10),Color("#edcc838c"),1.7,6,true)
	draw_line(at+Vector2.UP*Wire.HALF.y,at+Vector2.DOWN*Wire.HALF.y,Wire.TWINE,2,true)
	for side in [-1,1]:
		var end := at+Vector2(0,side*Wire.HALF.y)
		draw_arc(end,5,0,TAU,16,Wire.TWINE,1.5,true)
