extends "res://world/enemy.gd"

signal hook_contact
signal wheel_caught(at: Vector2)
enum Chain { STOWED, THROWING, REELING, RETURNING, SNAGGED }
const Sluice := preload("res://world/sluice.gd")
const WHEEL_HALF := Vector2(10,12)
const SNAG_TIME := 1.05
const REACH := 246.0
const HOOK_SPEED := 530.0
const PULL_LIMIT := 86.0
const STEEL := Color("#b6d5db")
const BRASS := Color("#f4c680")
const CAST_SOUND := preload("res://art/sfx/chain_cast.wav")
const CATCH_SOUND := preload("res://art/sfx/chain_catch.wav")
var chain := Chain.STOWED
var tip := Vector2.ZERO
var pull_left := 0.0
var last_wheel: Sluice
var avoiding_wheel := false
var gear := Node2D.new()
var chain_audio := AudioStreamPlayer2D.new()

func _ready() -> void:
	super._ready()
	add_child(gear)
	add_child(chain_audio)
	gear.draw.connect(_draw_chain)
	counter_swing.connect(_throw)
	fallen.connect(gear.hide)

func _pursue(offset: Vector2, delta: float) -> bool:
	if chain != Chain.STOWED: return false
	if absf(offset.x) < 76:
		return super._pursue(offset,delta)
	face = 1 if offset.x >= 0 else -1
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	if Combat.blocked(covers,position,prey.position):
		_walk(prey.position,delta)
		return true
	if pace <= 0 and absf(offset.x) <= REACH and absf(offset.y) <= 14 and _can_wind_up():
		if is_instance_valid(last_wheel) and last_wheel.ready_to_turn() and _first_fixture(global_position,Vector2(face*REACH,0),covers).obstacle == last_wheel:
			avoiding_wheel = true
			_walk(prey.position+Vector2(-face*52,0),delta,1.2)
			return true
		swing_clip = &"cast"
		swing_contact = motion.contact_phase(swing_clip)
		counter()
		pace = 3.15
		return false
	_walk(prey.position+Vector2(-face*132,0),delta)
	return true

func _throw(_heavy: bool) -> void:
	if swing_clip != &"cast": return
	chain = Chain.THROWING
	tip = global_position
	regroup_side = 0
	_sound_chain(CAST_SOUND,-12.0)

func _sound_chain(clip: AudioStream, level: float) -> void:
	if prey.ha_enabled:
		chain_audio.stream = clip
		chain_audio.volume_db = level
		chain_audio.play()

func latch() -> void:
	chain = Chain.REELING
	pull_left = PULL_LIMIT
	tip = prey.global_position
	prey.recoil = 0.0
	_sound_chain(CATCH_SOUND,-9.0)

func _stagger(launch: float) -> void:
	chain = Chain.STOWED
	super._stagger(launch)

func pull_toward(offset_x: float) -> void:
	if has_super_armor(): return
	chain = Chain.STOWED
	_cancel_telegraph()
	super.pull_toward(offset_x)

func receive_cart_hit(amount: int,direction: int) -> void:
	chain = Chain.STOWED
	super.receive_cart_hit(amount,direction)

func _first_fixture(start: Vector2,ray: Vector2,covers: Array) -> Dictionary:
	var nearest := INF
	var obstacle: Node2D
	for cover in covers:
		var entry := Bolt.footprint_entry(start,ray,cover.global_position,cover.HALF)
		if entry < nearest:
			nearest = entry
			obstacle = cover
	for gate in get_tree().get_nodes_in_group("sluice_wheels"):
		if not gate.ready_to_turn(): continue
		var entry := Bolt.footprint_entry(start,ray,gate.wheel_feet(),WHEEL_HALF)
		if entry < nearest and not Combat.blocked(covers,start+ray*entry,gate.wheel_feet()):
			obstacle = gate
			nearest = entry
	return {"obstacle":obstacle,"entry":nearest}

func _fly_hook(delta: float) -> void:
	var end := global_position+Vector2(face*REACH,0)
	var step := tip.move_toward(end,HOOK_SPEED*delta)-tip
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var fixture := _first_fixture(tip,step,covers)
	var hero_entry := Bolt.footprint_entry(tip,step,prey.global_position,Vector2(15,15))
	if hero_entry < fixture.entry:
		tip += step*hero_entry
		chain = Chain.RETURNING
		if not Combat.blocked(covers,tip,prey.global_position): hook_contact.emit()
	elif fixture.obstacle is Sluice:
		last_wheel = fixture.obstacle
		tip = last_wheel.wheel_feet()
		chain = Chain.SNAGGED
		opening_left = SNAG_TIME
		last_wheel.turn_wheel()
		_sound_chain(CATCH_SOUND,-9)
		wheel_caught.emit(tip)
	elif fixture.obstacle:
		tip += step*float(fixture.entry)
		chain = Chain.RETURNING
		_sound_chain(CATCH_SOUND,-15)
	else:
		tip += step
		if tip.is_equal_approx(end): chain = Chain.RETURNING

func _advance_chain(delta: float) -> void:
	match chain:
		Chain.THROWING:
			_fly_hook(delta)
		Chain.SNAGGED:
			if opening_left <= 0: chain = Chain.RETURNING
		Chain.REELING:
			var gap := prey.global_position.distance_to(global_position)
			var step := minf(340*delta,minf(pull_left,maxf(0,gap-47)))
			var motion_step := prey.global_position.direction_to(global_position)*step
			var collision := prey.move_and_collide(motion_step) if step > 0 else null
			prey.position = prey.position.clamp(bounds.position,bounds.end)
			tip = prey.global_position
			pull_left -= step
			if step == 0 or collision or pull_left <= 0:
				chain = Chain.RETURNING
		Chain.RETURNING:
			tip = tip.move_toward(global_position,780*delta)
			if tip == global_position:
				chain = Chain.STOWED
				recovery_left = 0.45
				recovery_duration = recovery_left

func _physics_process(delta: float) -> void:
	avoiding_wheel = false
	var was_out := chain != Chain.STOWED
	super._physics_process(delta)
	if dead or not is_instance_valid(prey) or Journey.changing or pull_active or airborne:
		chain = Chain.STOWED
	elif was_out:
		_advance_chain(delta)
	if chain != Chain.STOWED:
		motion.pose(&"cast",swing_contact if chain == Chain.THROWING else lerpf(swing_contact,1.0,0.55))
	gear.queue_redraw()

func _draw_chain() -> void:
	if dead: return
	var hand := art.position + Vector2(face*16,-38)
	var spool := art.position + Vector2(-face*14,-30)
	gear.draw_texture_rect(preload("res://art/field_props/spool.webp"),Rect2(spool-Vector2(10,9),Vector2(20,18)),false)
	var belt := PackedVector2Array([spool+Vector2(0,4),spool+Vector2(face*12,7),hand])
	gear.draw_polyline(belt,Color("#393641"),3,true)
	var head := hand + Vector2(face*6,2)
	if chain != Chain.STOWED:
		head = to_local(tip)+Vector2(0,-16 if chain == Chain.SNAGGED else -38)
		if chain == Chain.SNAGGED: gear.draw_arc(head,12,0,TAU,24,BRASS,2,true)
		gear.draw_line(hand,head,Color("#28313c"),5,true)
		gear.draw_dashed_line(hand,head,STEEL,2,6,true)
	gear.draw_set_transform(head,0,Vector2(face*1.2,1.2))
	gear.draw_texture_rect(preload("res://art/field_props/hook.webp"),Rect2(-8,-13,23,18),false)

func tell_text() -> String:
	if chain == Chain.SNAGGED: return "钩链卡住"
	if avoiding_wheel: return "收钩逼近"
	return "甩钩" if telegraph > 0 and swing_clip == &"cast" else super.tell_text()

func tell_color() -> Color:
	return BRASS

func _draw() -> void:
	super._draw()
	if dead: return
	var winding := telegraph > 0 and swing_clip == &"cast"
	if winding:
		var end := Vector2(face*REACH,0)
		var fixture := _first_fixture(global_position,end,get_tree().get_nodes_in_group("dungeon_cover"))
		end *= minf(fixture.entry,1.0)
		draw_line(Vector2.ZERO,end,Color("#d8a55f55"),9)
		draw_dashed_line(Vector2.ZERO,end,BRASS,2,9,true)
		if fixture.obstacle is Sluice:
			var hub := to_local(fixture.obstacle.wheel_feet())+Vector2(0,-16)
			draw_arc(hub,14,0,TAU,28,Color("#263537"),4,true)
			draw_arc(hub,14,0,TAU,28,BRASS,2,true)
