# 奶蛙 ha 音效挂载回归：场景结构 + 随机器 + 脚本编译（2026-11-22）
extends SceneTree

var _failed := false

func _bad(m: String) -> void:
	_failed = true
	print("  FAIL: " + m)

func _ok(c: bool, m: String) -> void:
	if c: print("  OK   " + m)
	else: _bad(m)

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	# 1) 场景加载 + Ha 节点存在且类型正确
	var scene: PackedScene = load("res://actors/player.tscn") as PackedScene
	_ok(scene != null, "player.tscn 可加载")
	if scene == null:
		print("结果: FAIL")
		quit(1)
		return
	var root_node: Node = scene.instantiate()
	var ha := root_node.get_node_or_null("Ha") as AudioStreamPlayer2D
	_ok(ha != null, "Ha 节点存在且为 AudioStreamPlayer2D")
	# 2) 随机器含 5 条流，全部非空
	var rnd: AudioStreamRandomizer = null
	if ha != null:
		rnd = ha.stream as AudioStreamRandomizer
	_ok(rnd != null, "Ha.stream 是 AudioStreamRandomizer")
	if rnd != null:
		_ok(rnd.streams_count == 5, "随机器流数 = 5（实测 %d）" % rnd.streams_count)
		var bad := 0
		for i in rnd.streams_count:
			if rnd.get_stream(i) == null:
				bad += 1
		_ok(bad == 0, "5 条流全部非空（坏 %d 条）" % bad)
	if ha != null:
		_ok(ha.volume_db == -12.0, "Ha 音量 -12dB（实测 %.1f）" % ha.volume_db)
		_ok(ha.max_polyphony == 3, "Ha 最大复音 3（实测 %d）" % ha.max_polyphony)
	# 2b) 五个技能语音节点：流正确、-12dB
	var skill_nodes := {
		"BloodBuff": "res://art/sfx/blood_buff.wav",
		"Frenzy": "res://art/sfx/frenzy.wav",
		"SoulSeal": "res://art/sfx/soul_seal.wav",
		"EarthCrush": "res://art/sfx/earth_crush.wav",
		"AwakenFull": "res://art/sfx/naiwa_full.mp3",
	}
	for node_name in skill_nodes:
		var sp := root_node.get_node_or_null(NodePath(node_name)) as AudioStreamPlayer2D
		_ok(sp != null, "%s 节点存在且为 AudioStreamPlayer2D" % node_name)
		if sp != null:
			var expect: AudioStream = load(skill_nodes[node_name])
			_ok(sp.stream == expect, "%s.stream = %s" % [node_name, skill_nodes[node_name]])
			_ok(sp.volume_db == -12.0, "%s 音量 -12dB（实测 %.1f）" % [node_name, sp.volume_db])
			if node_name == "Frenzy":
				_ok(sp.max_polyphony == 2, "Frenzy 最大复音 2（实测 %d）" % sp.max_polyphony)
	root_node.free()
	# 3) player.gd 编译通过 + J 普攻分支存在
	var ps: GDScript = ResourceLoader.load("res://actors/player.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_ok(ps != null and ps.can_instantiate(), "player.gd 编译通过")
	var src := (load("res://actors/player.gd") as GDScript).source_code
	_ok(src.contains("$Ha.play()"), "普攻命中分支含 $Ha.play()")
	_ok(src.contains("var ha_enabled := true"), "ha_enabled 开关变量存在")
	_ok(src.contains("KEY_F5"), "F5 键检测存在")
	_ok(src.count("$BloodBuff.play()") == 2, "BloodBuff 支持快捷键和指令（实测 %d）" % src.count("$BloodBuff.play()"))
	_ok(src.count("$Frenzy.play()") == 3, "Frenzy 支持快捷键、指令和怒气爆发首段（实测 %d）" % src.count("$Frenzy.play()"))
	_ok(src.count("$SoulSeal.play()") == 1, "SoulSeal 只在按下时播（实测 %d）" % src.count("$SoulSeal.play()"))
	_ok(src.count("$EarthCrush.play()") == 2, "EarthCrush 2 处：崩山系按键 + T 挂刀起手（实测 %d）" % src.count("$EarthCrush.play()"))
	_ok(src.count("$AwakenFull.play()") == 1, "AwakenFull 1 处：拔刀砸地完整原声（实测 %d）" % src.count("$AwakenFull.play()"))
	_ok(src.contains("$Swing.play()"), "攻击保留挥刀音效")
	var guarded := RegEx.new()
	for voice in ["Ha", "BloodBuff", "Frenzy", "SoulSeal", "EarthCrush", "AwakenFull"]:
		var call := "$%s.play()" % voice
		guarded.compile(r"if [^\n]*ha_enabled:[ \t]*(?:\n[ \t]+)?\$%s\.play\(\)" % voice)
		_ok(src.count(call)>0 and guarded.search_all(src).size()==src.count(call), "%s 每个播放入口都受 F5 开关控制" % voice)
	# 4) 素材文件在盘
	for i in range(1, 6):
		_ok(FileAccess.file_exists("res://art/ha/attack_ha_%d.wav" % i), "attack_ha_%d.wav 在盘" % i)
	for f in ["blood_buff", "frenzy", "soul_seal", "earth_crush"]:
		_ok(FileAccess.file_exists("res://art/sfx/%s.wav" % f), "art/sfx/%s.wav 在盘" % f)
	_ok(FileAccess.file_exists("res://art/sfx/naiwa_full.mp3"), "art/sfx/naiwa_full.mp3 在盘")
	# 6) HUD 提示
	var hud: GDScript = ResourceLoader.load("res://arena/hud.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_ok(hud != null and hud.can_instantiate(), "hud.gd 编译通过")
	var hud_src := (load("res://arena/hud.gd") as GDScript).source_code
	_ok(hud_src.contains("F5 音效"), "HUD 底栏含 F5 音效状态提示")
	_ok(hud_src.contains("player.ha_enabled"), "HUD 读取 player.ha_enabled")
	_ok(hud_src.contains("切换角色语音与战斗命中音效"), "F1 帮助页含 F5 条目")
	# 5) 顺带扫 actors 目录全部脚本编译（编译守卫）
	var files: Array[String] = []
	_collect("res://actors", files)
	var bad_scripts: Array[String] = []
	for p in files:
		var s: GDScript = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		if s == null or not s.can_instantiate():
			bad_scripts.append(p)
	_ok(bad_scripts.is_empty(), "actors 目录 %d 个脚本全部编译通过（坏 %s）" % [files.size(), str(bad_scripts)])
	print("结果: %s" % ("PASS" if not _failed else "FAIL"))
	quit(0 if not _failed else 1)

func _collect(path: String, out: Array[String]) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if not n.begins_with("."):
			var full := path.path_join(n)
			if d.current_is_dir():
				_collect(full, out)
			elif n.ends_with(".gd"):
				out.append(full)
		n = d.get_next()
	d.list_dir_end()
