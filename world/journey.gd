extends Node

const LOGIN := "res://world/login.tscn"
const FX_DEBUG := "res://world/fx_debug.tscn"
const ROSTER := "res://world/roster.tscn"
const HOME := "res://world/home.tscn"
const STREET := "res://world/street.tscn"
const ARTISAN := "res://world/artisan.tscn"
const MARKET := "res://world/market.tscn"
const PORT := "res://world/port.tscn"
const TAVERN := "res://world/tavern.tscn"
const WAYSTATION := "res://world/waystation.tscn"
const DUSK_SELECT := "res://world/dusk_select.tscn"
const SELECT := "res://world/select.tscn"
const TIDE_SELECT := "res://world/tide_select.tscn"
const RESULT := "res://world/result.tscn"
const TRAINING := "res://arena/main.tscn"
const TOWER := "res://world/endless_tower.tscn"
const TOWER_RESULT := "res://world/tower_result.tscn"
var tower_floor := 0
var is_tower_boss_floor: bool:
	get: return tower_floor >= 2 and (tower_floor - 2) % 3 == 0
var tower_boss_deck: Array[Dictionary] = []
var last_tower_boss: Dictionary = {}
var tower_cleared := 0
var tower_origin_dungeon := 0
var tower_origin_tier := 0
var tower_best: int:
	get:
		var value: Variant = records.get_value("tower","best_floor",0)
		return maxi(0,value) if value is int else 0
const DISCONNECT_NOTICE := preload("res://world/disconnect_notice.tscn")
const MAX_HP := 180
enum ForgeQuest { AVAILABLE, ACTIVE, READY, DONE }
const PUPPET_SCENE := "res://world/puppet_vestibule.tscn"
const FORGE_SCENE := "res://world/forge.tscn"
const COMMISSION_GOLD := 120
const COMMISSION_POTIONS := 2
var forge_quest: ForgeQuest:
	get:
		var stage: Variant = records.get_value("quests","kiri_furnace_core",ForgeQuest.AVAILABLE)
		if stage is int and stage >= ForgeQuest.AVAILABLE and stage <= ForgeQuest.DONE:
			return stage as ForgeQuest
		return ForgeQuest.AVAILABLE
const Weapons := preload("res://world/weapons.gd")
const RANKS := ["C","B","A","S","SS","SSS"]
# Each entry's rank unlocks that difficulty from the preceding one.
const TIERS := [
	{"name":"普通","rank":"","hp":1.0,"damage":1.0,"gold":1.0},
	{"name":"冒险","rank":"A","hp":1.25,"damage":1.15,"gold":1.15},
	{"name":"勇士","rank":"S","hp":1.55,"damage":1.30,"gold":1.35},
	{"name":"王者","rank":"SSS","hp":1.9,"damage":1.50,"gold":1.60},
	{"name":"噩梦","rank":"SSS","hp":2.4,"damage":1.75,"gold":2.0},
]
# Direction, destination, and horizontal position for a recessed north entrance.
const TOWNS := {
	HOME: {"title":"赛利亚的房间","short":"房间","cell":Vector2i(0,1),"gates":[[Vector2i.RIGHT,STREET,0]]},
	STREET: {"title":"赫顿街区","short":"街区","cell":Vector2i(1,1),"gates":[[Vector2i.LEFT,HOME,0],[Vector2i.RIGHT,SELECT,0],[Vector2i.UP,TAVERN,123],[Vector2i.UP,ARTISAN,520]]},
	TAVERN: {"title":"月光酒馆","short":"酒馆","cell":Vector2i(0,0),"gates":[[Vector2i.LEFT,STREET,0]]},
	ARTISAN: {"title":"工匠广场","short":"工匠广场","cell":Vector2i(1,0),"gates":[[Vector2i.LEFT,STREET,0],[Vector2i.RIGHT,MARKET,0]]},
	MARKET: {"title":"灯市长街","short":"灯市","cell":Vector2i(2,0),"gates":[[Vector2i.LEFT,ARTISAN,0],[Vector2i.RIGHT,PORT,0],[Vector2i.UP,WAYSTATION,694]]},
	PORT: {"title":"潮汐码头","short":"码头","cell":Vector2i(3,0),"gates":[[Vector2i.LEFT,MARKET,0],[Vector2i.RIGHT,TIDE_SELECT,0]]},
	WAYSTATION: {"title":"黑石营地","short":"营地","cell":Vector2i(2,-1),"gates":[[Vector2i.LEFT,MARKET,0],[Vector2i.RIGHT,DUSK_SELECT,0]]},
	DUSK_SELECT: {"title":"王陵外围","short":"王陵","cell":Vector2i(3,-1),"gates":[]},
	SELECT: {"title":"远征之门","short":"远征门","cell":Vector2i(3,1),"gates":[]},
	TIDE_SELECT: {"title":"云鲸航线","short":"鲸航线","cell":Vector2i(4,0),"gates":[]},
}
# Orthogonally touching cells share a two-way door. A zero encounter count marks a supply room.
const BossPattern := preload("res://world/boss_pattern.gd")
const DUNGEONS := [
	{"title":"翠影林地","scene":"res://world/forest.tscn","art":"res://art/journey/forest.png","mob_family":"forest","boss_family":"forest","mob":"林地斥候","boss":"古木之王","boss_height":172,"signature":BossPattern.Kind.ROOTS,"hp":46,"damage":16,"glow":Color("#a4ec82"),
	"rooms":["苔石小径","断桥哨所","古树祭坛","溪边营地","荆棘岔道","猎户栈口","轰雷祭场","雷杉栈道"],"count":[5,7,5,0,4,4,1,6],"cells":[Vector2i(0,1),Vector2i(1,1),Vector2i(2,1),Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(1,-1),Vector2i(2,-1)],"element_room":6,"element_kind":0,"boss_room":2,"spike_rooms":[1],"watch":{1:{"gong":Vector2(636,411),"sentry":0}},"cover_layouts":{6:[],5:[Vector2(338,322),Vector2(671,429)],7:[Vector2(564,326),Vector2(1080,426),Vector2(1450,327)]}},
	{"title":"余烬熔炉","scene":"res://world/forge.tscn","art":"res://art/journey/forge.png","mob_family":"forge","boss_family":"niulai","mob":"炉火守卫","boss":"机械牛来","boss_height":236,"body_source_height":181,"tower_boss_height":186,"melee_reach":228.0,"signature":BossPattern.Kind.FURNACE,"hp":60,"damage":20,"glow":Color("#ff954e"),
	"rooms":["废矿入口","铸铁长廊","熔心王座","炉底栈道","矿工驿站","悬矿仓","赤焰祭室","赤铜铸廊"],"count":[6,7,6,4,0,4,1,7],"cells":[Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(1,1),Vector2i(2,1),Vector2i(0,1),Vector2i(1,2),Vector2i(0,2)],"element_room":6,"element_kind":1,"boss_room":2,"spike_rooms":[3],"cover_layouts":{6:[],5:[Vector2(586,355),Vector2(346,420)],7:[Vector2(590,421),Vector2(1080,324),Vector2(1510,422)]}},
	{"title":"沉钟水道","scene":"res://world/drain.tscn","art":"res://art/journey/drain.png","mob_family":"forest","boss_family":"forge","mob":"潮穴巡者","boss":"锈钟守卫","boss_height":178,"signature":BossPattern.Kind.BELL,"hp":48,"damage":18,"glow":Color("#76e1d4"),
	"rooms":["落水井台","石闸泵房","回声拱廊","沉钟大厅","引水渠","守闸人小屋","暗流沉池","霜晶秘窟"],"count":[4,6,4,5,4,0,3,1],"cells":[Vector2i(0,1),Vector2i(1,1),Vector2i(1,0),Vector2i(2,0),Vector2i(0,0),Vector2i(1,2),Vector2i(0,2),Vector2i(-1,0)],"element_room":7,"element_kind":2,"boss_room":3,"watch":{2:{"gong":Vector2(636,416),"sentry":3}},
	"cover_layouts":{7:[],2:[Vector2(423,317),Vector2(472,337)],6:[Vector2(316,328),Vector2(668,420)]}},
	{"title":"星陨回廊","scene":"res://world/astral.tscn","art":"res://art/journey/astral.png","mob_family":"forge","boss_family":"forest","mob":"观星守卫","boss":"陨星之灵","boss_height":168,"signature":BossPattern.Kind.STAR,"hp":56,"damage":20,"glow":Color("#c5a7ff"),
	"rooms":["残月门阶","流星甬道","星盘中枢","镜光祭台","观星露台","旧藏星阁","天穹王座","碎镜前庭"],"count":[4,4,5,4,3,0,5,4],"cells":[Vector2i(0,1),Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(2,1),Vector2i(1,2),Vector2i(2,0),Vector2i(0,2)],"boss_room":6,"cover_layouts":{7:[Vector2(573,382),Vector2(741,421)]}},
	{"title":"鲸背风港","scene":"res://world/whale_harbor.tscn","art":"res://art/journey/whale/harbor_cover.webp",
	"mob_family":"hook_acolyte","beast_family":"red_octopus","boss_family":"wind_anchor","mob":"缆钩教徒","boss":"鸣风守锚人","boss_height":177,
	"signature":BossPattern.Kind.BELL,"hp":52,"damage":18,"glow":Color("#8ddfdb"),
	"rooms":["系鲸栈桥","风帆列廊","云锚驿站","鸣风祭台"],"count":[4,6,0,5],"cells":[Vector2i(0,0),Vector2i(1,0),Vector2i(1,-1),Vector2i(2,0)],"boss_room":3,
	"cover_layouts":{0:[Vector2(720,330),Vector2(1260,418)],1:[Vector2(505,417),Vector2(1345,329)],3:[]}},
	{"title":"潮心圣殿","scene":"res://world/tide_sanctum.tscn","art":"res://art/journey/whale/sanctum_cover.webp",
	"mob_family":"coral_acolyte","beast_family":"ink_octopus","boss_family":"heart_oracle","mob":"珊瑚经师","boss":"鲸心司祭","boss_height":173,
	"signature":BossPattern.Kind.STAR,"hp":58,"damage":20,"glow":Color("#c19bea"),
	"rooms":["沉潮门廊","珊瑚经堂","静潮水庭","鲸心圣所"],"count":[5,6,0,5],"cells":[Vector2i(0,1),Vector2i(0,0),Vector2i(-1,0),Vector2i(1,0)],"boss_room":3,
	"cover_layouts":{0:[Vector2(612,323),Vector2(1150,422)],1:[Vector2(720,420),Vector2(1270,330)],3:[]}},
	{"title":"人偶玄关","scene":PUPPET_SCENE,"art":"res://art/journey/puppet/cover.webp",
	"mob_family":"coral_acolyte","beast_family":"clockwork","boss_family":"forge_boss","mob":"瓷面人偶师","boss":"悬丝铁偶王","boss_height":152,
	"signature":BossPattern.Kind.BELL,"hp":57,"damage":20,"glow":Color("#edca8d"),
	"rooms":["断弦门廊","傀儡工坊","静偶藏室","提线剧场"],"count":[4,6,0,5],"cells":[Vector2i(0,0),Vector2i(1,0),Vector2i(1,-1),Vector2i(2,0)],"boss_room":3,
	"cover_layouts":{0:[Vector2(785,325),Vector2(1300,422)],1:[Vector2(630,421),Vector2(1320,325)],3:[]}},
	{"title":"悲鸣剑冢","scene":"res://world/wailing_mine.tscn","art":"res://art/journey/dusk/nest_cover.webp",
	"mob_family":"tomb_stagjaw","beast_family":"tomb_hound","boss_family":"apophis","mob":"裂颚戮蛊","boss":"魔剑阿波菲斯","boss_height":108,"melee_reach":148.0,"reward_item":8,
	"signature":BossPattern.Kind.RELIC,"solo_final":true,"hp":65,"damage":24,"glow":Color("#bd83dc"),
	"rooms":["蛀骨前哨","埋骨甬道","遗民避难所","魔剑封印室","冥骑关门"],"count":[4,6,0,1,1],"cells":[Vector2i(0,0),Vector2i(1,0),Vector2i(1,-1),Vector2i(3,0),Vector2i(2,0)],"boss_room":3,
	"guardian_room":4,"guardian":{"boss_family":"headless_ride","boss":"无头骑士","hp":55,"boss_height":155,"melee_reach":132.0,"signature":BossPattern.Kind.BELL},
	"cover_layouts":{0:[Vector2(780,328)],1:[Vector2(630,413)],3:[],4:[]}},
	{"title":"王之遗迹","scene":"res://world/hollow_keep.tscn","art":"res://art/journey/dusk/drawbridge_cover.webp",
	"mob_family":"mourn_digger","beast_family":"mourn_bones","boss_family":"borodin","mob":"灰面盗墓者","boss":"波罗丁王","boss_height":136,"melee_reach":129.0,"reward_item":4,
	"signature":BossPattern.Kind.RELIC,"solo_final":true,"hp":61,"damage":24,"glow":Color("#e3bd72"),
	"trial_knights":[["relic_wind", "风之涡苏"], ["relic_guard", "守护之迈拉"], ["relic_frost", "冰之埃斯顿"], ["relic_ember", "炎之古拉德"], ["relic_light", "光之沃德洛斯"]],
	"rooms":["风之回廊","守护石室","冰封灵堂","炎印熔厅","光之誓殿","波罗丁王座"],"count":[1,1,1,1,1,1],"cells":[Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(3,0),Vector2i(4,0),Vector2i(5,0)],"boss_room":5,
	"cover_layouts":{0:[],1:[],2:[],3:[],4:[],5:[]}},
]
var dungeon := 0
const BOUNTIES := [
	{"room":5,"title":"借索擒敌","task":"引敌人踩中猎手的绊索"},
	{"room":1,"title":"落矿伏击","task":"让矿斗落下的矿石砸中敌人"},
	{"room":6,"title":"破水擒踪","task":"引潜潮刺客撞上排水格栅"},
	{"room":4,"title":"月晶碎击","task":"用月晶碎片击中附近的敌人"},
	{"room":2,"title":"云锚补给","task":"前往云锚驿站领取航行补给"},
	{"room":1,"title":"破除祷告","task":"打断符铃祭司的治疗"},
	{"room":1,"title":"借线制偶","task":"引敌人踩中工坊的绊索"},
	{"room":2,"title":"矿脉寻灯","task":"前往遗民避难所领取补给"},
	{"room":2,"title":"破冰之印","task":"击败冰之埃斯顿"},
]
var bounty_met := false
var difficulty := 0
var unlocked_this_run := -1
var hp := MAX_HP
var kills := 0
var run_seconds := 0.0
var best_combo := 0
var hits_taken := 0
var counter_hits := 0
var back_hits := 0
var aerial_hits := 0
var perfect_guards := 0
const FIRST_TECHNIQUE_POINTS := 3
var new_time_record := false
var records := ConfigFile.new()
var records_path := "user://dungeon_times.cfg"
var room := 0
var won := false
var picked_gold := 0
var gold: int:
	get:
		var balance: Variant = records.get_value("wallet","gold",0)
		return maxi(0,balance) if balance is int else 0
const POTION_PRICE := 35
const POTION_HEAL := 45
const POTION_COOLDOWN := 6.0
const STARTING_REVIVE_COINS := 3
const REVIVE_LIMIT_PER_RUN := 3
var revives_left := REVIVE_LIMIT_PER_RUN
var available_revives: int:
	get: return mini(revives_left,revive_coins)
var revive_coins: int:
	get:
		var count: Variant = records.get_value("inventory","revive_coins",STARTING_REVIVE_COINS)
		return maxi(0,count) if count is int else 0
var potions: int:
	get:
		var quantity: Variant = records.get_value("inventory","recovery_potion",0)
		return maxi(0,quantity) if quantity is int else 0
var clear_cards: Array[int] = []
var claimed_card := -1
var weapon_reward_rank := 0
var equipped_weapon: int:
	get:
		var key: Variant = records.get_value("equipment","weapon","starter")
		for i in range(1,Weapons.ITEMS.size()):
			if key == Weapons.ITEMS[i].key and weapon_rank(i) > 0:
				return i
		return 0
var town_origin := ""
var expedition_origin := STREET
var voice_enabled := true
var debug_player_damage := 1.0
var debug_enemy_damage := 1.0
var debug_no_cooldown := false
var debug_god_mode := false
var debug_awaken2_speed := 0.7
var debug_bgm_db := -16.0
var debug_slash_overrides: Dictionary = {}
var debug_fx_overrides: Dictionary = {}
var changing := false

func set_fx_override(fx_id: StringName, cfg: Dictionary) -> void:
	debug_fx_overrides[fx_id] = cfg.duplicate(true)
	FxTuner.sync_engine_meta(debug_fx_overrides)

func clear_fx_override(fx_id: StringName) -> void:
	debug_fx_overrides.erase(fx_id)
	FxTuner.sync_engine_meta(debug_fx_overrides)

func clear_all_fx_overrides() -> void:
	debug_slash_overrides.clear()
	debug_fx_overrides.clear()
	FxTuner.sync_engine_meta(debug_fx_overrides)

func reset_debug_params() -> void:
	debug_player_damage = 1.0
	debug_enemy_damage = 1.0
	debug_no_cooldown = false
	debug_god_mode = false
	debug_awaken2_speed = 0.7
	debug_bgm_db = -16.0
	voice_enabled = true

func _ready() -> void:
	var source := records_path
	if not FileAccess.file_exists(source):
		# Godot used the previous application title as the save directory.
		source = OS.get_user_data_dir().get_base_dir().path_join("奶龙剑士 · 灰烬修炼场").path_join(records_path.get_file())
	if FileAccess.file_exists(source):
		var error := records.load(source)
		if error != OK:
			push_warning("读取副本纪录失败：" + error_string(error))
		elif source != records_path:
			_save_progress()
	get_tree().scene_changed.connect(_attach_disconnect_notice)
	_attach_disconnect_notice.call_deferred()

func _attach_disconnect_notice() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.has_node("DisconnectNotice"):
		return
	# Last child receives input ahead of the scene's menus, including paused HUDs.
	scene.add_child(DISCONNECT_NOTICE.instantiate())

func go(path: String) -> void:
	if changing:
		return
	changing = true
	_sync_buffs_for_transition(path)
	# Input handlers can request a transition before input dispatch has finished.
	_change.call_deferred(path)

var carried_buffs: Dictionary = {}
var _skip_next_buff_stash := false

func stash_buffs(buff: float, frenzy: float, awaken_ready: float) -> void:
	carried_buffs = {
		"buff_left": maxf(0.0, buff),
		"frenzy_left": maxf(0.0, frenzy),
		"awaken_ready_left": maxf(0.0, awaken_ready),
	}

func take_carried_buffs() -> Dictionary:
	var data := carried_buffs.duplicate()
	carried_buffs.clear()
	return data

func clear_carried_buffs() -> void:
	carried_buffs.clear()

func _sync_buffs_for_transition(dest: String) -> void:
	var skip := _skip_next_buff_stash
	_skip_next_buff_stash = false
	if skip or dest in [LOGIN, FX_DEBUG, ROSTER, RESULT, TRAINING]:
		clear_carried_buffs()
		return
	if dest == TOWER_RESULT and not won:
		clear_carried_buffs()
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var hero := scene.get_node_or_null("Actors/Player")
	if hero == null or hp <= 0 or hero.action == &"defeat":
		return
	stash_buffs(hero.buff_left, hero.frenzy_left, hero.awaken_ready_left)

func _change(path: String) -> void:
	var err := get_tree().change_scene_to_file(path)
	if err == OK:
		await get_tree().scene_changed
	else:
		push_error("场景加载失败 %s (%s)" % [path, err])
	changing = false

func start(index: int, tier := 0) -> void:
	if changing or index < 0 or index >= DUNGEONS.size():
		return
	if tier < 0 or tier > unlocked_difficulty(index):
		return
	dungeon = index
	difficulty = tier
	_reset_run()
	go(DUNGEONS[index].scene)

func start_tower() -> void:
	if changing: return
	if tower_floor == 0:
		tower_origin_dungeon = dungeon
		tower_origin_tier = difficulty
	tower_floor = 1
	tower_cleared = 0
	tower_boss_deck.clear()
	last_tower_boss = {}
	_reset_run()
	go(TOWER)

func advance_tower_floor() -> void:
	if changing or tower_floor <= 0 or tower_floor != tower_cleared or hp <= 0: return
	tower_floor += 1
	won = false
	go(TOWER)

func draw_tower_boss() -> Dictionary:
	if tower_boss_deck.is_empty():
		for index in DUNGEONS.size():
			tower_boss_deck.append({"dungeon":index})
			if DUNGEONS[index].has("element_kind"):
				tower_boss_deck.append({"dungeon":index,"elemental":true})
		tower_boss_deck.append({"dungeon":1,"guardian":"熔金守门人","signature":BossPattern.Kind.FURNACE})
		tower_boss_deck.append({"dungeon":0,"guardian":"星盘裁决者","signature":BossPattern.Kind.BELL})
		tower_boss_deck.shuffle()
		if tower_boss_deck.back() == last_tower_boss:
			tower_boss_deck.push_front(tower_boss_deck.pop_back())
	last_tower_boss = tower_boss_deck.pop_back()
	return last_tower_boss

func clear_tower_floor() -> void:
	if tower_floor <= tower_cleared: return
	tower_cleared = tower_floor
	TownQuests.record_event("floor:%d" % tower_floor)
	if tower_floor > tower_best:
		records.set_value("tower","best_floor",tower_floor)
		_save_progress()
	if is_tower_boss_floor: hp = mini(MAX_HP,hp+30)

func _reset_run() -> void:
	_skip_next_buff_stash = true
	clear_carried_buffs()
	revives_left = REVIVE_LIMIT_PER_RUN
	unlocked_this_run = -1
	room = 0
	kills = 0
	picked_gold = 0
	bounty_met = false
	run_seconds = 0.0
	best_combo = 0
	hits_taken = 0
	counter_hits = 0
	back_hits = 0
	aerial_hits = 0
	perfect_guards = 0
	new_time_record = false
	hp = MAX_HP
	won = false
	clear_cards.clear()
	claimed_card = -1
	weapon_reward_rank = 0

func travel_town(origin: String, destination: String) -> void:
	if destination in [SELECT,TIDE_SELECT,DUSK_SELECT]:
		expedition_origin = origin
	town_origin = origin
	go(destination)

func reward_item(site: int) -> int:
	return DUNGEONS[site].get("reward_item",site+1)

func expedition_select_scene() -> String:
	if expedition_origin == WAYSTATION: return DUSK_SELECT
	return TIDE_SELECT if expedition_origin == PORT else SELECT

func return_from_expedition() -> void:
	_skip_next_buff_stash = true
	clear_carried_buffs()
	if tower_floor > 0:
		dungeon = tower_origin_dungeon
		difficulty = tower_origin_tier
		tower_floor = 0
		room = 0
	travel_town(expedition_select_scene(), expedition_origin)

func neighbors(id: int) -> Dictionary:
	var cells: Array = DUNGEONS[dungeon].cells
	var links := {}
	for way in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
		var next := cells.find(cells[id] + way)
		if next >= 0:
			links[way] = next
	return links

func next_room_toward(origin: int, target: int) -> int:
	if origin == target:
		return -1
	var pending: Array[int] = [origin]
	var first_step := {}
	first_step[origin] = -1
	for room_id in pending:
		for next: int in neighbors(room_id).values():
			if first_step.has(next):
				continue
			first_step[next] = next if room_id == origin else first_step[room_id]
			if next == target:
				return first_step[next]
			pending.append(next)
	return -1

func finish(cleared: bool) -> void:
	if changing:
		return
	if tower_floor > 0:
		won = cleared
		go(TOWER_RESULT)
		return
	won = cleared
	if cleared and clear_cards.is_empty():
		TownQuests.record_event("clear:%d" % dungeon)
		_record_clear()
		var base := 100 + kills * 3
		for bonus in [0,20,45,80]:
			var reward := roundi((base + bonus) * TIERS[difficulty].gold)
			clear_cards.append(reward + (bounty_value(difficulty) if bounty_met else 0))
		clear_cards.shuffle()
	go(RESULT)

func complete_bounty(site: int) -> bool:
	if changing or bounty_met or dungeon != site or room != BOUNTIES[site].room: return false
	bounty_met = true
	if tower_floor == 0:
		TownQuests.record_event("bounty:%d" % site)
	return true

func bounty_value(tier: int) -> int:
	return roundi(80*TIERS[tier].gold)

func bounty_claims(site: int) -> int:
	var count: Variant = records.get_value("bounties",DUNGEONS[site].scene,0)
	return maxi(0,count) if count is int else 0

func technique_points() -> int:
	return FIRST_TECHNIQUE_POINTS * (int(counter_hits > 0) + int(back_hits > 0) + int(aerial_hits > 0) + int(perfect_guards > 0))

func clear_score() -> int:
	return mini(100,maxi(0,60-5*hits_taken) + mini(40,2*best_combo) + technique_points())

func clear_rank() -> String:
	return rank_for_score(clear_score())

func rank_for_score(score: int) -> String:
	if score >= 95: return "SSS"
	if score >= 85: return "SS"
	if score >= 75: return "S"
	if score >= 60: return "A"
	if score >= 40: return "B"
	return "C"

func unlocked_difficulty(index: int) -> int:
	var value: Variant = records.get_value("difficulty",DUNGEONS[index].scene,0)
	return clampi(value,0,TIERS.size()-1) if value is int else 0

func best_clear_time(index: int, tier := 0) -> int:
	var section := "centiseconds" if tier == 0 else "centiseconds_%d" % tier
	var value: Variant = records.get_value(section,DUNGEONS[index].scene,0)
	return maxi(0,value) if value is int else 0

func best_clear_score(index: int, tier: int) -> int:
	var value: Variant = records.get_value("clear_score_%d" % tier,DUNGEONS[index].scene,-1)
	return value if value is int and value >= 0 and value <= 100 else -1

func _record_clear() -> void:
	var current := roundi(run_seconds * 100)
	var best := best_clear_time(dungeon,difficulty)
	var next := difficulty + 1
	var unlock := next < TIERS.size() and next > unlocked_difficulty(dungeon) and RANKS.find(clear_rank()) >= RANKS.find(TIERS[next].rank)
	new_time_record = current > 0 and (best == 0 or current < best)
	var score := clear_score()
	var improved := score > best_clear_score(dungeon,difficulty)
	if not new_time_record and not unlock and not improved:
		return
	if improved:
		records.set_value("clear_score_%d" % difficulty,DUNGEONS[dungeon].scene,score)
	if new_time_record:
		var section := "centiseconds" if difficulty == 0 else "centiseconds_%d" % difficulty
		records.set_value(section,DUNGEONS[dungeon].scene,current)
	if unlock:
		unlocked_this_run = next
		records.set_value("difficulty",DUNGEONS[dungeon].scene,next)
	_save_progress()

func _save_progress() -> Error:
	var error := records.save(records_path + ".tmp")
	if error == OK:
		error = DirAccess.rename_absolute(records_path + ".tmp",records_path)
	if error != OK:
		push_warning("保存冒险进度失败：" + error_string(error))
	return error

func command_locked(skill: StringName) -> bool:
	return records.get_value("locked_commands",skill,false) == true

func toggle_command_lock(skill: StringName) -> Error:
	var previous := command_locked(skill)
	records.set_value("locked_commands",skill,not previous)
	var error := _save_progress()
	if error != OK: records.set_value("locked_commands",skill,previous)
	return error

func buy_potion() -> Error:
	var balance := gold
	var stock := potions
	if balance < POTION_PRICE:
		return ERR_UNAVAILABLE
	records.set_value("wallet","gold",balance-POTION_PRICE)
	records.set_value("inventory","recovery_potion",stock+1)
	var error := _save_progress()
	if error != OK:
		records.set_value("wallet","gold",balance)
		records.set_value("inventory","recovery_potion",stock)
	return error

func accept_forge_quest() -> Error:
	if forge_quest != ForgeQuest.AVAILABLE: return ERR_UNAVAILABLE
	records.set_value("quests","kiri_furnace_core",ForgeQuest.ACTIVE)
	var error := _save_progress()
	if error != OK:
		records.set_value("quests","kiri_furnace_core",ForgeQuest.AVAILABLE)
	return error

func recover_forge_core() -> Error:
	if forge_quest != ForgeQuest.ACTIVE: return ERR_UNAVAILABLE
	# Keep the core in this session if the disk is temporarily unavailable.
	# Another save, including the hand-in itself, can commit the progress.
	records.set_value("quests","kiri_furnace_core",ForgeQuest.READY)
	return _save_progress()

func deliver_forge_core() -> Error:
	if forge_quest != ForgeQuest.READY: return ERR_UNAVAILABLE
	var balance := gold
	var stock := potions
	records.set_value("wallet","gold",balance+COMMISSION_GOLD)
	records.set_value("inventory","recovery_potion",stock+COMMISSION_POTIONS)
	records.set_value("quests","kiri_furnace_core",ForgeQuest.DONE)
	var error := _save_progress()
	if error != OK:
		records.set_value("wallet","gold",balance)
		records.set_value("inventory","recovery_potion",stock)
		records.set_value("quests","kiri_furnace_core",ForgeQuest.READY)
	return error

func drink_potion() -> int:
	var healed := mini(POTION_HEAL, MAX_HP-hp)
	var stock := potions
	if stock <= 0 or hp <= 0 or healed <= 0:
		return 0
	records.set_value("inventory","recovery_potion",stock-1)
	if _save_progress() != OK:
		records.set_value("inventory","recovery_potion",stock)
		return -1
	hp += healed
	return healed

func spend_revive_coin() -> Error:
	var stock := revive_coins
	if changing or hp != 0 or available_revives == 0: return ERR_UNAVAILABLE
	records.set_value("inventory","revive_coins",stock - 1)
	var error := _save_progress()
	if error != OK:
		records.set_value("inventory","revive_coins",stock)
		return error
	revives_left -= 1
	hp = MAX_HP
	return OK

func format_time(centiseconds: int) -> String:
	return "%02d:%02d.%02d" % [floori(centiseconds/6000.0),floori(centiseconds/100.0)%60,centiseconds%100]

func weapon_rank(index: int) -> int:
	if index <= 0 or index >= Weapons.ITEMS.size(): return 0
	var value: Variant = records.get_value("weapons",Weapons.ITEMS[index].key,0)
	return clampi(value,0,TIERS.size()) if value is int else 0

func equip_weapon(index: int) -> bool:
	if index < 0 or index >= Weapons.ITEMS.size() or (index != 0 and weapon_rank(index) == 0):
		return false
	var previous := equipped_weapon
	if previous == index: return true
	records.set_value("equipment","weapon",Weapons.ITEMS[index].key)
	if _save_progress() == OK: return true
	records.set_value("equipment","weapon",Weapons.ITEMS[previous].key)
	return false

func collect_abyss_weapon(index: int) -> bool:
	if index <= 0 or index >= Weapons.ITEMS.size(): return false
	var key: String = Weapons.ITEMS[index].key
	var old_rank := weapon_rank(index)
	var copies := int(records.get_value("abyss_loot",key,0))
	records.set_value("weapons",key,maxi(old_rank,difficulty+1))
	records.set_value("abyss_loot",key,copies+1)
	if _save_progress() == OK: return true
	records.set_value("weapons",key,old_rank)
	records.set_value("abyss_loot",key,copies)
	return false

func weapon_bonus(skill: StringName) -> int:
	if skill == &"": return 0
	var item := equipped_weapon
	return Weapons.bonus(weapon_rank(item)) if skill in Weapons.ITEMS[item].skills else 0

func claim_card(index: int) -> bool:
	if not won or claimed_card >= 0 or index < 0 or index >= clear_cards.size():
		return false
	var item := reward_item(dungeon)
	var old_rank := weapon_rank(item)
	var old_gold := gold
	var old_claims := bounty_claims(dungeon)
	var old_coins := revive_coins
	var rank := difficulty+1
	records.set_value("wallet","gold",old_gold+clear_cards[index])
	records.set_value("inventory","revive_coins",old_coins+1)
	if bounty_met: records.set_value("bounties",DUNGEONS[dungeon].scene,old_claims+1)
	if rank > old_rank:
		records.set_value("weapons",Weapons.ITEMS[item].key,rank)
	if _save_progress() != OK:
		records.set_value("wallet","gold",old_gold)
		records.set_value("inventory","revive_coins",old_coins)
		if bounty_met: records.set_value("bounties",DUNGEONS[dungeon].scene,old_claims)
		if rank > old_rank: records.set_value("weapons",Weapons.ITEMS[item].key,old_rank)
		return false
	claimed_card = index
	weapon_reward_rank = rank if rank > old_rank else 0
	return true

func collect_gold(amount: int) -> void:
	if changing or amount <= 0:
		return
	picked_gold += amount
	_credit_gold(amount)

func _credit_gold(amount: int) -> void:
	records.set_value("wallet","gold",gold+amount)
	_save_progress()
