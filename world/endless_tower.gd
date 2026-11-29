extends "res://world/field.gd"

const HALL := preload("res://art/tower/spiral_hall.webp")
const THRONE := preload("res://art/tower/molten_throne.webp")
enum MobSlot { FOOTMAN, SCOUT, CASTER, RUNNER, SHIELD, BOMBER, MENDER, HUNTER }
const STATIONS := [Vector2(419,374),Vector2(616,331),Vector2(709,404),Vector2(535,426),Vector2(809,365),Vector2(640,384)]

func _room(_entrance := Vector2i.LEFT) -> void:
	var floor_number := maxi(1,Journey.tower_floor)
	var boss_floor := Journey.is_tower_boss_floor
	var boss_card := Journey.draw_tower_boss() if boss_floor else {}
	Journey.dungeon = boss_card.dungeon if boss_floor else randi_range(0,Journey.DUNGEONS.size()-1)
	Journey.difficulty = mini(floori((floor_number-1)/5.0),Journey.TIERS.size()-1)
	player.floor_bounds = Rect2(44,308,872,132)
	player.position = Vector2(135,386)
	player.facing = 1
	$Backdrop.texture = THRONE if boss_floor else HALL
	$Backdrop.position = Vector2(480,270)
	$Backdrop.scale = Vector2(960,540)/$Backdrop.texture.get_size()
	hud.stage_name = "无尽之塔 · %d 层" % floor_number
	hud.hp_value = Journey.hp
	var upstairs = _portal(Vector2i.RIGHT,"登上第 %d 层" % (floor_number+1))
	upstairs.guided = true
	_portal(Vector2i.LEFT,"结束挑战")
	var stations := STATIONS.duplicate()
	stations.shuffle()
	var slots := [MobSlot.FOOTMAN,MobSlot.SCOUT,MobSlot.CASTER,MobSlot.RUNNER,MobSlot.SHIELD]
	if floor_number >= 3:
		slots.append_array([MobSlot.BOMBER,MobSlot.MENDER,MobSlot.HUNTER])
		bomber_slots[Journey.room] = MobSlot.BOMBER
		mender_slots[Journey.room] = MobSlot.MENDER
		hunter_slots[Journey.room] = MobSlot.HUNTER
	slots.shuffle()
	var count := mini(4,2+floori((floor_number-1)/5.0)) + randi_range(0,1)
	if boss_floor: count = mini(3,count-1)
	for i in count:
		_scale_for_floor(_spawn(stations[i],slots[i],false))
	if boss_floor:
		var boss
		if boss_card.has("elemental"):
			boss = _spawn_elemental(stations[count],Journey.DUNGEONS[Journey.dungeon])
		else:
			boss = _spawn(stations[count],8,true,boss_card.has("guardian"))
			if boss_card.has("guardian"):
				boss.title = boss_card.guardian
				boss.signature_kind = boss_card.signature
		_scale_for_floor(boss)
		hud.show_boss(boss,hud.boss_portrait)
	_update_gate()

func _scale_for_floor(mob: Node2D) -> void:
	var portrait: Texture2D = mob.motion.clips.get_frame_texture(&"idle",0)
	mob.motion.resting_texture = portrait
	mob.motion.resting_offset = Vector2(0,-0.25*portrait.get_height())
	var extra := maxi(0,Journey.tower_floor-1)
	mob.max_hp += extra*(9 if mob.boss else 2)
	mob.hp = mob.max_hp

func _update_gate() -> void:
	for gate in exits: gate.set_sealed(living>0,player.position)
	if living == 0:
		Journey.clear_tower_floor()
		hud.hp_value = Journey.hp
		hud.objective = ("守门人已败 · 恢复 30 生命" if Journey.is_tower_boss_floor else "本层已清") + "　东门登塔 / 西门结算"
	else:
		hud.objective = "无尽之塔 · 第 %d 层　%s　剩余 %d 只" % [Journey.tower_floor,"守门战" if Journey.is_tower_boss_floor else "试炼",living]

func _enter_gate(gate: Node2D) -> void:
	if living>0 or Journey.changing: return
	var remaining := 0
	for pile in drops:
		if is_instance_valid(pile): remaining += pile.amount
	Journey.collect_gold(remaining)
	drops.clear()
	if gate.way==Vector2i.RIGHT:
		Journey.advance_tower_floor()
	else:
		Journey.finish(true)
