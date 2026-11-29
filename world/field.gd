extends "res://effects/combat_feedback.gd"

signal battle_music_changed
var music_encounter := ""

const CLOCKWORK := preload("res://world/clockwork.tscn")
const Clockwork := preload("res://world/clockwork.gd")
const ElementBoss := preload("res://world/elemental_boss.gd")
const ElementScene := preload("res://world/elemental_boss.tscn")
const ElementSpell := preload("res://world/elemental_spell.gd")
const MarkedAttack := preload("res://world/marked_attack.gd")
const ENEMY = preload("res://world/enemy.tscn")
const ArchiveRoster := preload("res://world/archive_roster.gd")
const AbyssSeal := preload("res://world/abyss_seal.gd")
const AbyssDrop := preload("res://world/abyss_weapon_drop.gd")
const EPIC_DISCONNECT_CHANCE := 0.15
var abyss_room := -1
var abyss_seal: AbyssSeal
var abyss_spot := Vector2.INF
var abyss_hp := AbyssSeal.MAX_HP
var abyss_reward_spawned := false
var abyss_drop: AbyssDrop

const Footman := preload("res://world/footman.gd")
const SupplyJar := preload("res://world/supply_jar.gd")
@export var supply_spots: Dictionary[int,Vector2] = {}
var supply_jar: SupplyJar
var supply_states: Dictionary[int,int] = {}
const AIR_SCOUT := preload("res://world/air_scout.tscn")
const RUNNER := preload("res://world/charge_runner.tscn")
const BOSS := preload("res://world/boss_enemy.tscn")
const Borodin := preload("res://world/borodin.gd")
const ROYAL_GUARD_HEIGHT := 132.0
const STAR_BOSS := preload("res://world/star_boss.tscn")
const StarBoss := preload("res://world/star_boss.gd")
const FENCE_SNAP := preload("res://art/sfx/fence_snap.wav")
const CASTER := preload("res://world/cover_caster.tscn")
const MIRROR := preload("res://world/mirror_adept.tscn")
const SHARD_CALLER := preload("res://world/shard_caller.tscn")
const SHADE := preload("res://world/shade_duelist.tscn")
const HUNTER := preload("res://world/trail_hunter.tscn")
const BRIAR_KEEPER := preload("res://world/briar_keeper.tscn")
const DIVER := preload("res://world/tide_diver.tscn")
const PIKEMAN := preload("res://world/sluice_pikeman.tscn")
const Diver := preload("res://world/tide_diver.gd")
const Grate := preload("res://world/drain_grate.gd")
const Wire := preload("res://world/hunting_wire.gd")
const Shade := preload("res://world/shade_duelist.gd")
const SHIELD_BEARER := preload("res://world/shield_enemy.tscn")
const HOOK_KEEPER := preload("res://world/hook_keeper.tscn")
const Plates := preload("res://world/enemy_plates.gd")
const SMITH := preload("res://world/anvil_smith.tscn")
const Smith := preload("res://world/anvil_smith.gd")
const AnvilWave := preload("res://world/anvil_wave.gd")
const SHIELD_NAMES := ["苔纹盾卫","熔铁盾卫","锈锚盾卫","星纹盾卫","风帆盾卫","珊瑚盾卫","瓷面盾偶","持盾盗掘者","持盾盗掘者"]
const BOLT = preload("res://world/spell_bolt.gd")
const ReturnedFireball := preload("res://world/returned_fireball.gd")
const ReturnedStone := preload("res://world/returned_stone.gd")
const Wisp := preload("res://world/mending_wisp.gd")
const MEND_BELL := preload("res://art/sfx/mending_bell.wav")
const NPC = preload("res://actors/npc_saidoubao.tscn")
const PORTAL = preload("res://world/portal.gd")
const GoldDrop := preload("res://world/gold_drop.gd")
const LOOT_RUNNER := preload("res://world/loot_runner.tscn")
@export var loot_runner_slots: Dictionary[int,int] = {}
const Cover := preload("res://world/dungeon_cover.gd")
const MoonScreen := preload("res://world/moon_screen.gd")
const Gong := preload("res://world/watch_gong.gd")
const Sentry := preload("res://world/gong_sentry.gd")
const SENTRY_SCENE := preload("res://world/gong_sentry.tscn")
const GONG_SOUND := preload("res://art/sfx/boss_bell.wav")
var gong: Gong
const AnsweringBell := preload("res://world/answering_bell.gd")
@export var answering_bell_spots: Dictionary[int,Vector2] = {}
var answering_bell: AnsweringBell
var sentry: Sentry
var sentry_slot := -1
const Keg := preload("res://world/powder_keg.gd")
const MineCart := preload("res://world/mine_cart.gd")
const SporeCap := preload("res://world/spore_cap.gd")
@export var spore_spots: Dictionary[int,Vector2] = {}
var spore: SporeCap
const QuenchTank := preload("res://world/quench_tank.gd")
@export var quench_spots: Dictionary[int,Vector2] = {}
var quench_tank: QuenchTank
const OreHopper := preload("res://world/ore_hopper.gd")
const Ward := preload("res://world/astral_ward.gd")
const Brambles := preload("res://world/brambles.gd")
const Blast := preload("res://world/powder_blast.gd")
const SPECIALIST := preload("res://world/specialist.tscn")
const Specialist := preload("res://world/specialist.gd")
const Vent := preload("res://world/pressure_vent.gd")
const Sluice := preload("res://world/sluice.gd")
const Combat := preload("res://actors/combat.gd")
const VARIANTS := [
	["荆刺伏击手","铁额冲锋兵","苔语咒师"], ["炉灰游刃","破门锤卫","炉心术士"],
	["潮沟潜袭者","沉锚撞手","引潮巫师"], ["星影刺客","陨铁先锋","星纹咒使"],
	["赤腕章鱼","破帆赤腕","唤风教徒"], ["墨潮章鱼","潮涌墨腕","珊瑚咒师"],
	["发条游偶","铁壳撞偶","牵丝术师"],
	["奔袭骨獒","裂晶魔蝎","鸣魂飞蛾"], ["裹尸骸卒","裂晶魔蝎","悲鸣祭魂"],
]
# Eligible combat slots retain the room's authored formation and encounter size.
# Fixed story encounters use ordinary formation slots; the coordinates are (dungeon, room, slot).
const COURT_ENCOUNTERS := {
	Vector3i(1,1,1): {"species":"court_skull","title":"骷面宪卫","height":106.0,"radius":25.0,"speed":1.02,"reach":91.0},
	Vector3i(1,2,2): {"species":"court_pistol","title":"灰帽巡铳手","height":105.0,"radius":23.0,"speed":0.92,"reach":88.0},
	Vector3i(1,5,3): {"species":"court_carapace","title":"空领重胄","height":139.0,"radius":39.0,"speed":0.84,"reach":127.0},
	Vector3i(1,7,2): {"species":"court_iris","title":"独眼监视官","height":107.0,"radius":23.0,"speed":0.90,"reach":88.0},
	Vector3i(3,2,2): {"species":"court_medium","title":"祷金侍者","height":104.0,"radius":22.0,"speed":0.89,"reach":91.0},
	Vector3i(3,3,3): {"species":"court_effigy","title":"执政官铜像","height":111.0,"radius":32.0,"speed":0.79,"reach":102.0},
	Vector3i(3,6,0): {"species":"court_marshal","title":"紫绶督军","height":116.0,"radius":28.0,"speed":0.91,"reach":97.0},
	Vector3i(3,6,2): {"species":"court_grin","title":"裂笑祷师","height":108.0,"radius":24.0,"speed":0.95,"reach":94.0},
	Vector3i(6,1,1): {"species":"court_duelist","title":"绯衣决斗士","height":109.0,"radius":23.0,"speed":1.09,"reach":100.0},
	Vector3i(6,1,3): {"species":"court_talon","title":"裂爪廷臣","height":115.0,"radius":31.0,"speed":0.99,"reach":115.0},
	Vector3i(6,3,0): {"species":"court_husk","title":"枯身随从","height":98.0,"radius":22.0,"speed":0.89,"reach":94.0},
	Vector3i(6,3,2): {"species":"court_oracle","title":"三眼宣谕者","height":116.0,"radius":26.0,"speed":0.83,"reach":98.0},
}

const REGIONAL_BEASTS := {
	0: {
		0: {"species":"lorien_goblin","title":"狂暴哥布林","rooms":[2, 7],"height":86.0,"radius":26.0,"speed":1.13,"reach":92.0},
		1: {"species":"briar_badger","title":"荆冠獾","rooms":[0, 4, 7],"height":74.0,"radius":32.0,"speed":1.12,"reach":81.0},
		2: {"species":"cap_hexer","title":"赤帽菌巫","rooms":[0, 5, 7],"height":80.0,"radius":24.0,"speed":0.93},
		3: {"species":"saw_stag","title":"锯角甲虫","rooms":[0, 1, 5],"height":72.0,"radius":37.0,"speed":0.98},
	},
	1: {
		3: {"species":"cinder_pugilist","title":"炭炉拳偶","rooms":[0, 3, 7],"height":103.0,"radius":33.0,"speed":0.89},
		1: {"species":"slag_hound","title":"熔渣鬣犬","rooms":[0, 5, 7],"height":75.0,"radius":34.0,"speed":1.15,"reach":88.0},
		2: {"species":"grave_bow","title":"炉灰骨弓手","rooms":[1, 5],"height":102.0,"radius":24.0,"speed":0.96},
		0: {"species":"rivet_miner","title":"铆钉矿工","rooms":[7],"height":94.0,"radius":25.0,"speed":0.98,"reach":106.0},
	},
	2: {
		1: {"species":"blood_lugaru","title":"嗜血暗影猫妖","rooms":[0, 1, 3],"height":78.0,"radius":34.0,"speed":1.12,"reach":95.0},
		2: {"species":"lantern_toad","title":"磷灯蟾","rooms":[0, 3, 6],"height":75.0,"radius":29.0,"speed":0.91},
		3: {"species":"bell_crab","title":"铜钟寄居蟹","rooms":[0, 1, 3],"height":78.0,"radius":37.0,"speed":0.87},
	},
	3: {
		3: {"species":"tau_guard","title":"暗黑牛头护卫","rooms":[0, 2, 7],"height":112.0,"radius":36.0,"speed":1.05,"reach":108.0},
		2: {"species":"sand_moth","title":"星砂蛾","rooms":[0, 1, 7],"height":87.0,"radius":28.0,"speed":1.11},
		1: {"species":"mirror_squire","title":"裂镜剑侍","rooms":[6, 7],"height":104.0,"radius":24.0,"speed":1.04,"reach":116.0},
	},
	4: {
		1: {"species":"sail_gull","title":"帆翼鸥妖","rooms":[0, 1],"height":94.0,"radius":30.0,"speed":1.1,"reach":85.0},
		2: {"species":"tide_lamp_jelly","title":"鸣潮灯母","rooms":[0, 1],"height":107.0,"radius":25.0,"speed":0.87},
		3: {"species":"anchor_hermit","title":"断锚寄居蟹","rooms":[0, 1],"height":85.0,"radius":37.0,"speed":0.86,"reach":95.0},
	},
	5: {
		1: {"species":"sailfin_stalker","title":"帆骨鳍猎手","rooms":[0, 1],"height":99.0,"radius":26.0,"speed":1.10,"reach":116.0},
		2: {"species":"coral_hippo","title":"珊瑚海马祭司","rooms":[0, 1],"height":112.0,"radius":27.0,"speed":0.88},
	},
	6: {
		0: {"species":"brass_jack","title":"铜簧撞偶","rooms":[0, 1],"height":96.0,"radius":30.0,"speed":0.89,"reach":110.0},
		1: {"species":"shear_doll","title":"剪线木偶","rooms":[0, 3],"height":99.0,"radius":23.0,"speed":1.07,"reach":98.0},
		2: {"species":"crypt_wraith","title":"缚线怨灵","rooms":[0, 1],"height":98.0,"radius":24.0,"speed":0.94},
	},
	7: {
		0: {"species":"tomb_stagjaw","title":"裂颚戮蛊","rooms":[0,1],"height":83.0,"radius":31.0,"speed":0.98,"reach":87.0},
		1: {"species":"tomb_hound","title":"奔袭骨獒","rooms":[0,1],"height":85.0,"radius":30.0,"speed":1.16,"reach":92.0},
		2: {"species":"tomb_moth","title":"鸣魂飞蛾","rooms":[0,1],"height":102.0,"radius":27.0,"speed":0.91},
		3: {"species":"tomb_scorpion","title":"裂晶魔蝎","rooms":[0,1],"height":99.0,"radius":31.0,"speed":1.04,"reach":107.0},
		4: {"species":"tomb_coffer","title":"棺甲吞噬者","rooms":[0,1],"height":95.0,"radius":37.0,"speed":0.82,"reach":91.0},
		5: {"species":"chain_warden","title":"狱锁锤卫","rooms":[1],"height":114.0,"radius":32.0,"speed":0.84,"reach":116.0},
	},
	8: {
		0: {"species":"mourn_digger","title":"灰面盗墓者","rooms":[0,1],"height":83.0,"radius":24.0,"speed":1.03},
		1: {"species":"mourn_bones","title":"裹尸骸卒","rooms":[0,1],"height":87.0,"radius":25.0,"speed":1.12},
		2: {"species":"mourn_lamp","title":"悲鸣祭魂","rooms":[0,1],"height":96.0,"radius":25.0,"speed":0.93},
		3: {"species":"tomb_scorpion","title":"裂晶魔蝎","rooms":[0,1],"height":99.0,"radius":31.0,"speed":1.04,"reach":107.0},
	},
}
const ROOM_SPAN := 2400.0
const VIEW_SIZE := Vector2(960,540)
const Formation := preload("res://world/encounter_formation.gd")
@export var formations: Dictionary[int,PackedVector2Array] = {}
@export var south_gate_x: Dictionary[int,float] = {}
@export var north_gate_x: Dictionary[int,float] = {}
@export var room_widths: Dictionary[int,float] = {}
var camera_range := Vector2.ZERO
var unsealing_boss: Node2D
var reveal_camera_weight := 0.0
@export var dungeon_index := -1
@export var room_art: Dictionary[int,Texture2D] = {}
@onready var main_backdrop: Texture2D = $Backdrop.texture
@onready var main_backdrop_scale: Vector2 = $Backdrop.scale
@export var vent_positions: Dictionary[int,Vector2] = {}
@export var steam_vents := false
@export var sluice_lanes: Dictionary[int,Vector3i] = {}
var sluice: Sluice
var water_hint_shown := false
var briars: Brambles
var burnt_rooms: Array[int] = []
var fire_hint_shown := false
var relay_hint_shown := false
@export var bomber_slots: Dictionary[int,int] = {}
@export var mender_slots: Dictionary[int,int] = {}
@export var hook_slots: Dictionary[int,int] = {}
@export var smith_slots: Dictionary[int,int] = {}
@export var mirror_slots: Dictionary[int,int] = {}
@export var shade_slots: Dictionary[int,int] = {}
@export var hunter_slots: Dictionary[int,int] = {}
@export var keeper_slots: Dictionary[int,int] = {}
@export var diver_slots: Dictionary[int,int] = {}
@export var pikeman_slots: Dictionary[int,int] = {}
@export var grate_spots: Dictionary[int,Vector2] = {}
var grate: Grate
var wire_hint_shown := false
@export var moon_screen_spots: Dictionary[int,Vector2] = {}
@export var shard_slots: Dictionary[int,int] = {}
var moon_screen: MoonScreen
@export var keg_spots: Dictionary[int,Vector2] = {}
@export var bramble_spots: Dictionary[int,Vector2] = {}
@export var rail_starts: Dictionary[int,Vector2] = {}
@export var hopper_spots: Dictionary[int,Vector2] = {}
var hopper: OreHopper
var hopper_hint_shown := false
var emptied_hoppers: Array[int] = []
@export var ward_spots: Dictionary[int,Vector2] = {}
@onready var hud = $Interface/HUD
var exits: Array[Node2D] = []
var cleared_rooms: Array[int] = []
var visited_rooms: Array[int] = []
var living := 0
var drops: Array[GoldDrop] = []
var grace := 0.0
const REVIVE_PROTECTION := 3.0
var broken_cover := {}
var shield_hint_shown := false
var mend_hint_shown := false
var bomb_hint_shown := false
var vent: Vent
var cart: MineCart
var ward: Ward
var ward_hint_shown := false
var cart_offsets: Dictionary[int,float] = {}
var loaded_room := -1
var cover_navigation := preload("res://world/cover_navigation.gd").new()
var plates: Plates

func _ready() -> void:
	camera = $Camera
	super._ready()
	hud.in_training = false
	player.defended.connect(func(): hud.show_world_number(player.global_position, "格挡"))
	hud.map_place = scene_file_path
	TownQuests.objective_met.connect(_quest_objective_met)
	if dungeon_index >= 0:
		var pause_menu := preload("res://world/dungeon_pause.gd").new()
		$Interface.add_child(pause_menu)
		pause_menu.revived.connect(_revived)
		player.defeat_landed.connect(func(at: Vector2): landing_feedback(at,Vector2(38,13),Color("#bca88c")))
		player.defeat_settled.connect(pause_menu.fall_finished)
		plates = Plates.new()
		plates.hero = player
		plates.hud = hud
		$Interface.add_child(plates)
		$Interface.move_child(plates,0)
		player.dungeon_cooldowns = true
		player.apply_carried_buffs()
		player.can_pick_up_weapon = _can_pick_up_abyss_weapon
		player.weapon_pickup_contact.connect(_pick_up_abyss_weapon)
		player.lava_landed.connect(_ignite_briars)
		Journey.dungeon = dungeon_index
		_room()
	else:
		player.apply_carried_buffs()
		_town()
	hud.minimap.configure(scene_file_path,exits)
	$Interface.add_child(preload("res://world/quest_journal.gd").new())

func _quest_objective_met(id: String) -> void:
	var job: Dictionary = TownQuests.JOBS[id]
	hud.show_number(Vector2(322,150),"委托达成 · 回报%s" % TownQuests.PEOPLE[job.giver][0],Color("#ffd67c"),16)

func _town() -> void:
	$Interface.add_child(preload("res://world/weapon_bag.gd").new())
	var site: Dictionary = Journey.TOWNS[scene_file_path]
	hud.stage_name = site.title
	player.position = Vector2(150,390)
	if scene_file_path == Journey.HOME:
		var npc = NPC.instantiate()
		npc.position = Vector2(296,347)
		$Actors.add_child(npc)
		player.position = Vector2(475,392)
	var hints := {
		Journey.HOME:"靠近赛包豆按 J 交谈   ·   向右前往街区",
		Journey.STREET:"向上进酒馆或工匠广场   ·   右侧去副本",
		Journey.ARTISAN:"靠近土罐或凯莉按 J 交谈   ·   向右去灯市",
		Journey.TAVERN:"找索西雅买药   ·   右侧查看悬赏   ·   向左返回街区",
		Journey.MARKET:"J 与摊主交谈   ·   向北到黑石营地，向东到码头",
		Journey.WAYSTATION:"西回灯市，东门去悲鸣剑冢与王之遗迹",
		Journey.PORT:"J 与船员交谈   ·   西到灯市，东往云鲸航线",
	}
	hud.objective = hints[scene_file_path]
	for entry in site.gates:
		var way: Vector2i = entry[0]
		var target: String = entry[1]
		var gate = _portal(way,Journey.TOWNS[target].title)
		gate.destination = target
		if way == Vector2i.UP:
			gate.position = Vector2(entry[2],318)
		if target == Journey.town_origin:
			if way == Vector2i.UP:
				player.position = Vector2(entry[2],365)
			else:
				player.position = Vector2(155 if way == Vector2i.LEFT else 796,390)

func _portal(way: Vector2i, caption: String):
	var gate := PORTAL.new()
	gate.route_label = caption
	gate.way = way
	gate.dungeon_exit = dungeon_index >= 0
	if gate.dungeon_exit: gate.viewer = player
	var bounds: Rect2 = player.floor_bounds
	match way:
		Vector2i.RIGHT: gate.position = Vector2(bounds.end.x-22,386)
		Vector2i.LEFT: gate.position = Vector2(bounds.position.x+22,386)
		Vector2i.UP: gate.position = Vector2(bounds.get_center().x,bounds.position.y+7)
		Vector2i.DOWN: gate.position = Vector2(bounds.get_center().x,bounds.end.y-7)
	if gate.dungeon_exit:
		$Actors.add_child(gate)
	else:
		add_child(gate)
	exits.append(gate)
	return gate

func _room(entrance := Vector2i.LEFT) -> void:
	music_encounter = ""
	if is_instance_valid(abyss_seal):
		abyss_hp = abyss_seal.hp
		if abyss_seal.is_in_group("abyss_seals"): abyss_seal.remove_from_group("abyss_seals")
		abyss_seal.queue_free()
		abyss_seal = null
	if is_instance_valid(spore):
		spore.queue_free()
	spore = null
	if is_instance_valid(quench_tank):
		quench_tank.set_physics_process(false)
		quench_tank.queue_free()
		quench_tank = null
	if is_instance_valid(supply_jar):
		supply_jar.set_physics_process(false)
		supply_jar.queue_free()
	supply_jar = null
	if is_instance_valid(hopper):
		hopper.disarm()
		hopper.queue_free()
		hopper = null
	for wire in get_tree().get_nodes_in_group("hunting_wires"): wire.retire()
	for gate in exits:
		gate.queue_free()
	exits.clear()
	for child in $Actors.get_children():
		if child is BOLT or child is Blast or child is Wisp or child is AnvilWave or child is MarkedAttack or child is ElementSpell:
			child.set_physics_process(false)
			child.queue_free()
	var data: Dictionary = Journey.DUNGEONS[Journey.dungeon]
	if abyss_room < 0 and not data.has("trial_knights"):
		var eligible: Array[int] = []
		for room_id in range(1,data.rooms.size()):
			if data.count[room_id] > 0 and room_id not in [data.boss_room,data.get("element_room",-1),data.get("guardian_room",-1)]:
				eligible.append(room_id)
		if not eligible.is_empty(): abyss_room = eligible.pick_random()
	var id := Journey.room
	if is_instance_valid(abyss_drop):
		abyss_drop.visible = id == abyss_room
		abyss_drop.set_physics_process(abyss_drop.visible)
	var origin := Vector2(id * ROOM_SPAN,0)
	if is_instance_valid(grate):
		grate.queue_free()
		grate = null
	if grate_spots.has(id):
		grate = Grate.new()
		grate.position = origin+grate_spots[id]
		add_child(grate)
	if is_instance_valid(cart):
		cart_offsets[loaded_room] = cart.global_position.x-cart.rail_start.x
		cart.set_physics_process(false)
		cart = null
	loaded_room = id
	if is_instance_valid(sluice):
		sluice.disarm()
		sluice.queue_free()
		sluice = null
	if sluice_lanes.has(id):
		var lane := sluice_lanes[id]
		sluice = Sluice.new()
		sluice.position = origin+Vector2(lane.x,lane.y)
		sluice.direction = lane.z
		sluice.hero = player
		add_child(sluice)
		sluice.flow_started.connect(_douse_briars)
		sluice.swept_player.connect(func():
			if not water_hint_shown:
				water_hint_shown = true
				hud.show_world_number(player.global_position+Vector2(-62,-111),"迎水按 H · 空格 跳过",Color("#b0e5dc")))
		if id in cleared_rooms: sluice.disarm()
	if is_instance_valid(briars):
		briars.extinguish()
		briars.remove_from_group("brambles")
		briars.queue_free()
		briars = null
	if bramble_spots.has(id):
		briars = Brambles.new()
		briars.position = origin + bramble_spots[id]
		add_child(briars)
		briars.scorched.connect(_briar_pulse)
		if id in burnt_rooms: briars.extinguish()
	if is_instance_valid(vent):
		vent.set_physics_process(false)
		vent.queue_free()
		vent = null
	if vent_positions.has(id):
		vent = Vent.new()
		vent.position = origin + vent_positions[id]
		vent.player = player
		vent.steam = steam_vents
		add_child(vent)
		vent.released.connect(_vent_released)
		vent.triggered_by_charge.connect(func():
			hud.show_world_number(vent.global_position+Vector2(-30,-32),"冲锋触发",Color("#ffda8b")))
		if id in cleared_rooms:
			vent.disarm()
	for old in get_tree().get_nodes_in_group("dungeon_cover"):
		old.remove_from_group("dungeon_cover")
		old.queue_free()
	ward = null
	moon_screen = null
	var brace: Cover
	if data.count[id] > 0:
		var spots := [Vector2(352,342),Vector2(698,417)] if id % 2 == 0 else [Vector2(307,414),Vector2(716,346)]
		spots = data.get("cover_layouts",{}).get(id,spots)
		for i in spots.size():
			var key := Vector2i(id,i)
			if broken_cover.has(key):
				continue
			var cover: Cover
			if i == 0 and moon_screen_spots.has(id):
				cover = MoonScreen.new()
				moon_screen = cover
				cover.shard_hit.connect(_bounty.bind(3))
				cover.broken.connect(func():
					hud.show_world_number(cover.global_position+Vector2(-35,-78),"月晶碎裂",MoonScreen.LIGHT)
					_sound(REFLECT_SOUND,-8.0))
			else:
				cover = Cover.new()
			cover.position = origin + (moon_screen_spots[id] if cover is MoonScreen else Vector2(spots[i]))
			cover.barricade = i == 0
			if i == 0 and hopper_spots.has(id) and not rail_starts.has(id):
				brace = cover
				brace.hp = Cover.CHARGE_DAMAGE
			cover.spiked = cover.barricade and id in data.get("spike_rooms", [])
			cover.tint = data.glow
			cover.broken.connect(func(): broken_cover[key] = true)
			$Actors.add_child(cover)
		if keg_spots.has(id) and not broken_cover.has(Vector2i(id,2)):
			var keg := Keg.new()
			keg.position = origin + keg_spots[id]
			keg.ignited.connect(func():
				broken_cover[Vector2i(id,2)] = true
				_light_keg(keg))
			$Actors.add_child(keg)
	answering_bell = null
	if answering_bell_spots.has(id) and id not in cleared_rooms and not broken_cover.has(Vector2i(id,7)):
		answering_bell = AnsweringBell.new()
		answering_bell.position = origin+answering_bell_spots[id]
		answering_bell.broken.connect(func(): broken_cover[Vector2i(id,7)] = true)
		answering_bell.rang.connect(_bell_rang)
		$Actors.add_child(answering_bell)
	if spore_spots.has(id) and not broken_cover.has(Vector2i(id,6)):
		spore = SporeCap.new()
		spore.position = origin+spore_spots[id]
		spore.broken.connect(func():
			broken_cover[Vector2i(id,6)] = true
			hud.show_world_number(spore.global_position+Vector2(-44,-67),"孢雾遮蔽",SporeCap.LILAC)
			_sound(preload("res://art/sfx/valve_pressurize.wav"),-15))
		$Actors.add_child(spore)
	if quench_spots.has(id) and not broken_cover.has(Vector2i(id,5)):
		quench_tank = QuenchTank.new()
		quench_tank.position = origin+quench_spots[id]
		quench_tank.broken.connect(func():
			broken_cover[Vector2i(id,5)] = true
			_sound(preload("res://art/sfx/valve_release.wav"),-9))
		quench_tank.swept.connect(_quench_swept)
		$Actors.add_child(quench_tank)
	if ward_spots.has(id) and not broken_cover.has(Vector2i(id,3)):
		ward = Ward.new()
		ward.position = origin+ward_spots[id]
		$Actors.add_child(ward)
		if id in cleared_rooms: ward.disarm()
		ward.broken.connect(func():
			broken_cover[Vector2i(id,3)] = true
			hud.show_world_number(ward.global_position+Vector2(-28,-80),"护阵解除",Ward.LIGHT)
			_sound(GUARD,-9.0))
	if supply_spots.has(id) and supply_states.get(id,SupplyJar.State.SEALED)!=SupplyJar.State.EMPTY:
		supply_jar = SupplyJar.new()
		supply_jar.state = supply_states.get(id,SupplyJar.State.SEALED)
		supply_jar.hero = player
		supply_jar.position = origin+supply_spots[id]
		supply_jar.broken.connect(func():
			supply_states[id] = SupplyJar.State.OPEN
			_sound(FENCE_SNAP,-10))
		supply_jar.picked_up.connect(func(body: Node2D, amount: int):
			supply_states[id] = SupplyJar.State.EMPTY
			hud.hp_value = Journey.hp
			hud.show_world_number(body.global_position+Vector2(-31,-88),"恢复 +%d" % amount,SupplyJar.JADE)
			_sound(MEND_BELL,-12))
		$Actors.add_child(supply_jar)
	gong = null
	sentry = null
	var watch: Dictionary = data.get("watch",{}).get(id,{})
	sentry_slot = watch.get("sentry",-1)
	if not watch.is_empty() and not broken_cover.has(Vector2i(id,4)):
		gong = Gong.new()
		gong.position = origin + Vector2(watch.gong)
		gong.broken.connect(func(): broken_cover[Vector2i(id,4)] = true)
		gong.hit_metal.connect(func(): _sound(GUARD,-12.0))
		$Actors.add_child(gong)
	if rail_starts.has(id):
		cart = MineCart.new()
		cart.player = player
		cart.rail_start = origin+rail_starts[id]
		cart.position = cart.rail_start+Vector2(cart_offsets.get(id,72.0),0)
		cart.rammed.connect(_cart_impact)
		$Actors.add_child(cart)
	if hopper_spots.has(id):
		hopper = OreHopper.new()
		hopper.position = origin+hopper_spots[id]
		hopper.tied_to_fence = not is_instance_valid(cart)
		if hopper.tied_to_fence:
			hopper.trip = origin+Vector2(data.cover_layouts[id][0])
			if is_instance_valid(brace): brace.broken.connect(hopper.release_latch)
		else:
			hopper.trip = cart.rail_start+Vector2(134,0)
			cart.axle_moved.connect(hopper.on_axle_moved)
		add_child(hopper)
		hopper.unlatched.connect(func():
			emptied_hoppers.append(id)
			hud.show_world_number(hopper.global_position+Vector2(-43,-96),"矿斗开启 · 离开落点",OreHopper.BRASS)
			_sound(preload("res://art/sfx/chain_catch.wav"),-8))
		hopper.landed.connect(_ore_landed)
		if id in cleared_rooms or id in emptied_hoppers: hopper.disarm(id in emptied_hoppers)
	var width: float = room_widths.get(id,VIEW_SIZE.x)
	player.floor_bounds = Rect2(origin+Vector2(44,308),Vector2(width-88,132))
	if is_instance_valid(grate): grate.water_floor = Rect2(player.floor_bounds.position-grate.position,player.floor_bounds.size)
	var formation := Formation.new(player.floor_bounds,get_tree().get_nodes_in_group("dungeon_cover"))
	if is_instance_valid(vent): formation.avoid(vent.position,Vent.PLATE+Vector2(8,7))
	if is_instance_valid(briars) and briars.state != Brambles.State.ASH: formation.avoid(briars.position,Brambles.RADIUS)
	var arrivals := {
		Vector2i.LEFT: Vector2(135,389), Vector2i.RIGHT: Vector2(width-152,389),
		Vector2i.UP: Vector2(north_gate_x.get(id,width/2),348),
		Vector2i.DOWN: Vector2(south_gate_x.get(id,width/2),399)
	}
	player.position = formation.place_player(origin+Vector2(arrivals[entrance]))
	if entrance.x: player.facing = -entrance.x
	camera_range = Vector2(origin.x+VIEW_SIZE.x/2,origin.x+width-VIEW_SIZE.x/2)
	camera.position = Vector2(clampf(player.position.x,camera_range.x,camera_range.y),VIEW_SIZE.y/2)
	camera.force_update_scroll()
	$Backdrop.texture = room_art.get(id,main_backdrop)
	if width > VIEW_SIZE.x:
		$Backdrop.position = origin+Vector2(width,VIEW_SIZE.y)/2
		$Backdrop.scale = Vector2(width,VIEW_SIZE.y)/$Backdrop.texture.get_size()
	else:
		$Backdrop.position = origin+Vector2(480,225)
		$Backdrop.scale = main_backdrop_scale
	$Backdrop.flip_h = not room_art.has(id) and id % 2 == 1
	$Backdrop.modulate = Color.WHITE if room_art.has(id) else [Color.WHITE, Color("#d3dcee"), Color("#f1c9bc")][id % 3]
	hud.stage_name = data.rooms[id]
	hud.clear_boss()
	hud.cleared_rooms = cleared_rooms
	hud.visited_rooms = visited_rooms
	hud.popups.clear()
	hud.technique_time = 0.0
	if id not in visited_rooms:
		visited_rooms.append(id)
		if scene_file_path != Journey.TOWER:
			TownQuests.record_event("room:%d:%d" % [dungeon_index,id])
		if is_instance_valid(answering_bell):
			hud.show_world_number(origin+answering_bell_spots[id]+Vector2(-68,-90),"钟身发亮时按 J 破回响",AnsweringBell.TEAL)
		if is_instance_valid(spore):
			hud.show_world_number(origin+spore_spots[id]+Vector2(-54,-60),"J 破菇 · 孢雾遮蔽",SporeCap.LILAC)
		if is_instance_valid(quench_tank):
			hud.show_world_number(origin+quench_spots[id]+Vector2(-82,-72),"J 开水罐 · 顺剑势冲水",QuenchTank.FOAM)
		if is_instance_valid(hopper) and hopper.tied_to_fence:
			hud.show_world_number(hopper.global_position+Vector2(-78,-72),"断栅落矿 · 引敌入圈",OreHopper.BRASS)
		if is_instance_valid(grate):
			hud.show_world_number(grate.global_position+Vector2(-58,-50),"引水纹穿过格栅",Grate.FOAM)
		if moon_screen_spots.has(id):
			hud.show_world_number(origin+moon_screen_spots[id]+Vector2(-62,-75),"击碎月晶可打断近敌",MoonScreen.LIGHT)
	var links := Journey.neighbors(id)
	var next_toward_boss := Journey.next_room_toward(id,data.boss_room)
	for way in links:
		var next: int = links[way]
		var gate = _portal(way,data.rooms[next])
		if way.y: gate.position.x = origin.x+arrivals[way].x
		gate.room_target = next
		gate.boss_gate = next in [data.boss_room,data.get("element_room",-1),data.get("guardian_room",-1)] and next not in cleared_rooms
		gate.guided = next == next_toward_boss
	if id == abyss_room and abyss_hp > 0:
		if not abyss_spot.is_finite():
			var terrain_count := formation.obstacles.size()
			for gate in exits: formation.avoid(gate.position,Vector2(64,30))
			abyss_spot = formation.place_enemy(origin + Vector2(randf_range(318,690)*width/VIEW_SIZE.x,randf_range(346,416)))
			formation.obstacles.resize(terrain_count)
		else:
			formation.occupied.append(abyss_spot)
		abyss_seal = AbyssSeal.new()
		abyss_seal.position = abyss_spot
		abyss_seal.hp = abyss_hp
		abyss_seal.shattered.connect(_open_abyss)
		abyss_seal.damaged.connect(func(amount: int):
			hud.show_world_number(abyss_seal.global_position+Vector2(-10,-112),str(amount),Color("#e9c8ff"))
			_sound(FENCE_SNAP,-13))
		$Actors.add_child(abyss_seal)
	if id == data.boss_room:
		var finish_gate = _portal(Vector2i.RIGHT,"通关出口")
		finish_gate.guided = true
	if id not in cleared_rooms:
		var n: int = data.count[id]
		if n == 0:
			cleared_rooms.append(id)
			if dungeon_index in [4,7,8]: _bounty(dungeon_index)
			var gained := mini(45,Journey.MAX_HP-Journey.hp)
			Journey.hp += gained
			hud.show_world_number(player.global_position+Vector2(0,-105),"生命 +%d" % gained if gained else "生命已满",Color("#9ce6b1"))
		for i in range(n):
			var spot := formations[id][i]
			var pivot: Vector2 = player.floor_bounds.get_center()-origin
			if smith_slots.get(id,-1) == i and is_instance_valid(cart): pivot = cart.position-origin
			elif mirror_slots.get(id,-1) == i and is_instance_valid(ward): pivot = ward.position-origin
			elif hook_slots.get(id,-1) == i and is_instance_valid(sluice): pivot = sluice.position-origin
			if entrance == Vector2i.RIGHT and pikeman_slots.get(id,-1) != i: spot.x = 2*pivot.x-spot.x
			if entrance == Vector2i.DOWN: spot.y = 2*pivot.y-spot.y
			if id == data.get("guardian_room",-1):
				_spawn(formation.place_enemy(origin+spot),i,true,false,data.merged(data.guardian,true))
			elif data.has("trial_knights") and id < data.trial_knights.size():
				var knight: Array = data.trial_knights[id]
				_spawn(formation.place_enemy(origin+spot),i,true,false,data.merged({"boss":knight[1],"boss_family":knight[0],"boss_height":109},true))
			else:
				_spawn(formation.place_enemy(origin+spot),i,id in [data.boss_room,data.get("element_room",-1)] and i == n-1)
	hud.hp_value = Journey.hp
	_update_gate()
	battle_music_changed.emit()

func _spawn(at: Vector2, index: int, is_boss: bool, tower_guardian := false, boss_source: Dictionary = {}) -> Node2D:
	var data: Dictionary = Journey.DUNGEONS[Journey.dungeon] if boss_source.is_empty() else boss_source
	if boss_source.is_empty() and is_boss and Journey.tower_floor == 0 and Journey.room == data.get("element_room",-1):
		return _spawn_elemental(at,data)
	var shielded: bool = not is_boss and (index == 4 or (index == 0 and Journey.room > 0 and data.count[Journey.room] <= 4))
	var bomber: bool = not is_boss and bomber_slots.get(Journey.room,-1) == index
	var mender: bool = not is_boss and mender_slots.get(Journey.room,-1) == index
	var hook: bool = not is_boss and hook_slots.get(Journey.room,-1) == index
	var smith: bool = not is_boss and smith_slots.get(Journey.room,-1) == index
	var shard: bool = not is_boss and shard_slots.get(Journey.room,-1) == index
	var mirror: bool = shard or (not is_boss and mirror_slots.get(Journey.room,-1) == index)
	var shade: bool = not is_boss and shade_slots.get(Journey.room,-1) == index
	var hunter: bool = not is_boss and hunter_slots.get(Journey.room,-1) == index
	var keeper: bool = not is_boss and keeper_slots.get(Journey.room,-1) == index
	var diver: bool = not is_boss and diver_slots.get(Journey.room,-1) == index
	var pikeman: bool = not is_boss and pikeman_slots.get(Journey.room,-1) == index
	var scavenger: bool = not is_boss and loot_runner_slots.get(Journey.room,-1) == index
	var tomb_warden: bool = Journey.dungeon == 7 and not is_boss and Journey.room == 1 and index == 5
	var scene := ENEMY
	if index == sentry_slot: scene = SENTRY_SCENE
	elif is_boss and data.boss_family == "borodin": scene = preload("res://world/borodin.tscn")
	elif is_boss and data.boss_family == "headless_ride": scene = preload("res://world/headless_rider.tscn")
	elif is_boss and data.boss_family == "apophis": scene = preload("res://world/apophis.tscn")
	elif is_boss and data.signature == Journey.BossPattern.Kind.RELIC: scene = preload("res://world/relic_boss.tscn")
	elif is_boss: scene = STAR_BOSS if data.signature == Journey.BossPattern.Kind.STAR else BOSS
	elif bomber or mender: scene = SPECIALIST
	elif hook: scene = HOOK_KEEPER
	elif smith: scene = SMITH
	elif mirror: scene = SHARD_CALLER if shard else MIRROR
	elif shade: scene = SHADE
	elif hunter: scene = HUNTER
	elif keeper: scene = BRIAR_KEEPER
	elif diver: scene = DIVER
	elif pikeman: scene = PIKEMAN
	elif scavenger: scene = LOOT_RUNNER
	elif shielded: scene = SHIELD_BEARER
	elif index % 4 == 1 and not tomb_warden: scene = AIR_SCOUT
	elif index % 4 == 2: scene = CASTER
	elif index % 4 == 3: scene = RUNNER
	var mob = scene.instantiate()
	if mob is Footman:
		mob.supply = supply_jar
		# 普通步兵能承受更长地面/浮空压制，减少战斗中的突兀霸体。
		mob.ground_escape_hits = 10
	mob.prey = player
	mob.ward = ward
	mob.boss = is_boss
	if is_boss:
		mob.signature_kind = data.signature
		if mob.has_signal("form_revealed"):
			unsealing_boss = mob
			mob.skeletons_called.connect(_summon_skeletons.bind(mob))
			mob.unsealing_started.connect(func():
				if music_encounter == "apophis":
					music_encounter = "apophis_unbound"
					battle_music_changed.emit())
			mob.form_revealed.connect(func(portrait: Texture2D):
				mob.set_meta("hud_portrait",portrait)
				hud.show_boss(mob,portrait)
				_sound(GONG_SOUND,-9))
		if mob.has_signal("sweep_contact"):
			mob.sweep_contact.connect(func(source_x: float): _hurt(source_x,false,true,Callable(),true,true))
		if mob is Borodin:
			mob.hammer_raised.connect(func():
				hud.show_world_number(player.global_position+Vector2(-58,-112),"空格 跳过震地",Color("#ffe19a")))
			mob.hammer_landed.connect(_king_slam)
			mob.spin_contact.connect(func(source_x: float): _hurt(source_x,false,true,Callable(),true,true))
			mob.guards_called.connect(_summon_royal_guards.bind(mob))
		if mob.has_signal("rite_hit"):
			if data.boss_family == "relic_guard":
				# 等当前攻击结算完毕，再处理可能致命的反伤。
				mob.guard_reflected.connect(_guard_reflected,CONNECT_DEFERRED)
				mob.guard_absorbed.connect(func(restored: int):
					var caption := "+%d" % restored if restored > 0 else "吸收"
					hud.show_world_number(mob.global_position+Vector2(mob.pull_x,-mob.air_elevation-_number_height(mob)),caption,Color("#94efaa"),22))
			mob.chamber_hit.connect(func(x: float): _hurt(x,false,mob.species != "relic_frost",Callable(),false))
			mob.rite_hit.connect(func(x: float, blockable: bool): _hurt(x,true,true,Callable(),blockable))
		if not tower_guardian: mob.melee_reach = data.get("melee_reach",mob.melee_reach)
		if mob is StarBoss:
			mob.stars_called.connect(func():
				hud.show_world_number(player.global_position+Vector2(-72,-105),"J 击碎星核 · 空格 跃过光束",Color("#c5faff")))
			mob.star_crossed.connect(func(source_x: float): _hurt(source_x,true,true))
			mob.stars_shattered.connect(func(pos: Vector2):
				_sound(REFLECT_SOUND,-7)
				FlashFx.spawn(self,5,pos+Vector2(0,-35),player.facing,1.65,0.2,Color("#c5faff"))
				hud.show_world_number(mob.global_position+Vector2(-43,-103),"星阵破碎",Color("#c5faff")))
	var regular := not (is_boss or bomber or mender or shielded or hook or smith or mirror or shade or hunter or keeper or diver or pikeman or scavenger or mob is Sentry)
	mob.caster = regular and index % 4 == 2
	if mob.caster: mob.spore = spore
	if mob.caster and is_instance_valid(hopper) and hopper.tied_to_fence: mob.suspended_load = hopper
	mob.flanker = regular and index % 4 == 1 and not tomb_warden
	mob.charger = regular and index % 4 == 3
	if mob.flanker or mob.caster or bomber or mender or keeper:
		mob.trap_evasion = mob.Evasion.new()
	mob.title = data.boss if is_boss else data.mob
	if scavenger:
		mob.title = "背囊地精"
		mob.loot = drops
		mob.purse_dropped.connect(func(pos: Vector2, bonus: int):
			hud.show_world_number(pos+Vector2(-54,-80),"截获钱袋 · 额外 %d 金" % bonus if bonus else "金币落地",Color("#ffe19c"))
			if player.ha_enabled: $GoldPickup.play())
	if mob is Sentry:
		sentry = mob
		sentry.gong = gong
		sentry.title = "鸣锣哨兵"
		sentry.alarm_started.connect(func(): hud.show_world_number(gong.global_position+Vector2(-65,-81),"阻止鸣锣 · 可击碎警锣",Gong.BRASS))
		sentry.alarm_sounded.connect(_call_reinforcements)
		sentry.alarm_stopped.connect(func(): hud.show_world_number(mob.global_position+Vector2(-32,-96),"警报中断",Color("#b8ebc3")))
	if shielded:
		mob.title = SHIELD_NAMES[Journey.dungeon]
	if hook:
		mob.title = "锈链钩手"
	if hunter:
		mob.title = "牵线偶师" if scene_file_path == Journey.PUPPET_SCENE else "棘绳猎手"
		mob.wire_set.connect(_wire_set)
	if keeper:
		mob.title = "棘冠牧者"
		mob.patch = briars
		mob.bud_cut.connect(func():
			hud.show_world_number(briars.global_position+Vector2(-31,-52),"芽眼斩断",mob.GOLD)
			_sound(FENCE_SNAP,-10))
		mob.root_released.connect(func(hit_hero: bool):
			_sound(HEAVY,-12)
			if hit_hero: _hurt(briars.global_position.x,false,false))
		mob.ally_snagged.connect(func(ally: Node2D, damage: int):
			hud.show_world_number(ally.global_position+Vector2(-34,-86),"根刺误伤 %d" % damage,mob.LEAF))
	if diver:
		mob.title = "潜潮刺客"
		mob.grate = grate
		mob.surfaced.connect(func(source_x: float): _hurt(source_x,false,false))
		mob.grate_caught.connect(func():
			_bounty(2)
			hud.show_world_number(mob.global_position+Vector2(-44,-92),"格栅截停",Grate.FOAM)
			_sound(GUARD,-10))
	if pikeman:
		mob.title = "持叉守闸兵"
		mob.gate = sluice
	if smith:
		mob.title = "炉膛锤匠"
		mob.cart = cart
		mob.hopper = hopper
	if mirror:
		mob.title = "碎镜术士" if shard else "折光镜使"
		if shard:
			mob.screen = moon_screen
			mob.core_countered.connect(func():
				_sound(REFLECT_SOUND,-8)
				hud.show_world_number(mob.global_position+Vector2(-40,-98),"碎镜反噬",MoonScreen.LIGHT))
	if shade:
		mob.title = "潜影墨腕" if data.has("beast_family") else "残月刃客"
		mob.crosscut_hit.connect(func(source_x: float): _hurt(source_x,false,false))
	if mob.flanker or mob.charger or mob.caster:
		mob.title = VARIANTS[Journey.dungeon][0 if mob.flanker else (1 if mob.charger else 2)]
	if bomber or mender:
		mob.role = Specialist.Role.BOMBER if bomber else Specialist.Role.MENDER
		mob.title = "火油投手" if bomber else "符铃祭司"
	mob.max_hp = roundi(data.hp * (5 if is_boss else 1) * Journey.TIERS[Journey.difficulty].hp)
	if mob is Borodin: mob.max_hp = roundi(data.hp * 8 * Journey.TIERS[Journey.difficulty].hp)
	if is_boss and not tower_guardian and data.boss_family == "niulai":
		mob.max_hp = roundi(data.hp * 8 * Journey.TIERS[Journey.difficulty].hp)
		mob.clockworks_called.connect(_summon_clockworks.bind(mob))
		mob.motor_repaired.connect(func(amount: int):
			hud.show_world_number(mob.global_position+Vector2(-50,-120),"回充 +%d" % amount,Color("#aceda0"))
			_sound(MEND_BELL,-10))
	if mob.charger:
		mob.max_hp = roundi(mob.max_hp * 1.25)
	elif mob.flanker:
		mob.max_hp = roundi(mob.max_hp * 0.84)
	mob.speed = (70 if is_boss else 77) + index * 4
	if mob.flanker:
		mob.speed *= 1.37
		mob.flip_interrupted.connect(func():
			hud.show_world_number(mob.global_position+Vector2(mob.pull_x-38,-mob.air_elevation-89),"侧翻中断",Color("#b7e6ff")))
	elif mob.charger:
		mob.speed *= 0.86
	mob.lane = [-17, 5, 15, -6][index % 4]
	mob.pace = 0.7 + index * 0.2
	mob.bounds = player.floor_bounds
	mob.navigation = cover_navigation
	mob.position = at
	mob.face = 1 if player.position.x > at.x else -1
	var mixed_crew := data.has("beast_family")
	var low_profile: bool = mixed_crew and not is_boss and (mob.flanker or mob.charger or shade)
	var roster: Dictionary = REGIONAL_BEASTS.get(Journey.dungeon,{})
	var tomb_shell: bool = Journey.dungeon == 7 and shielded
	var beast: Dictionary = roster.get(5 if tomb_warden else (4 if tomb_shell else index % 4),{})
	var regional: bool = (regular or tomb_shell) and not beast.is_empty() and (Journey.tower_floor > 0 or Journey.room in beast.rooms)
	var in_tower := Journey.tower_floor > 0
	var recruitable := regular or (scene == SHIELD_BEARER and not tomb_shell)
	if regular and not in_tower and COURT_ENCOUNTERS.has(Vector3i(Journey.dungeon,Journey.room,index)):
		beast = COURT_ENCOUNTERS[Vector3i(Journey.dungeon,Journey.room,index)]
		regional = true
	elif recruitable and ((in_tower and randf() < 0.6) or (not in_tower and not regional and Journey.room > 0)):
		var recruit := ArchiveRoster.pick(Journey.dungeon, 4 if shielded else index % 4, in_tower)
		if not recruit.is_empty():
			beast = recruit
			regional = true
	if regional:
		mob.species = beast.species
		mob.title = beast.title
		mob.speed *= beast.speed
		mob.melee_reach = beast.get("reach",mob.melee_reach)
		if tomb_warden:
			mob.max_hp = roundi(mob.max_hp * 1.45)
	elif mixed_crew:
		mob.species = data.boss_family if is_boss else (data.beast_family if low_profile else data.mob_family)
	else:
		mob.species = "%s_%s" % [data.boss_family if is_boss else data.mob_family, "boss" if is_boss else "mob"]
		if mob.charger or tower_guardian:
			mob.species = data.mob_family + "_boss"
	if Journey.dungeon >= 2 and not mixed_crew and not regional:
		mob.modulate = Color.WHITE.lerp(data.glow,0.28)
	var tex: Texture2D = load("res://art/journey/%s.png" % mob.species)
	var body: Sprite2D = mob.get_node("Body")
	body.texture = tex
	body.flip_h = mob.face > 0
	if mixed_crew or regional:
		body.self_modulate = Color.WHITE
	elif smith:
		body.self_modulate = Color("#ecc5a2")
	elif mirror:
		body.self_modulate = Color("#94d8e3") if shard else Color("#bfa3ef")
	elif shade:
		body.self_modulate = Color("#93c4e6")
	elif hunter:
		body.self_modulate = Color("#d1ba81")
	elif keeper:
		body.self_modulate = Color("#bed787")
	elif diver:
		body.self_modulate = Color("#70ccc4")
	elif pikeman:
		body.self_modulate = Color("#a2c8b4")
	elif scavenger:
		body.self_modulate = Color("#d4b687")
	elif hook:
		body.self_modulate = Color("#a6bbc7")
	elif bomber or mender:
		body.self_modulate = Color("#ffbd8c") if bomber else Color("#a1eed0")
	elif mob.caster:
		body.self_modulate = Color("#b5ddff") if Journey.dungeon == 0 else Color("#ffbd87")
	elif mob.flanker:
		body.self_modulate = Color("#a2e9cd")
	elif mob.charger:
		body.self_modulate = Color("#ffd09a")
	var height := 94.0 if mob.charger else (69.0 if mob.flanker else 78.0)
	if low_profile:
		height = 72.0 if mob.charger else 58.0
	var source_height := float(tex.get_height())
	if is_boss:
		height = data.boss_height
		if tower_guardian:
			height = data.get("tower_boss_height",height)
		else:
			# Measure the body from crown to soles. The axe projects above the crown.
			source_height = data.get("body_source_height",source_height)
	if mixed_crew:
		mob.body_size_multiplier = 1.5
		height *= mob.body_size_multiplier
		if not is_boss:
			mob.set_meta("hit_radius",(30.0 if low_profile else 22.0) * mob.body_size_multiplier)
	if regional:
		height = beast.height
		mob.set_meta("hit_radius",beast.radius)
	if mixed_crew or is_boss or regional:
		mob.set_meta("hit_height",height)
	if is_boss:
		# Target the torso, leaving projecting horns, branches and weapons outside the hitbox.
		mob.set_meta("hit_radius",height*0.27)
	body.scale = Vector2.ONE * (height / source_height)
	body.offset = Vector2(0,-tex.get_height()/2.0)
	$Actors.add_child(mob)
	if is_boss:
		_track_boss(mob,tex)
		if boss_source.is_empty() and is_instance_valid(answering_bell): answering_bell.guardian = mob
	mob.opening_exploited.connect(func():
		hud.show_world_number(mob.global_position+Vector2(-38,-105),"弱点击破",Color("#ffe299")))
	if mob.charger:
		mob.rush_obstacle.connect(func(cover: Node2D, breached: bool):
			var message := "冲破木栅" if breached else ("木栅受损" if cover.barricade else "撞柱失衡")
			hud.show_world_number(cover.global_position+Vector2(-33,-72),message,Color("#ffd28d"))
			FlashFx.spawn(self,5,cover.global_position+Vector2(-mob.face*20,-28),mob.face,1.35,0.18,Color("#ffdfa4"))
			_sound(FENCE_SNAP if breached else HEAVY,-8.0)
			shake(3.6,0.12))
		mob.rush_clash.connect(_on_rush_clash.bind(mob))
	if mob is Specialist:
		mob.bomb_thrown.connect(_throw_bomb.bind(mob))
		mob.heal_released.connect(_send_wisp.bind(mob))
		mob.heal_interrupted.connect(func():
			hud.show_world_number(mob.global_position+Vector2(-32,-115),"治疗打断",Wisp.JADE)
			if scene_file_path == "res://world/tide_sanctum.tscn": _bounty(dungeon_index))
	elif smith:
		mob.hammer_landed.connect(_hammer_wave.bind(mob))
	elif mirror:
		mob.ray_hit.connect(func(source_x: float): _hurt(source_x,false,false))
		mob.relay_started.connect(func():
			if not relay_hint_shown:
				relay_hint_shown = true
				hud.show_world_number(ward.global_position+Vector2(-38,-83),"击碎星晶可打断",Ward.LIGHT))
	elif hook:
		mob.wheel_caught.connect(func(pos: Vector2):
			FlashFx.spawn(self,5,pos+Vector2(0,-16),mob.face,1.35,0.18,Color("#ffda8c"))
			hud.show_world_number(mob.global_position+Vector2(-30,-104),"钩索开闸",Color("#b5e9ed")))
		mob.hook_contact.connect(func():
			if _hurt(mob.position.x,false,false) and player.action == &"hurt" and Journey.hp > 0 and not Journey.changing:
				mob.latch()
				hud.show_world_number(player.global_position+Vector2(-24,-92),"钩索命中",Color("#c4e4e9")))
	elif shielded:
		mob.shield_contact.connect(_on_shield_contact.bind(mob))
	_bind_combat(mob)
	return mob

func _spawn_elemental(at: Vector2, data: Dictionary) -> Node2D:
	var mob: ElementBoss = ElementScene.instantiate()
	mob.element = data.element_kind
	mob.species = ElementBoss.FAMILIES[mob.element]
	mob.title = ElementBoss.NAMES[mob.element]
	mob.prey = player
	mob.boss = true
	mob.bounds = player.floor_bounds
	mob.navigation = cover_navigation
	mob.position = at
	mob.face = 1 if player.position.x > at.x else -1
	mob.max_hp = roundi(data.hp*5.0*Journey.TIERS[Journey.difficulty].hp)
	mob.speed = 107 if mob.element == 0 else 87
	mob.pace = 1.0
	var height := 92.0 if mob.element == 0 else 121.0
	mob.set_meta("hit_height",height)
	mob.set_meta("hit_radius",height*0.26)
	var folder := "res://art/journey/motions/%s/" % mob.species
	var poses: SpriteFrames = load(folder+"actions.tres")
	var body: Sprite2D = mob.get_node("Body")
	body.texture = poses.get_frame_texture(&"idle",0)
	body.scale = Vector2.ONE*height/117.0
	body.flip_h = mob.face > 0
	$Actors.add_child(mob)
	_bind_combat(mob)
	_track_boss(mob,load(folder+"portrait.webp"))
	mob.spell_prepared.connect(func(spell: ElementSpell):
		spell.contact.connect(_elemental_contact.bind(spell))
		if spell is ElementBoss.StormMark:
			hud.show_world_number(player.global_position+Vector2(-48,-122),"将雷引向敌群",Color("#b8eeff"),16)
			spell.aim_locked.connect(func(): _sound(GONG_SOUND,-15))
			spell.thunder_landed.connect(_storm_impact.bind(spell))
		if mob.pending.size() == 1: _sound(preload("res://art/sfx/caster_windup.wav"),-15))
	mob.spell_released.connect(func(kind: int):
		_sound(preload("res://art/sfx/bramble_burn.wav") if kind in [ElementSpell.Kind.FIREBALL,ElementSpell.Kind.FIREWALL] else REFLECT_SOUND,-10))
	mob.ice_focus_changed.connect(func(pos: Vector2, caption: String):
		hud.show_world_number(pos+Vector2(-48,-65),caption,Color("#adeeff"),16)
		_sound(REFLECT_SOUND,-13))
	return mob

func _track_boss(mob: Node2D, portrait: Texture2D) -> void:
	if music_encounter != "abyss": music_encounter = mob.species
	mob.set_meta("hud_portrait",portrait)
	if not is_instance_valid(hud.boss_actor) or hud.boss_hp <= 0:
		hud.show_boss(mob,portrait)
	mob.health_changed.connect(func(value: int):
		if value > 0 and hud.boss_actor != mob:
			hud.show_boss(mob,mob.get_meta("hud_portrait"))
		if hud.boss_actor != mob: return
		hud.update_boss_hp(value)
		if value == 0:
			for other in get_tree().get_nodes_in_group("fighter_targets"):
				if other != mob and other.boss and other.hp > 0 and other.has_meta("hud_portrait"):
					hud.show_boss(other,other.get_meta("hud_portrait"))
					break)

func _open_abyss(at: Vector2) -> void:
	if abyss_hp <= 0 or Journey.room != abyss_room: return
	abyss_hp = 0
	music_encounter = "abyss"
	battle_music_changed.emit()
	TownQuests.record_event("seal")
	cleared_rooms.erase(Journey.room)
	var formation := Formation.new(player.floor_bounds,get_tree().get_nodes_in_group("dungeon_cover"))
	formation.avoid(player.position,Vector2(65,32))
	if is_instance_valid(vent): formation.avoid(vent.position,Vent.PLATE+Vector2(8,7))
	if is_instance_valid(briars) and briars.state != Brambles.State.ASH: formation.avoid(briars.position,Brambles.RADIUS)
	for enemy in get_tree().get_nodes_in_group("fighter_targets"): formation.occupied.append(enemy.position)
	var center: Vector2 = player.floor_bounds.get_center()
	var spots := PackedVector2Array()
	var terrain_count := formation.obstacles.size()
	for preferred: Vector2 in [at.lerp(center,0.35),center+Vector2(-275,-24),center+Vector2(275,24)]:
		var point := formation.place_enemy(preferred)
		if not point.is_finite():
			# A crowded room can give up the wide visual spacing while retaining safe feet.
			formation.obstacles.resize(terrain_count)
			point = formation.place_enemy(preferred)
		spots.append(point)
		formation.avoid(point,Vector2(153,player.floor_bounds.size.y))
	_spawn_abyss_fiend(spots[0])
	var pool: Array[Dictionary] = []
	for data: Dictionary in Journey.DUNGEONS:
		if data.get("solo_final",false) and data.scene == scene_file_path: continue
		pool.append({"source":data,"elemental":false})
		if data.has("element_kind"): pool.append({"source":data,"elemental":true})
	pool.shuffle()
	for i in 2:
		var card := pool[i]
		if card.elemental: _spawn_elemental(spots[i+1],card.source)
		else: _spawn(spots[i+1],8,true,false,card.source)
	for point in spots:
		FlashFx.spawn(self,5,point+Vector2.UP*32,1,1.8,0.32,Color("#de9fff"))
	_sound(GONG_SOUND,-6)
	shake(4.0,0.22)
	_update_gate()

func _spawn_abyss_fiend(at: Vector2) -> void:
	var mob = ENEMY.instantiate()
	mob.species = "abyss_fiend"
	mob.title = "深渊裂爪"
	mob.prey = player
	mob.navigation = cover_navigation
	mob.bounds = player.floor_bounds
	mob.position = at
	mob.face = 1 if at.x < player.position.x else -1
	mob.max_hp = roundi(Journey.DUNGEONS[Journey.dungeon].hp * 2.8 * Journey.TIERS[Journey.difficulty].hp)
	mob.melee_reach = 91
	mob.speed = 104
	mob.pace = 0.9
	mob.set_meta("hit_height",126.0)
	mob.set_meta("hit_radius",32.0)
	var clips: SpriteFrames = load("res://art/journey/motions/abyss_fiend/actions.tres")
	var body: Sprite2D = mob.get_node("Body")
	body.texture = clips.get_frame_texture(&"idle",0)
	body.scale = Vector2.ONE
	body.flip_h = mob.face > 0
	$Actors.add_child(mob)
	_bind_combat(mob)

func _number_height(mob: Node2D) -> float:
	var body: Sprite2D = mob.art
	return clampf(mob.motion.resting_texture.get_height()*body.scale.y*0.72,32,172)

func _bind_combat(mob: Node2D) -> void:
	living += 1
	mob.driven_landing.connect(_driven_landing.bind(mob))
	mob.slammed.connect(func(direction: int, amount: int):
		var center: Vector2 = mob.global_position+Vector2(0,-mob.air_elevation)
		FlashFx.spawn(self,5,center+Vector2(direction*12,-25),direction,1.3,0.15,Color("#ffd398"))
		if amount > 0:
			var caption := "撞柱反弹 %d" if mob.wall_rebound else "撞击 %d"
			hud.show_world_number(center+Vector2(-24,-78),caption % amount,Color("#ffd398"))
		_sound(HEAVY,-9.0)
		shake(3.4,0.11))
	mob.throw_clash.connect(_on_rush_clash.bind(mob,true))
	mob.struck.connect(func(amount: int):
		plates.hit(mob)
		contact(amount, mob.sway_dir)
		hud.record_hit(amount,mob.to_global(Vector2(mob.pull_x,-mob.air_elevation)),mob.strike_flags,_number_height(mob))
		if mob.ward_flash > 0 and not ward_hint_shown and mob._is_warded():
			ward_hint_shown = true
			hud.show_world_number(ward.global_position+Vector2(-58,-96),"阵内减伤 · 击碎星晶",Ward.LIGHT)
		Journey.best_combo = maxi(Journey.best_combo,hud.combo))
	mob.technique_hit.connect(_on_technique_hit)
	mob.bleed_tick.connect(func(amount: int): hud.show_world_number(mob.global_position+Vector2(mob.pull_x+14,-mob.air_elevation-_number_height(mob)+18),str(amount),Color("#ff9b81")))
	mob.counter_swing.connect(_swing.bind(mob))
	mob.rush_contact.connect(func(origin_x: float): _hurt(origin_x, false, false))
	mob.fallen.connect(_fallen.bind(mob))

func _king_slam(at: Vector2) -> void:
	var floor_wave := ColorRect.new()
	floor_wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_wave.position = player.floor_bounds.position
	floor_wave.size = player.floor_bounds.size
	floor_wave.z_index = -1
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://effects/royal_quake.gdshader")
	ink.set_shader_parameter("started",PixelClock.seconds)
	ink.set_shader_parameter("floor_size",floor_wave.size)
	ink.set_shader_parameter("impact",at-floor_wave.position)
	floor_wave.material = ink
	add_child(floor_wave)
	floor_wave.create_tween().tween_interval(0.48).finished.connect(floor_wave.queue_free)
	landing_feedback(at,Vector2(245,68),Color("#edc38a"))
	EnemyAttackFx.spawn_burst(self, at, Vector2(245, 68), Color("#ffbe5c"), 3)
	shake(9.0,0.32)
	if player.elevation <= 0.0 or player.action == &"dodge":
		_hurt(at.x,true,true,Callable(),false,false,true)

func _summon_royal_guards(king: Borodin) -> void:
	var formation := Formation.new(player.floor_bounds,get_tree().get_nodes_in_group("dungeon_cover"))
	formation.arrival = player.position
	for target in get_tree().get_nodes_in_group("fighter_targets"):
		formation.occupied.append(target.position)
	for offset: Vector2 in [Vector2(-180,-38),Vector2(180,-38),Vector2(-110,48),Vector2(110,48)]:
		var at := formation.place_enemy(king.position+offset)
		if not at.is_finite(): continue
		var guard = ENEMY.instantiate()
		guard.species = "hollow_guard"
		guard.title = "王陵近卫"
		guard.prey = player
		guard.bounds = player.floor_bounds
		guard.navigation = cover_navigation
		guard.max_hp = roundi(36 * Journey.TIERS[Journey.difficulty].hp)
		guard.speed = 92
		guard.pace = 0.9
		guard.lane = signf(offset.y)*15
		guard.position = at
		guard.face = 1 if player.position.x > at.x else -1
		guard.set_meta("hit_height",ROYAL_GUARD_HEIGHT)
		guard.set_meta("hit_radius",ROYAL_GUARD_HEIGHT * 0.27)
		guard.body_size_multiplier = ROYAL_GUARD_HEIGHT / 75.0
		var body: Sprite2D = guard.get_node("Body")
		body.texture = preload("res://art/journey/hollow_guard.png")
		body.scale = Vector2.ONE * ROYAL_GUARD_HEIGHT/body.texture.get_height()
		body.offset = Vector2(0,-body.texture.get_height()*0.5)
		body.flip_h = guard.face > 0
		$Actors.add_child(guard)
		body.material.set_shader_parameter("plain_steel",true)
		_bind_combat(guard)
	_update_gate()

func _summon_skeletons(count: int, sword: Node2D) -> void:
	if Journey.changing or sword.dead: return
	var formation := Formation.new(player.floor_bounds,get_tree().get_nodes_in_group("dungeon_cover"))
	formation.arrival = player.position
	var remaining := 6
	for target in get_tree().get_nodes_in_group("fighter_targets"):
		formation.occupied.append(target.position)
		if target.get_meta("skeleton_master",0) == sword.get_instance_id(): remaining -= 1
	var positions := [Vector2(-176,-40),Vector2(176,36),Vector2(-132,48),Vector2(132,-48),Vector2(242,-16)]
	for i in mini(count,remaining):
		var at := formation.place_enemy(sword.position+positions[i])
		if not at.is_finite(): continue
		var soldier = ENEMY.instantiate()
		soldier.species = "necrotic_skeleton"
		soldier.title = "死灵骷髅"
		soldier.prey = player
		soldier.bounds = player.floor_bounds
		soldier.navigation = cover_navigation
		soldier.max_hp = roundi(32*Journey.TIERS[Journey.difficulty].hp)
		soldier.speed = 92+i*3
		soldier.pace = 0.9+i*0.13
		soldier.lane = signf(positions[i].y)*15
		soldier.position = at
		soldier.face = 1 if player.position.x > at.x else -1
		soldier.set_meta("skeleton_master",sword.get_instance_id())
		soldier.set_meta("hit_height",100.0)
		soldier.set_meta("hit_radius",24.0)
		var body: Sprite2D = soldier.get_node("Body")
		body.texture = preload("res://art/journey/necrotic_skeleton.png")
		body.scale = Vector2.ONE*100.0/body.texture.get_height()
		body.offset = Vector2.UP*body.texture.get_height()*0.5
		body.flip_h = soldier.face > 0
		$Actors.add_child(soldier)
		_bind_combat(soldier)
		soldier.modulate.a = 0.12
		soldier.create_tween().tween_property(soldier,"modulate:a",1.0,0.40)
		preload("res://effects/apophis_fx.gd").wave(soldier,Vector2.ZERO,Vector2(40,16),0.42)
	_update_gate()

func _summon_clockworks(boss: Node2D) -> void:
	if Journey.changing or boss.dead: return
	var formation := Formation.new(player.floor_bounds,get_tree().get_nodes_in_group("dungeon_cover"))
	formation.arrival = player.position
	for target in get_tree().get_nodes_in_group("fighter_targets"):
		formation.occupied.append(target.position)
	for side in [-1,1]:
		var mob = CLOCKWORK.instantiate()
		mob.species = "clockwork"
		mob.summoner = boss
		mob.title = "机械发条爬兵"
		mob.max_hp = roundi(46 * Journey.TIERS[Journey.difficulty].hp)
		mob.speed = 112
		mob.melee_reach = 68
		mob.pace = 0.75
		mob.lane = side*12
		mob.bounds = player.floor_bounds
		mob.navigation = cover_navigation
		mob.prey = player
		var at := formation.place_enemy(boss.position+Vector2(side*99,side*30))
		if not at.is_finite():
			mob.free()
			continue
		mob.position = at
		mob.face = 1 if player.position.x > mob.position.x else -1
		var body: Sprite2D = mob.get_node("Body")
		body.flip_h = mob.face > 0
		body.scale = Vector2.ONE * 52.0 / body.texture.get_height()
		body.offset = Vector2(0,-body.texture.get_height()*0.5)
		mob.add_to_group("clockwork_summons")
		$Actors.add_child(mob)
		_bind_combat(mob)
		FlashFx.spawn(self,5,mob.global_position+Vector2(0,-16),side,1.1,0.2,Color("#ffd184"))
	_update_gate()
	hud.show_world_number(boss.global_position+Vector2(-82,-130),"将亮芯爬兵抛向机械牛",Color("#ffd477"))
	_sound(preload("res://art/sfx/chain_catch.wav"),-8)

func _wire_set(wire: Wire) -> void:
	_sound(preload("res://art/sfx/root_creak.wav"),-13)
	if not wire_hint_shown:
		wire_hint_shown = true
		hud.show_world_number(wire.global_position+Vector2(-65,-53),"绊索 · J 斩断 / 空格 跃过",Wire.TWINE)
	wire.cut.connect(func():
		_sound(FENCE_SNAP,-11)
		hud.show_world_number(wire.global_position+Vector2(-29,-51),"绊索斩断",Wire.TWINE))
	wire.tripped.connect(func(body: Node2D):
		_sound(preload("res://art/sfx/chain_catch.wav"),-12)
		var direction := 1 if body.global_position.x >= wire.global_position.x else -1
		FlashFx.spawn(self,5,wire.global_position-Vector2(0,12),direction,1.1,0.16,Wire.TWINE)
		if body == player:
			_hurt(wire.global_position.x,true,false)
		else:
			body.receive_cart_hit(12,direction)
			if scene_file_path in [Journey.DUNGEONS[0].scene,Journey.PUPPET_SCENE]:
				_bounty(dungeon_index)
			if not body.dead: body.opening_left = maxf(body.opening_left,0.9)
			hud.show_world_number(body.global_position+Vector2(-29,-95),"绊倒 12",Wire.TWINE))

func _bounty(site: int) -> void:
	if Journey.complete_bounty(site):
		hud.show_world_number(player.global_position+Vector2(-63,-143),"悬赏达成 · 翻牌 +%d" % Journey.bounty_value(Journey.difficulty),Color("#ffe1a1"))

func _call_reinforcements() -> void:
	if Journey.changing or living == 0: return
	var formation := Formation.new(player.floor_bounds,get_tree().get_nodes_in_group("dungeon_cover"))
	formation.arrival = player.position
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		formation.occupied.append(mob.position)
	if is_instance_valid(vent): formation.avoid(vent.position,Vent.PLATE+Vector2(8,7))
	if is_instance_valid(briars) and briars.state != Brambles.State.ASH: formation.avoid(briars.position,Brambles.RADIUS)
	var floor_area: Rect2 = player.floor_bounds
	var entry := floor_area.end.x-33 if player.position.x < floor_area.get_center().x else floor_area.position.x+33
	for i in 2:
		var at := formation.place_enemy(Vector2(entry,floor_area.position.y+33+i*58))
		_spawn(at,8+i,false)
		FlashFx.spawn(self,1,at+Vector2(0,-19),1,1.3,0.23,Gong.BRASS)
	_sound(GONG_SOUND,-9.0)
	hud.show_world_number(gong.global_position+Vector2(-41,-83),"援兵到场 ×2",Gong.BRASS)
	_update_gate()

func _send_wisp(ally: Node2D, healer: Specialist) -> void:
	var wisp := Wisp.new()
	wisp.hero = player
	wisp.patient = ally
	wisp.position = healer.position
	$Actors.add_child(wisp)
	_sound(MEND_BELL,-14.0)
	if not mend_hint_shown:
		mend_hint_shown = true
		hud.show_world_number(healer.global_position+Vector2(-42,-114),"迎面 H 截取",Wisp.JADE)
	wisp.delivered.connect(func(target: Node2D, amount: int):
		hud.show_world_number(target.global_position+Vector2(-24,-79),"回复 +%d" % amount,Wisp.JADE))
	wisp.intercepted.connect(func():
		if is_instance_valid(healer) and not healer.dead: healer.last_heal_stolen = true
		var gained := mini(6,Journey.MAX_HP-Journey.hp)
		Journey.hp += gained
		hud.hp_value = Journey.hp
		player.guard_flash = player.GUARD_FLASH_TIME
		var label := "截取 +%d" % gained if gained else "截取成功"
		hud.show_world_number(player.global_position+Vector2(-28,-94),label,Wisp.JADE)
		FlashFx.spawn(self,5,player.global_position+Vector2(0,-42),player.facing,1.25,0.16,Wisp.JADE)
		_sound(MEND_BELL,-8.0))

func _on_rush_clash(ally: Node2D,damage: int,impact: int,runner: Node2D,thrown := false) -> void:
	var message := "冲撞 %d" % damage if damage else "冲锋受阻"
	if thrown: message = "抛投撞击 %d" % damage
	var ink := Color("#ffc991")
	var point := ally.global_position+Vector2(0,-36)
	var sound := HEAVY
	if thrown and runner is Clockwork and runner.jam_motor(ally):
		message = "齿轮卡死 · 破绽"
		ink = Color("#ffdb81")
	elif impact == runner.ChargeImpact.BRACED:
		message = "架盾挡投" if thrown else "盾挡冲锋"
		ink = Color("#b3eff9")
		point.x += ally.face*23
		sound = GUARD
	elif impact == runner.ChargeImpact.SHIELD_BROKEN:
		message = "冲撞破盾 %d" % damage
		ink = Color("#ffe396")
	hud.show_world_number(ally.global_position+Vector2(-28,-95),message,ink)
	FlashFx.spawn(self,5,point,runner.face,1.45,0.18,ink)
	_sound(sound,-9.0)
	shake(2.8,0.1)

func _on_shield_contact(broken: bool, mob: Node2D) -> void:
	plates.hit(mob)
	var message := "破盾" if broken else "盾挡"
	if not broken:
		if not shield_hint_shown:
			message = "绕背或 Z 破盾" if mob.is_covering_escort() else "盾挡 · Z 可破盾"
			shield_hint_shown = true
		_sound(GUARD,-9.0)
	hud.show_world_number(mob.global_position+Vector2(-28,-104),message,Color("#ffcc7e") if broken else Color("#a9e6ed"))

func _on_technique_hit(flags: int) -> void:
	var before := Journey.technique_points()
	if flags & Combat.Technique.COUNTER:
		Journey.counter_hits += 1
	if flags & Combat.Technique.BACK:
		Journey.back_hits += 1
	if flags & Combat.Technique.AERIAL:
		Journey.aerial_hits += 1
	hud.show_technique(flags)
	if Journey.technique_points() > before:
		_show_technique_gain(Journey.technique_points()-before)

func _scored_parry() -> void:
	Journey.perfect_guards += 1
	if Journey.perfect_guards == 1: _show_technique_gain(Journey.FIRST_TECHNIQUE_POINTS)

func _witnessed_parry(attacker: Node2D) -> void:
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var nearest := 140.0
	var witness: Node2D
	var step := Vector2.ZERO
	for ally in get_tree().get_nodes_in_group("fighter_targets"):
		if ally == attacker or not (ally is Footman or ally.flanker): continue
		var distance: float = ally.position.distance_to(attacker.position)
		if distance > nearest: continue
		var spot: Vector2 = ally.wary_step_from(attacker.position,covers)
		if spot.is_finite():
			nearest = distance
			witness = ally
			step = spot
	if witness: witness.take_wary_step(step)

func _show_technique_gain(points: int) -> void:
	hud.show_world_number(player.global_position+Vector2(-45,-130),"技巧评分 +%d" % points,Color("#ffdf88"))

func _hammer_wave(smith: Smith) -> void:
	if Journey.changing: return
	var wave := AnvilWave.new()
	wave.position = smith.position
	wave.facing = smith.face
	wave.target = player
	var boundary := smith.bounds.end.x if smith.face > 0 else smith.bounds.position.x
	wave.remaining = minf(wave.remaining,absf(boundary-smith.position.x))
	wave.touched.connect(func(from_x: float): _hurt(from_x,false,false))
	$Actors.add_child(wave)
	FlashFx.spawn(self,5,smith.position+Vector2(smith.face*30,-3),smith.face,1.2,0.15,Smith.COPPER)
	_sound(Smith.CLANG,-11.0)
	shake(2.8,0.12)

func _swing(heavy: bool, mob: Node2D) -> void:
	if Journey.changing:
		return
	if mob is Borodin:
		mob.release_command(heavy)
		return
	if mob.has_method("release_sweep") and mob.release_sweep(): return
	if heavy and mob.has_method("release_rite"):
		mob.release_rite()
		return
	if mob is ElementBoss:
		mob.release_spell()
		return
	if mob.has_method("release_blink") and mob.release_blink(): return
	if is_instance_valid(mob.marked_attack):
		var mark: MarkedAttack = mob.marked_attack
		mob.marked_attack = null
		mark.source = mob.global_position
		mark.launched = true
		mark.landed.connect(_marked_impact.bind(mark,mob.get_instance_id()))
		if mark.kind == MarkedAttack.Kind.FROST:
			# Exit the line that the approaching hero committed to.
			mob.cast_sidestep_y = clampf(player.position.y+(58 if player.position.y < mob.bounds.get_center().y else -58),mob.bounds.position.y,mob.bounds.end.y)
			mob.cast_sidestep_left = 0.6
		return
	if mob is Footman and mob.supply_swing:
		mob.release_supply_swing()
		return
	if mob is StarBoss and is_instance_valid(mob.loom): return
	if mob is Diver and mob.dive!=Diver.Dive.READY: return
	if mob is Shade and mob.feint != Shade.Feint.NONE:
		mob.release_feint()
		return
	if mob is Smith or mob.charger or (mob.species == "headless_ride" and mob.rush_left > 0) or (mob.swing_clip == &"cast" and not mob.caster):
		return
	if mob.caster and not mob.ordinary_swing():
		var bolt := BOLT.new()
		bolt.caster_id = mob.get_instance_id()
		bolt.target = player
		bolt.position = mob.position
		bolt.source_x = mob.position.x
		bolt.direction = mob.aim
		bolt.tint = Journey.DUNGEONS[Journey.dungeon].glow
		match mob.species:
			"mourning_statue":
				bolt.tint = Color("#bbabd8")
			"mirror_pallbearer":
				bolt.tint = Color("#ffb474")
			"jade_magnet":
				bolt.tint = Color("#8cf1b3")
			"tomb_moth":
				bolt.speed = 156.0
				bolt.acceleration = 76.0
				bolt.tint = Color("#93c9ff")
			"court_pistol", "court_iris":
				bolt.tracer = true
				bolt.speed = 340.0
				bolt.tint = Color("#ffd78a")
			"court_medium", "court_grin", "court_oracle":
				bolt.tint = Color("#e8c88c") if mob.species == "court_medium" else Color("#ce96d1")
			"grave_bow":
				bolt.speed = 315.0
				bolt.tint = Color("#b5d67a")
			"crypt_wraith":
				bolt.speed = 120.0
				bolt.acceleration = 110.0
				bolt.tint = Color("#79ffde")
			"lantern_toad":
				bolt.speed = 132.0
				bolt.acceleration = 86.0
				bolt.tint = Color("#90ffdb")
			"cap_hexer":
				bolt.speed = 148.0
				bolt.life = 2.2
				bolt.tint = Color("#c2e67a")
			"sand_moth":
				bolt.speed = 260.0
				bolt.life = 1.3
				bolt.tint = Color("#e7ceff")
			"coral_hippo":
				bolt.speed = 115.0
				bolt.acceleration = 112.0
				bolt.tint = Color("#ffac8c")
			"tide_lamp_jelly":
				bolt.speed = 132.0
				bolt.acceleration = 88.0
				bolt.tint = Color("#9fdaed")
		mob.arm_bolt(bolt)
		if bolt.breach_id and not mob.aiming_valve:
			bolt.breached.connect(func(at: Vector2):
				_sound(FENCE_SNAP,-8)
				FlashFx.spawn(self,5,at+Vector2.UP*23,1,1.2,0.16,BOLT.BREACH_COLOR))
		var flash_at: Vector2 = mob.global_position + Vector2(float(mob.face) * 24.0, -50.0)
		var muzzle: Vector2 = mob.motion.contact_point(Vector2.INF, mob.face)
		if muzzle.is_finite():
			var relative: Vector2 = $Actors.to_local(muzzle) - bolt.position
			bolt.launch_step.x = relative.x
			bolt.launch_height_offset = relative.y - BOLT.FLIGHT_OFFSET.y
			flash_at = muzzle
		$Actors.add_child(bolt)
		FlashFx.spawn(self, 2, flash_at, mob.face, 0.62, 0.13, bolt.tint)
		bolt.touched.connect(_bolt_contact.bind(bolt))
		bolt.returned_hit.connect(_returned_bolt_hit)
		bolt.ally_hit.connect(_stray_bolt_hit)
		bolt.shielded.connect(_bolt_shielded)
		return
	if heavy and mob.boss:
		var boss_glow: Color = Journey.DUNGEONS[Journey.dungeon].glow
		var slam_at: Vector2 = mob.signature.global_position if is_instance_valid(mob.signature) else mob.global_position
		EnemyAttackFx.spawn_burst(self, slam_at, Vector2(126.0, 46.0), boss_glow, 3)
		FlashFx.spawn(self, 6, slam_at + Vector2(float(mob.face) * 38.0, -28.0), mob.face, 1.32, 0.18, boss_glow)
		play_enemy_swing(true)
		if mob.signature.kind == mob.Pattern.Kind.FURNACE:
			for screen in mob.signature.flame.receivers:
				var contact_at: Vector2 = screen.global_position-Vector2(mob.face*screen.HALF.x,15)
				FlashFx.spawn(self,5,contact_at,mob.face,1.05,0.18,Color("#ffce88"))
				if screen.hp <= 0: _sound(FENCE_SNAP,-8)
		var ground_wave: bool = mob.signature.kind in [mob.Pattern.Kind.ROOTS,mob.Pattern.Kind.BELL]
		if (ground_wave and player.elevation > 0.0) or not mob.signature.contains_point(player.global_position):
			if mob.answer_inner_dodge(): return
			if mob.signature.kind == mob.Pattern.Kind.FURNACE:
				var cover: Node2D = mob.signature.flame.blocker_at(mob.signature.to_local(player.global_position))
				if cover:
					var message := "石柱挡焰"
					if cover.barricade: message = "木栅烧穿" if cover.hp <= 0 else "木栅挡焰"
					else: mob.remember_pillar(cover)
					hud.show_world_number(cover.global_position+Vector2(-32,-70),message,Color("#b8eee0"))
			mob.expose_opening()
			return
		if grace <= 0 and player.action == &"dodge" and player.elapsed < player.PRECISE_BACKSTEP_TIME:
			mob.expose_opening()
			if mob.opening_left > 0:
				if player.backstep_counter == player.BackstepCounter.NONE:
					player.backstep_counter = player.BackstepCounter.READY
				hud.show_world_number(player.global_position+Vector2(-35,-92),"闪过重击",Color("#a8eeff"))
			return
	else:
		var reaches: bool = mob.melee_reaches(player.global_position,player.elevation)
		var obstacle: Node2D = Combat.first_cover(get_tree().get_nodes_in_group("dungeon_cover"),mob.global_position,player.global_position) if reaches else mob.blade_obstacle()
		if obstacle:
			if mob.ordinary_swing(): _strike_obstacle(mob,obstacle)
			return
		var slash_color: Color = Journey.DUNGEONS[Journey.dungeon].glow if mob.boss else Color("#ff724f")
		var torso := float(mob.get_meta("hit_height",88.0 if mob.boss else 68.0))*0.50
		var forward := float(mob.get_meta("hit_radius",28.0))*1.25
		var fx_off := Vector2(mob.pull_x+mob.face*forward,-mob.air_elevation-torso)
		var edge: Vector2 = mob.motion.melee_contact(mob.global_position + fx_off, mob.face, mob.swing_contact)
		EnemyAttackFx.spawn_melee_slash(mob, edge, mob.face, mob.melee_reach, slash_color, heavy or mob.boss)
		play_enemy_swing(heavy or mob.boss)
		if not reaches: return
		if grace <= 0 and mob.ordinary_swing() and try_parry(mob):
			_scored_parry()
			_witnessed_parry(mob)
			return
	var light_root: bool = mob.boss and mob.root_step in [1,2]
	var melee: bool = mob.ordinary_swing()
	var back_hit: bool = melee and mob.flanker and player.elevation==0 and (mob.position.x-player.position.x)*player.facing < -8
	var damaged := _hurt(mob.position.x,heavy and mob.boss and not light_root,mob.boss and not light_root,mob.met_guard if mob is Footman else Callable(),true,melee)
	if damaged and back_hit and player.action==&"hurt" and Journey.hp>0: mob.landed_back_hit()

func _strike_obstacle(mob: Node2D, obstacle: Node2D) -> void:
	var power := roundi(Journey.DUNGEONS[Journey.dungeon].damage*Journey.TIERS[Journey.difficulty].damage)
	var at := obstacle.global_position+Vector2(-mob.face*obstacle.HALF.x,-24)
	var lights_fuse: bool = obstacle is Keg and not obstacle.burning
	obstacle.strike(power,mob.face)
	FlashFx.spawn(self,5,at,mob.face,1.0,0.13,Color("#ffce91"))
	if lights_fuse:
		if mob is Footman: mob.flee_lit_keg(obstacle)
		hud.show_world_number(obstacle.global_position+Vector2(-35,-59),"引信点燃",Color("#ffc17b"))
	elif obstacle is SporeCap or obstacle is AnsweringBell:
		return # These props play their own contact sound.
	elif obstacle.hp<=0:
		_sound(FENCE_SNAP,-12)
	else:
		_sound(LIGHT if obstacle.barricade else GUARD,-14)

func _bolt_contact(origin_x: float, bolt: BOLT) -> void:
	if Journey.changing or grace > 0 or Journey.hp <= 0: return
	if player.try_timed_guard(origin_x):
		_reflect_bolt(bolt)
	else:
		_hurt(origin_x,false,false)

func _elemental_contact(origin_x: float, blockable: bool, spell: ElementSpell) -> void:
	if Journey.changing or grace > 0 or Journey.hp <= 0: return
	if spell.kind != ElementSpell.Kind.FIREBALL or not player.try_timed_guard(origin_x):
		spell.hurt_hero = _hurt(origin_x,false,true,Callable(),blockable)
		return
	var shooter_id := spell.shooter.get_instance_id()
	_launch_return(ReturnedFireball.new(),spell.global_position,spell.direction,ElementSpell.FIREBALL_SPEED,
		shooter_id,_returned_bolt_hit.bind(shooter_id),"飞弹反击")

func _launch_return(bolt: BOLT, at: Vector2, incoming: Vector2, speed: float, shooter_id: int, hit: Callable, caption: String) -> void:
	bolt.caster_id = shooter_id
	bolt.direction = incoming
	bolt.target = player
	bolt.position = $Actors.to_local(at)
	bolt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	$Actors.add_child(bolt)
	bolt.shielded.connect(_bolt_shielded)
	bolt.returned_hit.connect(hit)
	_reflect_bolt(bolt,caption)
	bolt.speed = speed

func _storm_impact(spell: ElementSpell) -> void:
	if Journey.changing or living<=0: return
	var radius: Vector2 = ElementSpell.RADII[spell.kind]
	var power := roundi(2*Journey.DUNGEONS[Journey.dungeon].damage*Journey.TIERS[Journey.difficulty].damage)
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = mob.global_position+Vector2(mob.pull_x,0)
		if mob.air_elevation>ElementSpell.HEIGHT[spell.kind] or ((feet-spell.global_position)/radius).length_squared()>1: continue
		var damage := mini(power,mob.hp)
		mob.receive_cart_hit(damage,1 if feet.x>=spell.global_position.x else -1)
		var caption := "引雷 %d" % damage
		if mob==spell.shooter and not mob.dead:
			mob.recovery_left = 0
			mob.expose_opening()
			caption = "雷击失衡 %d" % damage
		hud.show_world_number(mob.global_position+Vector2(-36,-85),caption,Color("#fff0aa"),18)

func _reflect_bolt(bolt: BOLT, caption := "飞弹反击") -> void:
	_scored_parry()
	bolt.reflect()
	_sound(REFLECT_SOUND,-6.0)
	FlashFx.spawn(self,5,bolt.global_position+Vector2(0,-48),player.facing,1.5,0.2,bolt.tint)
	hud.show_world_number(player.global_position+Vector2(-20,-103),caption,bolt.tint)

func _bolt_shielded(guard: Node2D, returned: bool) -> void:
	var at := guard.global_position+Vector2(guard.face*23,-42)
	FlashFx.spawn(self,5,at,guard.face,1.35,0.16,Color("#c2efff"))
	_sound(GUARD,-7)
	hud.show_world_number(guard.global_position+Vector2(-39,-101),"回弹震盾 · 破绽" if returned else "盾挡飞弹",Color("#c2efff"))

func _returned_bolt_hit(enemy: Node2D, facing: int, fire_mage_id := 0) -> void:
	if Journey.changing: return
	var power := roundi(Journey.DUNGEONS[Journey.dungeon].damage*2*Journey.TIERS[Journey.difficulty].damage)
	enemy.receive_hit(power,facing,0.0,false)
	if enemy.dead: return
	if enemy is ElementBoss and enemy.get_instance_id() == fire_mage_id:
		enemy.struck_by_own_fireball()
		hud.show_world_number(enemy.global_position+Vector2(-31,-125),"火球反噬",Color("#ffc879"))
	if enemy.caster:
		enemy.wary_of_reflection = true

func _stray_bolt_hit(enemy: Node2D, facing: int) -> void:
	if Journey.changing: return
	var power := roundi(Journey.DUNGEONS[Journey.dungeon].damage*Journey.TIERS[Journey.difficulty].damage)
	enemy.receive_cart_hit(power,facing)
	hud.show_world_number(enemy.global_position+Vector2(-30,-92),"误伤 %d" % power,Color("#c7e9d7"))
	FlashFx.spawn(self,5,enemy.global_position+Vector2(0,-48),facing,1.15,0.14,Color("#c7e9d7"))
	_sound(LIGHT,-12.0)

func _marked_impact(mark: MarkedAttack, thrower_id: int) -> void:
	if Journey.changing or living <= 0: return
	var stone := mark.kind == MarkedAttack.Kind.STONE
	if stone:
		if grace <= 0 and Journey.hp > 0 and mark.hits_player(player.global_position,player.elevation) and player.try_timed_guard(mark.source.x):
			var incoming := mark.source.direction_to(mark.global_position)
			mark.hide()
			mark.queue_free()
			_launch_return(ReturnedStone.new(),mark.global_position,incoming,415.0,thrower_id,
				_returned_stone_hit.bind(thrower_id),"弹石反击")
			return
		_sound(preload("res://art/sfx/body_landing.wav"),-12)
		for ally in get_tree().get_nodes_in_group("fighter_targets"):
			if ally.get_instance_id() == thrower_id or not mark.contains(ally.global_position+Vector2(ally.pull_x,0),ally.air_elevation): continue
			var amount := mini(9,ally.hp)
			ally.receive_cart_hit(amount,1 if ally.position.x >= mark.source.x else -1)
			hud.show_world_number(ally.global_position+Vector2(-26,-64),"落石 %d" % amount,Color("#ffd69b"))
	else:
		_sound(REFLECT_SOUND if mark.kind == MarkedAttack.Kind.FROST else preload("res://art/sfx/bramble_burn.wav"),-13)
	if living > 0 and mark.hits_player(player.global_position,player.elevation):
		_hurt(mark.source.x,false,false,Callable(),stone)

func _returned_stone_hit(enemy: Node2D, facing: int, thrower_id: int) -> void:
	if Journey.changing: return
	enemy.receive_hit(18,facing,0,false)
	if enemy is Footman and enemy.get_instance_id() == thrower_id and not enemy.dead:
		enemy.met_guard()

func _hurt(origin_x: float, knockdown: bool, boss_hit: bool, on_block := Callable(), blockable := true, melee := false, ground_quake := false) -> bool:
	if grace > 0 or Journey.changing or Journey.hp <= 0:
		return false
	var hit_height: float = player.elevation
	if not player.take_hit(origin_x,knockdown,on_block,blockable,melee,ground_quake):
		return false
	var damage := roundi(Journey.DUNGEONS[Journey.dungeon].damage * (2 if boss_hit else 1) * Journey.TIERS[Journey.difficulty].damage * Journey.debug_enemy_damage)
	_apply_player_damage(damage,origin_x,hit_height,knockdown)
	return true

func _guard_reflected(damage: int, source_x: float) -> void:
	if grace > 0 or Journey.changing or Journey.hp <= 0 or Journey.debug_god_mode or player.action == &"awaken2": return
	_apply_player_damage(damage,source_x,player.elevation,false,"反伤 ")

func _apply_player_damage(damage: int, origin_x: float, hit_height: float, knockdown: bool, label := "") -> void:
	Journey.hits_taken += 1
	Journey.hp = maxi(0, Journey.hp - damage)
	hud.hp_value = Journey.hp
	hud.show_world_number(player.global_position+Vector2(0,-120), label + "-%d" % damage, Color("#ff9292"),27)
	grace = 0.85
	hurt_feedback(knockdown)
	if Journey.hp == 0:
		$Interface/DungeonPause.begin_defeat()
		player.fall_in_battle(origin_x,hit_height)

func _revived() -> void:
	grace = REVIVE_PROTECTION
	player.rise_after_revive()
	hud.hp_value = Journey.hp
	FlashFx.spawn(self,5,player.global_position+Vector2(0,-45),player.facing,1.5,0.3,Color("#ffdf85"))
	_sound(MEND_BELL,-7.0)
	hud.show_world_number(player.global_position+Vector2(-55,-120),"复活 · 3 秒无敌",Color("#ffe8a9"))

func _vent_released() -> void:
	if Journey.changing or living == 0:
		return
	if vent.contains_feet(player.global_position,player.elevation):
		_hurt(vent.global_position.x,false,false)
		if Journey.changing:
			return
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = mob.global_position + Vector2(mob.pull_x,0)
		if vent.contains_feet(feet,mob.air_elevation):
			var amount := ceili(mob.max_hp*0.32)
			mob.receive_vent_hit(amount)
			hud.show_world_number(mob.global_position+Vector2(-20,-76),"喷发 %d" % amount,Color("#9ce5ee") if vent.steam else Color("#ffbd6c"))

func _wet_briars() -> bool:
	return is_instance_valid(sluice) and sluice.phase == Sluice.Phase.FLOWING and briars.overlaps_heat(sluice.global_position,Sluice.RADIUS)

func _ignite_briars(center: Vector2, extent: Vector2) -> void:
	if Journey.changing or living == 0 or not is_instance_valid(briars) or briars.state != Brambles.State.GREEN: return
	if not briars.overlaps_heat(center,extent) or _wet_briars(): return
	briars.ignite()
	burnt_rooms.append(Journey.room)
	if not fire_hint_shown:
		fire_hint_shown = true
		hud.show_world_number(briars.global_position+Vector2(-56,-44),"荆棘着火 · 脱离火圈",Brambles.HEAT)

func _douse_briars() -> void:
	if is_instance_valid(briars) and briars.state in [Brambles.State.SMOLDER,Brambles.State.BURNING] and _wet_briars():
		briars.extinguish()
		hud.show_world_number(briars.global_position+Vector2(-24,-38),"水流灭火",Color("#afe9dc"))

func _briar_pulse() -> void:
	if Journey.changing or living == 0: return
	if player.ha_enabled: briars.sound.play()
	if briars.touches(player.global_position,player.elevation):
		_hurt(briars.global_position.x,false,false)
	if Journey.changing: return
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		if briars.touches(mob.global_position+Vector2(mob.pull_x,0),mob.air_elevation):
			var damage := ceili(mob.max_hp*0.12)
			mob.receive_vent_hit(damage)
			hud.show_world_number(mob.global_position+Vector2(-23,-71),"灼烧 %d" % damage,Brambles.HEAT)

func _quench_swept() -> void:
	if Journey.changing or living <= 0: return
	if is_instance_valid(vent) and quench_tank.crosses(vent,vent.global_position) and vent.quench():
		hud.show_world_number(vent.global_position+Vector2(-31,-46),"火口冷却",QuenchTank.FOAM)
	if quench_tank.crosses(player,player.global_position,player.elevation):
		_hurt(quench_tank.global_position.x,false,false)
	if Journey.changing: return
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = mob.global_position+Vector2(mob.pull_x,0)
		if not quench_tank.crosses(mob,feet,mob.air_elevation): continue
		var quenched: bool = mob.boss and mob.next_heavy and mob.telegraph > 0 and mob.signature_kind == Journey.BossPattern.Kind.FURNACE
		mob.receive_cart_hit(14,quench_tank.side)
		if quenched and not mob.dead:
			mob._cancel_telegraph()
			mob.next_heavy = false
			mob.expose_opening()
		hud.show_world_number(mob.global_position+Vector2(-37,-88),"骤冷 · 破绽" if quenched else "水冲 14",QuenchTank.FOAM)
		FlashFx.spawn(self,5,feet+Vector2(0,-28),quench_tank.side,1.1,0.16,QuenchTank.FOAM)

func _driven_landing(at: Vector2, body: Node2D) -> void:
	if Journey.changing or living <= 0: return
	landing_feedback(at)
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		if mob == body or mob.boss or mob.airborne or mob.pull_active: continue
		var feet: Vector2 = mob.global_position+Vector2(mob.pull_x,0)
		var offset := feet-at
		if (offset/LandingBurst.RADIUS).length_squared()>1 or Combat.blocked(covers,at,feet): continue
		var side := 1 if offset.x>=0 else -1
		var impact: int = mob.receive_charge_impact(8,Vector2(side,0))
		var braced: bool = impact==mob.ChargeImpact.BRACED
		hud.show_world_number(mob.global_position+Vector2(-30,-87),"盾挡震击" if braced else "震击 8",LandingBurst.GOLD)

func _bell_rang(answered: bool) -> void:
	_sound(GONG_SOUND,-7 if answered else -16)
	if answered:
		var guardian := answering_bell.guardian
		FlashFx.spawn(self,5,guardian.position+Vector2.UP*45,guardian.face,1.65,0.20,AnsweringBell.TEAL)
		hud.show_world_number(guardian.global_position+Vector2(-48,-108),"钟鸣破招",AnsweringBell.TEAL)
		shake(3.2,0.14)

func _ore_landed() -> void:
	if Journey.changing or living <= 0: return
	shake(4.2,0.16)
	_sound(HEAVY,-6)
	if hopper.contains(player.position): _hurt(hopper.position.x,true,false)
	if Journey.changing: return
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = mob.position+Vector2(mob.pull_x,0)
		if hopper.contains(feet):
			mob.receive_cart_hit(OreHopper.DAMAGE,1 if feet.x >= hopper.position.x else -1)
			_bounty(1)
			hud.show_world_number(mob.global_position+Vector2(-24,-94),"落矿 %d" % OreHopper.DAMAGE,OreHopper.BRASS)

func _cart_impact(body: Node2D, power: int, direction: int) -> void:
	if Journey.changing or living == 0: return
	if body == player:
		_hurt(player.position.x-direction*28,false,false)
	else:
		body.receive_cart_hit(power,direction)
		hud.show_world_number(body.global_position+Vector2(-18,-83),"撞击 %d" % power,Color("#efc48c"))
	shake(2.3,0.1)

func _throw_bomb(from: Vector2, landing: Vector2, thrower: Specialist = null) -> void:
	var blast := Blast.new()
	blast.position = landing
	blast.launch_offset = from-landing
	blast.bounds = player.floor_bounds
	if is_instance_valid(thrower) and is_instance_valid(thrower.target_keg): blast.target_keg = thrower.target_keg
	var targeted_keg := is_instance_valid(blast.target_keg)
	var aimed_at_retreat := is_instance_valid(thrower) and thrower.cutting_retreat
	blast.batted.connect(func(contact_point: Vector2):
		if is_instance_valid(thrower) and not thrower.dead: thrower.lead_next_throw = true
		FlashFx.spawn(self,5,contact_point,blast.return_direction,1.6,0.16,Color("#c5efff"))
		hud.show_world_number(player.global_position+Vector2(-28,-98),"挑回油弹",Color("#c5efff"))
		_sound(REFLECT_SOUND,-9.0))
	blast.detonated.connect(func():
		if not (targeted_keg or aimed_at_retreat) and blast.return_direction == 0 and is_instance_valid(thrower) and not thrower.dead and not blast.reaches(player.position,0):
			thrower.lead_next_throw = true
		_blast_damage(blast))
	$Actors.add_child(blast)
	if not bomb_hint_shown:
		bomb_hint_shown = true
		hud.show_world_number(player.global_position+Vector2(-56,-119),"油弹闪金时按 J",Color("#ffdb94"))

func _light_keg(keg: Keg) -> void:
	var blast := Blast.new()
	blast.thrown = false
	blast.fuse = 0.9
	blast.radius = Blast.KEG_RADIUS
	blast.position = keg.position
	blast.detonated.connect(keg.burst)
	blast.detonated.connect(_blast_damage.bind(blast))
	$Actors.add_child(blast)
	_sound(Vent.HISS,-13.0)

func _blast_damage(blast: Blast) -> void:
	if Journey.changing: return
	_ignite_briars(blast.global_position,blast.radius)
	_sound(Vent.BLAST,-10.0 if blast.thrown else -6.0)
	shake(2.0 if blast.thrown else 4.0)
	if living > 0 and player.elevation <= 0.0 and blast.reaches(player.position,0.0):
		_hurt(blast.position.x,false,false)
	if Journey.changing: return
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		if blast.reaches(cover.global_position,0):
			cover.strike(18 if blast.thrown else 40)
	if blast.thrown and blast.return_direction == 0: return
	for mob in get_tree().get_nodes_in_group("fighter_targets"):
		if blast.reaches(mob.global_position+Vector2(mob.pull_x,0),mob.air_elevation):
			var damage := ceili(mob.max_hp*(0.10 if mob.boss else 0.55))
			if blast.thrown:
				damage = roundi(2*Journey.DUNGEONS[Journey.dungeon].damage*Journey.TIERS[Journey.difficulty].damage)
			if blast.thrown and not mob.boss:
				mob.receive_cart_hit(damage,blast.return_direction)
			else:
				mob.receive_vent_hit(damage)
			hud.show_world_number(mob.global_position+Vector2(-18,-80),"爆破 %d" % damage,Color("#ffd083"))

func _fallen(mob: Node2D) -> void:
	if mob.has_signal("skeletons_called"):
		for soldier in get_tree().get_nodes_in_group("fighter_targets"):
			if soldier.get_meta("skeleton_master",0) == mob.get_instance_id():
				soldier.set_meta("dismissed",true)
				soldier.receive_vent_hit(soldier.hp)
	living -= 1
	if mob.get_meta("dismissed",false): return
	if dungeon_index >= 0 and scene_file_path != Journey.TOWER:
		TownQuests.record_event("kill:%d" % dungeon_index)
		if mob.get("species") == "abyss_fiend":
			TownQuests.record_event("fiend")
	if is_instance_valid(sentry) and sentry != mob: sentry.alert()
	Journey.kills += 1
	if mob.boss and scene_file_path == Journey.FORGE_SCENE and Journey.room == Journey.DUNGEONS[Journey.dungeon].boss_room and Journey.forge_quest == Journey.ForgeQuest.ACTIVE:
		var saved := Journey.recover_forge_core() == OK
		hud.show_world_number(player.global_position+Vector2(-55,-123),"获得熔炉炉芯" if saved else "炉芯已取得 · 待存档",Color("#ffdb84"))
	var drop := GoldDrop.new()
	drop.hoard = mob.boss
	var base := randi_range(23,31) if drop.hoard else randi_range(3,7)
	drop.amount = roundi(base*Journey.TIERS[Journey.difficulty].gold)
	var bounds: Rect2 = player.floor_bounds.grow(-10)
	drop.position = (mob.position+Vector2(randf_range(-24,24),4)).clamp(bounds.position,bounds.end)
	drop.toss_x = mob.position.x-drop.position.x
	$Actors.add_child(drop)
	drops.append(drop)
	if living == 0:
		for mark in get_tree().get_nodes_in_group("marked_attacks"):
			mark.hide()
			mark.queue_free()
		cleared_rooms.append(Journey.room)
		if dungeon_index == 8 and Journey.room == 2: _bounty(8)
		if Journey.room == abyss_room and abyss_hp == 0 and not abyss_reward_spawned:
			_drop_abyss_weapon(mob.position)
			music_encounter = ""
			battle_music_changed.emit()
		if is_instance_valid(hopper) and hopper.state != OreHopper.State.EMPTY: hopper.disarm()
		for wire in get_tree().get_nodes_in_group("hunting_wires"): wire.retire()
		if player.ha_enabled: $SealOpen.play()
		if is_instance_valid(briars) and briars.state in [Brambles.State.SMOLDER,Brambles.State.BURNING]:
			briars.extinguish()
		if is_instance_valid(sluice): sluice.disarm()
		if is_instance_valid(ward): ward.disarm()
		if is_instance_valid(vent):
			vent.disarm()
	_update_gate()

func _update_gate() -> void:
	for gate in exits:
		gate.set_sealed(living > 0,player.position)
	var data: Dictionary = Journey.DUNGEONS[Journey.dungeon]
	var status := "剩余 %d 只" % living
	if living == 0:
		status = "首领已击败 · 从东门结算" if Journey.room == data.boss_room else "补给已领取" if data.count[Journey.room] == 0 else "已清场"
		if Journey.room != data.boss_room:
			for gate in exits:
				if gate.guided:
					status += " · 前往"+gate.route_label
					break
	if Journey.room == abyss_room:
		if abyss_hp > 0: status = "深渊柱 · 攻击可开启派对" if living == 0 else "剩余 %d 只 · 发现深渊柱" % living
		elif living > 0: status = "深渊派对 · 剩余 %d 只" % living
		elif is_instance_valid(abyss_drop): status = "史诗掉落 · 靠近按住 S 再按 J"
		else: status = "深渊派对已平息 · " + status
	hud.objective = "%s · %s   ·   %s" % [data.title,Journey.TIERS[Journey.difficulty].name,status]

func _drop_abyss_weapon(at: Vector2) -> void:
	var formation := Formation.new(player.floor_bounds,get_tree().get_nodes_in_group("dungeon_cover"))
	for gate in exits: formation.avoid(gate.position,Vector2(58,38))
	abyss_drop = AbyssDrop.new()
	abyss_drop.weapon = randi_range(0,AbyssDrop.SPRITES.size()-1)
	abyss_drop.position = formation.place_enemy(at+Vector2(38 if at.x < player.floor_bounds.get_center().x else -38,6))
	abyss_drop.toss_x = clampf(at.x-abyss_drop.position.x,-60,60)
	$Actors.add_child(abyss_drop)
	abyss_reward_spawned = true
	if player.ha_enabled:
		var chime := AudioStreamPlayer.new()
		chime.stream = AbyssDrop.REVEAL_SOUND
		chime.volume_db = -4.0
		add_child(chime)
		chime.finished.connect(chime.queue_free)
		chime.play()

func _can_pick_up_abyss_weapon() -> bool:
	return is_instance_valid(abyss_drop) and Journey.room == abyss_room and not Journey.changing and Journey.hp > 0 and is_zero_approx(player.elevation) and abyss_drop.can_pick_up(player.global_position)

func _pick_up_abyss_weapon() -> void:
	if not _can_pick_up_abyss_weapon(): return
	var item := abyss_drop.weapon+1
	if not Journey.collect_abyss_weapon(item):
		abyss_drop.retry_at = abyss_drop.age+1.5
		hud.show_world_number(player.global_position+Vector2(-54,-90),"存档失败 · 稍后再按 S+J")
		return
	abyss_drop.hide()
	abyss_drop.queue_free()
	abyss_drop = null
	hud.show_world_number(player.global_position+Vector2(-45,-95),"获得 "+Journey.Weapons.ITEMS[item].name,Color("#ffdf85"))
	_update_gate()
	if randf() < EPIC_DISCONNECT_CHANCE:
		get_node("DisconnectNotice/Dialog").open_notice()

func _gather_gold() -> void:
	var amount := 0
	for i in range(drops.size()-1,-1,-1):
		var drop := drops[i]
		if drop.can_pick_up(player.global_position):
			amount += drop.amount
			drops.remove_at(i)
			drop.queue_free()
	if amount > 0:
		Journey.collect_gold(amount)
		hud.show_world_number(player.global_position+Vector2(0,-72),"+%d 金币" % amount,Color("#ffda77"))
		$GoldPickup.play()

func _unhandled_input(event: InputEvent) -> void:
	if dungeon_index < 0 or Journey.changing or not event.is_action_pressed("use_potion"):
		return
	get_viewport().set_input_as_handled()
	if Journey.hp <= 0:
		return
	var message: String
	if Journey.hp == Journey.MAX_HP:
		message = "生命已满"
	elif Journey.potions == 0:
		message = "药剂已用尽"
	elif hud.potion_cooldown > 0:
		message = "药剂冷却中"
	else:
		var healed := Journey.drink_potion()
		if healed > 0:
			hud.potion_cooldown = Journey.POTION_COOLDOWN
			hud.hp_value = Journey.hp
			message = "生命 +%d" % healed
		else:
			message = "药剂保存失败"
	hud.show_world_number(player.global_position+Vector2(0,-116),message,Color("#a8edac"))

func _physics_process(delta: float) -> void:
	if player.action == &"defeat": return
	if camera_range.y > camera_range.x:
		var framing_reveal: bool = is_instance_valid(unsealing_boss) and unsealing_boss._transitioning()
		reveal_camera_weight = move_toward(reveal_camera_weight,1.0 if framing_reveal else 0.0,delta/0.65)
		var follow_x := clampf(player.position.x,camera_range.x,camera_range.y)
		camera.position.x = lerpf(follow_x,(camera_range.x+camera_range.y)*0.5,smoothstep(0,1,reveal_camera_weight))
	if dungeon_index >= 0 and not Journey.changing:
		Journey.run_seconds += delta
		if not hopper_hint_shown and is_instance_valid(cart) and is_instance_valid(hopper) and hopper.enabled and hopper.state==OreHopper.State.LOADED and player.position.distance_to(cart.position) < 145:
			hopper_hint_shown = true
			hud.show_world_number(cart.global_position+Vector2(-53,-71),"挥刀推车 · 压闸落矿",OreHopper.BRASS)
		hud.potion_cooldown = maxf(0.0,hud.potion_cooldown-delta)
	grace = maxf(0,grace-delta)
	if Journey.changing or player.elevation > 12:
		return
	if not drops.is_empty():
		_gather_gold()
	hud.exit_hint = ""
	for gate in exits:
		if not gate.can_enter(player.position):
			if gate.waiting_at_seal:
				var key: String = {Vector2i.LEFT:"A",Vector2i.RIGHT:"D",Vector2i.UP:"W",Vector2i.DOWN:"S"}[gate.way]
				hud.exit_hint = "再按 %s 进入%s" % [key,gate.route_label]
			continue
		_enter_gate(gate)
		return

func _enter_gate(gate: Node2D) -> void:
	if dungeon_index < 0:
		Journey.travel_town(scene_file_path,gate.destination)
	elif gate.room_target >= 0:
		Journey.room = gate.room_target
		_room(-gate.way)
	else:
		Journey.finish(true)
