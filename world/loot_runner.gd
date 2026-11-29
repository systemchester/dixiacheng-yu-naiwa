extends "res://world/enemy.gd"

signal purse_dropped(at: Vector2, bonus: int)
const Drop := preload("res://world/gold_drop.gd")
const BONUS := 5
const SEARCH_DISTANCE := 165.0
const GOLD := Color("#ffe19c")
var loot: Array[Drop] = []
var purse: Drop
var refuge := Vector2.ZERO
var escape_left := 0.0
var spent := false
var searching := false
var satchel := Node2D.new()

func _ready() -> void:
	super._ready()
	add_child(satchel)
	satchel.draw.connect(_draw_bag)
	fallen.connect(func():
		_release(0)
		satchel.hide())

func _nearest_drop() -> Drop:
	var nearest: Drop
	var distance := SEARCH_DISTANCE
	for coin in loot:
		if coin.carried or coin.hoard or coin.age < Drop.LAND_TIME or coin.is_queued_for_deletion(): continue
		if prey.elevation<=12 and coin.can_pick_up(prey.global_position): continue
		var gap := coin.position-position
		if gap.length()>=distance: continue
		if prey.elevation<50 and is_finite(Bolt.footprint_entry(position,gap,prey.position,Vector2(32,19))): continue
		nearest = coin
		distance = gap.length()
	return nearest

func _hiding_place() -> Vector2:
	var best := Vector2.INF
	var cost := INF
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for cover in covers:
		if cover.get_script()!=FixedCover: continue
		var side := 1 if cover.position.x>=prey.position.x else -1
		var spot: Vector2 = cover.position+Vector2(side*(cover.HALF.x+20),0)
		var distance := position.distance_to(spot)
		if distance<52 or distance>220 or distance>=cost or not bounds.grow(-9).has_point(spot): continue
		if not cover.blocks_segment(prey.position,spot) or Combat.blocked(covers,spot,spot+Vector2(0,1),8): continue
		best = spot
		cost = distance
	if best.is_finite(): return best
	var away := 1 if position.x>=prey.position.x else -1
	var depth := 1 if position.y<bounds.get_center().y else -1
	return (position+Vector2(away*145,depth*42)).clamp(bounds.position+Vector2(10,10),bounds.end-Vector2(10,10))

func _pursue(offset: Vector2, delta: float) -> bool:
	searching = false
	if is_instance_valid(purse):
		escape_left -= delta
		if position.distance_to(refuge)<6 or escape_left<=0:
			_release(0)
			return false
		face = 1 if refuge.x>=position.x else -1
		_walk(refuge,delta,1.38)
		return true
	if not spent:
		var coin := _nearest_drop()
		if is_instance_valid(coin):
			searching = true
			face = 1 if coin.position.x>=position.x else -1
			if position.distance_to(coin.position)<=18:
				purse = coin
				coin.lift()
				spent = true
				refuge = _hiding_place()
				escape_left = 2.3
				searching = false
				return false
			_walk(coin.position,delta,1.15)
			return true
	return super._pursue(offset,delta)

func _release(bonus: int) -> void:
	if not is_instance_valid(purse): return
	purse.put_down(position,bonus)
	purse = null
	purse_dropped.emit(position,bonus)

func receive_hit(damage: int, direction: int, launch := 0.0, bleed := true) -> void:
	if damage>0: _release(BONUS)
	super.receive_hit(damage,direction,launch,bleed)

func receive_cart_hit(amount: int, direction: int) -> void:
	if amount>0: _release(BONUS)
	super.receive_cart_hit(amount,direction)

func tell_text() -> String:
	if is_instance_valid(purse): return "携金逃跑"
	if searching and hurt_left<=0 and not airborne and not pull_active: return "抢拾金币"
	return super.tell_text()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead: return
	satchel.position = art.position+Vector2(-face*15,-34)
	satchel.rotation = face*(-0.19+0.10*sin(stride))
	satchel.queue_redraw()

func _draw_bag() -> void:
	var full := is_instance_valid(purse)
	var size := 1.18 if full else 0.83
	satchel.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*size)
	satchel.draw_texture_rect(preload("res://art/field_props/purse.webp"),Rect2(-12,-13,24,28),false)
	if full:
		satchel.draw_line(Vector2(10,-15),Vector2(10,-7),GOLD,2,true)
		satchel.draw_line(Vector2(6,-11),Vector2(14,-11),GOLD,1.5,true)
