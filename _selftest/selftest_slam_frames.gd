extends Node2D

# 崩山击 / 崩山裂地斩 帧序自测（奶蛙动画二次修改后）：
# slam        = F94,F95,F96,F97,F66,F69          起跳4帧 → 空中定格F66 → 落地F69×3
# earth_crush = F151×7,F95,F96,F97,F66,F69       准备7帧 → 起跳3帧/升空维持F97 → 下落F66 → 落地F69×7
# 断言：帧数、空中上升/下落姿态、空中不提前触发落地命中、落地姿态与保持时长。

var _pass := 0
var _fail := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[SLAMF] PASS ", label)
	else:
		_fail += 1
		print("[SLAMF] FAIL ", label)

func _air_state(p, action: StringName, elapsed: float, lift: float) -> void:
	p._start(action)
	p.slam_launched = true
	p.elevation = 60.0
	p.lift_speed = lift
	p.slam_land_hold = 0.0
	p.elapsed = elapsed

func _land_state(p, action: StringName) -> void:
	p._start(action)
	p.slam_launched = true
	p.elevation = 0.001
	p.lift_speed = -1000.0
	p.slam_land_hold = 0.0
	p.elapsed = 0.5

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	var main := packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var p = main.get_node("Actors/Player")
	var sf: SpriteFrames = p.sprite.sprite_frames

	# 1) 结构：帧数
	var slam_n := sf.get_frame_count(&"slam")
	var crush_n := sf.get_frame_count(&"earth_crush")
	_check("slam 帧数=6 (F94-97+F66+F69)", slam_n == 6)
	_check("earth_crush 帧数=12 (7xF151+F95-97+F66+F69)", crush_n == 12)

	# 2) 纹理一致性：空中定格格与 saber 段 F66(idx18) 同 region
	var t_slam: Texture2D = sf.get_frame_texture(&"slam", 4)
	var t_crush: Texture2D = sf.get_frame_texture(&"earth_crush", 10)
	var t_f66: Texture2D = sf.get_frame_texture(&"saber", 18)
	_check("slam idx4 = F66 纹理", t_slam is AtlasTexture and t_f66 is AtlasTexture \
		and (t_slam as AtlasTexture).region == (t_f66 as AtlasTexture).region)
	_check("earth_crush idx10 = F66 纹理", t_crush is AtlasTexture \
		and (t_crush as AtlasTexture).region == (t_f66 as AtlasTexture).region)

	# 3) slam 空中定格 F66(idx4)，空中不提前触发落地
	_air_state(p, &"slam", 0.5, 0.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("崩山击空中姿态=F66(idx4)", p.sprite.frame == 4 and p.sprite.animation == &"slam")
	_check("崩山击空中不提前触发落地", p.slam_land_hold == 0.0)

	# 4) earth_crush 上升：起跳后 air_t 小 → F95(idx7)；air_t 大 → 维持 F97(idx9)
	_air_state(p, &"earth_crush", 7.0 / 18.0 + 0.01, 467.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("崩山裂地斩起跳帧=F95(idx7)", p.sprite.frame == 7 and p.sprite.animation == &"earth_crush")
	_air_state(p, &"earth_crush", 0.6, 467.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("崩山裂地斩升空维持F97(idx9)", p.sprite.frame == 9)
	# 5) earth_crush 下落：全程 F66(idx10)
	_air_state(p, &"earth_crush", 0.6, -300.0)
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("崩山裂地斩下落=F66(idx10)", p.sprite.frame == 10)
	_check("崩山裂地斩空中不提前触发落地", p.slam_land_hold == 0.0)

	# 6) 落地姿态 = 末帧 F69（idx slam 5 / earth_crush 11），保持计时已启动
	#    （同一次调用内 hold 已扣 1 帧 delta，故只断言区间）
	_land_state(p, &"slam")
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("崩山击落地姿态=F69(idx5)+保持中(3帧)", p.sprite.frame == 5 \
		and p.slam_land_hold > 0.0 and p.slam_land_hold < 3.0 / 18.0)
	_land_state(p, &"earth_crush")
	p._slam_motion(Vector2.ZERO, 0.016)
	_check("崩山裂地斩落地姿态=F69(idx11)+保持中(7帧)", p.sprite.frame == 11 \
		and p.slam_land_hold > 0.0 and p.slam_land_hold < 7.0 / 18.0)

	print("[SLAMF] TOTAL pass=%d fail=%d" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)
