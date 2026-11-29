extends "res://effects/combat_feedback.gd"

@onready var dummy = $Actors/Dummy
@onready var hud = $Interface/HUD

func _ready() -> void:
	camera = $ShakeCamera
	super._ready()
	dummy.art.add_child(preload("res://effects/enemy_armor_outline.gd").new())
	dummy.struck.connect(_on_struck)
	dummy.driven_landing.connect(landing_feedback)
	dummy.technique_hit.connect(hud.show_technique)
	dummy.counter_swing.connect(_on_counter)
	dummy.draw.connect(func():
		if dummy.telegraph>0 and dummy.telegraph<=player.PARRY_WINDOW and not dummy.next_heavy:
			var side := 1 if player.position.x>=dummy.position.x else -1
			dummy.draw_parry_glint(dummy.art.position+Vector2(side*39,-70)))
	dummy.opening_exploited.connect(func(): hud.show_world_number(dummy.global_position+Vector2(-35,-136),"弱点击破",Color("#ffe299")))
	player.defended.connect(func(): hud.show_world_number(player.global_position + Vector2(-15,-122),"格挡",Color("#abd6e4")))
	# 出血跳伤：只飘红字（不计连击、不顿帧——5 跳顿帧会很难受）
	dummy.bleed_tick.connect(func(damage: int):
		hud.show_world_number(dummy.to_global(Vector2(dummy.pull_x-15,-dummy.air_elevation-122)), "-%d" % damage, Color("#e26a5c")))

func _on_struck(amount: int) -> void:
	hud.record_hit(amount, dummy.to_global(Vector2(dummy.pull_x,-dummy.air_elevation)),dummy.strike_flags)
	contact(amount, dummy.sway_dir)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not hud.help_open:
		Journey.return_from_expedition()
	elif event.is_action_pressed("counter") and not event.is_echo():
		dummy.counter()

func _on_counter(heavy: bool) -> void:
	var dir := 1 if player.position.x >= dummy.position.x else -1
	EnemyAttackFx.spawn_melee_slash(self, dummy.global_position + Vector2(0.0, -54.0), dir, 126.0, Color("#ffb066"), heavy)
	var offset: Vector2 = player.position - dummy.position
	if absf(offset.x) <= 131 and absf(offset.y) <= 31:
		if not heavy and try_parry(dummy): return
		if player.take_hit(dummy.position.x, heavy, Callable(), true, true):
			hurt_feedback(heavy)
			hud.show_world_number(player.global_position + Vector2(-15,-112), "击倒" if player.action == &"down" else "受击",Color("#f3ae9b"))
	else:
		hud.show_world_number(dummy.global_position + Vector2(-25,-143),"挥空",Color("#c7c6c3"))
