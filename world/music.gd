extends AudioStreamPlayer

const LEVEL_DB := -16.0
const ROSTER_LEVEL_DB := -11.0
const TOWN = preload("res://art/bgm/hendon.ogg")
const BATTLE = preload("res://art/bgm/tower.ogg")
const LORIEN = preload("res://art/bgm/lorien.ogg")
const POLAR_DAY = preload("res://art/bgm/polar_day.ogg")
const TRACKS := {
	Journey.LOGIN: preload("res://art/bgm/dnfff.mp3"),
	Journey.FX_DEBUG: preload("res://art/bgm/seria.ogg"),
	Journey.ROSTER: preload("res://art/bgm/dnfff.mp3"),
	Journey.HOME: preload("res://art/bgm/seria.ogg"),
	Journey.STREET: TOWN,
	Journey.ARTISAN: TOWN,
	Journey.MARKET: TOWN,
	Journey.PORT: TOWN,
	Journey.WAYSTATION: preload("res://art/bgm/暗黑城（旧）.ogg"),
	Journey.DUSK_SELECT: preload("res://art/bgm/暗黑城（旧）.ogg"),
	"res://world/wailing_mine.tscn": preload("res://art/bgm/痛苦之村列瑟芬.ogg"),
	"res://world/hollow_keep.tscn": preload("res://art/bgm/城主宫殿.ogg"),
	Journey.SELECT: preload("res://art/bgm/埃尔文防线.ogg"),
	Journey.TIDE_SELECT: TOWN,
	Journey.TAVERN: preload("res://art/bgm/moonlight.ogg"),
	"res://world/forest.tscn": LORIEN,
	Journey.FORGE_SCENE: preload("res://art/bgm/billmark.ogg"),
	"res://world/drain.tscn": LORIEN,
	"res://world/astral.tscn": LORIEN,
	"res://world/whale_harbor.tscn": POLAR_DAY,
	"res://world/tide_sanctum.tscn": POLAR_DAY,
	Journey.PUPPET_SCENE: preload("res://art/bgm/puppet_vestibule.ogg"),
	Journey.RESULT: BATTLE,
	Journey.TOWER: BATTLE,
	Journey.TOWER_RESULT: BATTLE,
	Journey.TRAINING: BATTLE,
}
# Bosses with a dedicated theme, including the seal breaking midway through the sword fight.
const ENCOUNTER_TRACKS := {
	"apophis":"诺伊佩拉boss", "apophis_unbound":"邪龙之墓boss", "abyss":"深渊",
	"niulai_boss":"比尔马克帝国试验场boss", "borodin":"城主宫殿boss", "headless_ride":"幽灵列车boss",
	"storm_goblin":"雷电哥布林", "ice_sorceress":"冰雪宫殿boss", "fire_sorceress":"格拉卡boss",
	"heart_oracle":"神殿外围boss", "wind_anchor":"神殿外围boss",
}
# Rotate Endless Tower BGM in 5-floor stages so climbing keeps musical continuity.
const TOWER_ROOMS := [
	"迷妄之塔","无尽1","无尽2","无尽3","格兰之森","格拉卡","猛毒雷鸣废墟","哥布林王国",
	"悬空城","龙人之塔","石巨人","斯顿雪域","山脊","冰心少年","冰雪宫殿","冰龙斯卡撒",
	"堕落的盗贼","迷乱之村哈穆林","绿都格罗尼兹","蠕动之城","疑惑之村","幽灵列车",
	"天界","根特南门","根特北门","根特防御战","补给阻断站","卡特勒追击战","兰卢蒂斯的鹰犬","夺回西部线","谜之觉悟",
]
const TOWER_GUARDIANS := [
	"死亡之塔","黑暗悬廊boss","猛毒雷鸣废墟boss","石巨人boss","冰龙斯卡撒boss","堕落的盗贼boss","迷乱之村哈穆林boss",
	"蠕动之城boss","疑惑之村boss","痛苦之村boss","根特北门boss","根特防御战boss","空空伊","夺回西部线boss","黑暗悬廊boss（2）",
]
const TRAINING_TRACKS := ["老版PK场背景音乐","PK (1)","PK(2)","PK(3)","PK(4)","PK(5)","PK(6)","PK(7)"]
var training_visits := 0
var requested: AudioStream
var fade: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().scene_changed.connect(_follow_scene)
	# Starting the project installs the main scene without emitting scene_changed.
	_follow_scene.call_deferred()

func _exit_tree() -> void:
	if fade:
		fade.kill()
	stop()
	stream = null

func _follow_scene() -> void:
	var scene := get_tree().current_scene
	if scene == null: return
	if scene.has_signal("battle_music_changed") and not scene.is_connected("battle_music_changed",_refresh):
		scene.connect("battle_music_changed",_refresh)
	if scene.scene_file_path == Journey.TRAINING and not scene.has_meta("training_track"):
		scene.set_meta("training_track",TRAINING_TRACKS[training_visits % TRAINING_TRACKS.size()])
		training_visits += 1
	_refresh()

func _track_title(scene: Node) -> String:
	var path := scene.scene_file_path
	var encounter: String = scene.music_encounter if scene.has_signal("battle_music_changed") else ""
	if path == Journey.TOWER:
		var floor_number := maxi(1, Journey.tower_floor)
		var band := floori((floor_number - 1) / 5.0)
		return TOWER_ROOMS[band % TOWER_ROOMS.size()]
	if ENCOUNTER_TRACKS.has(encounter): return ENCOUNTER_TRACKS[encounter]
	if path == Journey.PUPPET_SCENE and encounter == "forge_boss": return "人偶玄关boss"
	if path == Journey.TRAINING: return scene.get_meta("training_track")
	if path == Journey.RESULT and Journey.won and Journey.new_time_record: return "漫画开场"
	if path == Journey.MARKET: return "赫顿玛尔（旧）"
	return ""

func _refresh() -> void:
	var scene := get_tree().current_scene
	if scene == null: return
	var title := _track_title(scene)
	var next: AudioStream = TRACKS.get(scene.scene_file_path) if title.is_empty() else load("res://art/bgm/%s.ogg" % title)
	if requested == next:
		return
	requested = next
	if fade:
		fade.kill()
	fade = create_tween()
	if playing and stream != next:
		fade.tween_property(self,"volume_db",-55.0,0.18)
	fade.tween_callback(_start_track.bind(next))
	if next:
		var level := _target_level(scene.scene_file_path)
		fade.tween_property(self,"volume_db",level,0.32)

func _target_level(scene_path: String) -> float:
	return Journey.debug_bgm_db + (5.0 if scene_path in [Journey.LOGIN, Journey.ROSTER] else 0.0)

func apply_debug_volume() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if fade:
		fade.kill()
	volume_db = _target_level(scene.scene_file_path)

func _start_track(next: AudioStream) -> void:
	if playing and next == stream:
		return
	stop()
	stream = next
	if next:
		volume_db = -55.0
		play()
