extends "res://_selftest/journey_route.gd"

const Combat := preload("res://actors/combat.gd")
const Bolt := preload("res://world/spell_bolt.gd")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_tactics_%d.cfg" % OS.get_process_id())
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var field = current_scene
	var player = field.player
	var mobs := get_nodes_in_group("fighter_targets")
	for mob in mobs:
		mob.set_physics_process(false)
	var fence = get_nodes_in_group("dungeon_cover")[0]
	var pillar = get_nodes_in_group("dungeon_cover")[1]
	var center: Vector2 = fence.position
	var charger = mobs[3]
	var rogue = mobs[1]
	rogue.position = Vector2(840,330)  # Keep the pillar test clear of allied bodies.
	var caster = mobs[2]
	var start := center - Vector2(65,0)
	var end := center + Vector2(65,0)
	player.position = start
	charger.position = end
	var old_hp: int = charger.hp
	Combat.strike(self,start,1,150,0,12)
	_expect(fence.hp == 18 and charger.hp == old_hp,"栅栏承受刀击并护住后方怪物")
	var bolt := Bolt.new()
	bolt.target = player
	bolt.position = center - Vector2(28,0)
	field.get_node("Actors").add_child(bolt)
	bolt._physics_process(0.04)
	_expect(bolt.is_queued_for_deletion() and fence.hp == 11,"飞弹碰到栅栏消失")
	charger.position = pillar.position-Vector2(39,0)
	charger.rush_left = charger.RUSH_TIME
	charger.aim = Vector2.RIGHT
	charger._rush(0.1)
	_expect(charger.rush_left == 0 and charger.position.x < pillar.position.x,"石柱截停冲锋")
	player.position = Vector2(420,400)
	charger.position = Vector2(318,400)
	charger.aim = Vector2.RIGHT
	charger.rush_hit = false
	charger.rush_left = charger.RUSH_TIME
	var hp_before: int = route.hp
	for i in 12:
		charger._rush(1.0/60.0)
	_expect(charger.rush_hit and route.hp < hp_before,"冲锋经过玩家时命中")
	charger.rush_hit = false
	charger.position = Vector2(318,400)
	charger.rush_left = charger.RUSH_TIME
	player.position.y = 435
	for i in 23:
		charger._rush(1.0/60.0)
	_expect(not charger.rush_hit,"离开预警路线可躲过冲锋")
	caster.position = Vector2(540,430)
	player.position = Vector2(500,430)
	var before: float = caster.position.x
	caster.pace = 1
	caster._physics_process(0.1)
	_expect(caster.position.x > before,"咒师被贴身后拉开距离")
	rogue.position = Vector2(570,417)
	player.facing = 1
	rogue.pace = 1
	rogue._physics_process(0.1)
	_expect(rogue.flank_side == -1 and rogue.position.y < 417,"伏击手向侧面走位")
	Combat.strike(self,start,1,150,0,12)
	_expect(field.broken_cover.has(Vector2i(0,0)) and not fence.is_in_group("dungeon_cover"),"击碎木栅后立即开路")
	mobs[0].position = end
	Combat.strike(self,start,1,150,0,20)
	await process_frame
	await process_frame
	_expect(field.blade_audio.stream == field.HEAVY,"实际重击触发重击音色")
	await create_timer(0.2,true,false,true).timeout
	player.ha_enabled = true
	player.defended.emit()
	_expect(field.contact_audio.stream == field.GUARD,"格挡使用独立声音")
	var boss_room: int = route.DUNGEONS[0].boss_room
	route.room = boss_room
	field._room()
	var boss = get_nodes_in_group("fighter_targets").back()
	boss.hp = floori(boss.max_hp/2.0)
	boss.next_heavy = true
	player.position = boss.position + Vector2(-110,24)
	boss.counter()
	var locked: Vector2 = boss.quake_center
	player.position += Vector2(60,-42)
	_expect(locked != boss.position and locked == boss.quake_center,"首领半血远震在预警时锁定落点")
	print("[TACTICS] failures=%d" % failures)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path):
		DirAccess.remove_absolute(route.records_path)
	quit(1 if failures else 0)
