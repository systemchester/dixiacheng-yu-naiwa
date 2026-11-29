extends "res://world/anvil_wave.gd"

const PixelFX := preload("res://effects/pixel_fx.gd")

const SWING := preload("res://art/pixelfx/earth_swing.png")
const FRONT := preload("res://art/pixelfx/earth_front.png")
const FRONT_CELL := Vector2(120,68)
const DISTANCE := 350.0
var mark_on_hit := false

static func spawn_swing(parent: Node2D, side: int) -> void:
	var slash := Sprite2D.new()
	slash.texture = SWING
	slash.hframes = 6
	slash.vframes = 4
	slash.centered = false
	slash.offset = Vector2(-44,-92)
	slash.position = Vector2(70 * side, -42)
	slash.scale = Vector2(1.40 * side, 1.35)
	slash.frame = 1
	slash.z_index = 15
	slash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(slash)
	var playback := slash.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	PixelFX.grid(slash, SWING.get_size() / Vector2(6,4), 6, 1, 13, 13.0 / 0.18)
	playback.tween_property(slash, "position", Vector2(48 * side, 27), 0.11).set_trans(Tween.TRANS_SINE)
	playback.tween_property(slash, "modulate:a", 0.0, 0.07)
	playback.tween_callback(slash.queue_free)

func _ready() -> void:
	remaining = DISTANCE
	travel_speed = 405.0
	add_to_group("earth_waves")
	PixelFX.grid(self,FRONT_CELL,6,0,23,24.0*travel_speed/DISTANCE)
	add_to_group("dodgeable_waves")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _hit_body(mob: Node2D, source_x: float) -> void:
	if mob.receive_weapon_hit(weapon_damage,facing,0.0,source_x):
		if mob.has_method("knock_back"): mob.knock_back(facing)
		if mark_on_hit: AwakenMarkFx.apply(mob)

func threatens(feet: Vector2) -> bool:
	var ahead := (feet.x-global_position.x)*facing
	if ahead < 0 or ahead > minf(remaining+12,travel_speed*0.42) or absf(feet.y-global_position.y)>DEPTH: return false
	var end := Vector2(feet.x,global_position.y)
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if cover.hp>0 and cover.blocks_segment(global_position,end,0): return false
	for guard in get_tree().get_nodes_in_group("shield_bearers"):
		if guard.can_screen(global_position,facing,ahead) and absf(guard.global_position.y-global_position.y)<=DEPTH and (feet.x-guard.global_position.x)*facing>0: return false
	return true

func _draw() -> void:
	var travel := DISTANCE-remaining
	var source := Rect2(Vector2.ZERO,FRONT_CELL)
	var reveal := smoothstep(12.0,55.0,travel)
	draw_set_transform(Vector2.ZERO,0,Vector2(facing*1.65,1.9))
	draw_texture_rect_region(FRONT,Rect2(Vector2(-96,-53),FRONT_CELL),source,Color(1,1,1,reveal*smoothstep(0.0,24.0,remaining)))
