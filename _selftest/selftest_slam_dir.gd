extends Node2D

var _pass := 0
var _fail := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[SLAMDIR] PASS ", label)
	else:
		_fail += 1
		print("[SLAMDIR] FAIL ", label)

func _air_state(p, dir: int) -> void:
	# 构造一个「已起跳、在空中」的崩山击状态，facing 设为 dir
	p._start(&"slam")
	p.facing = dir
	p.slam_launched = true
	p.elevation = 60.0
	p.lift_speed = 0.0
	p.elapsed = 0.5

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	var main := packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var p = main.get_node("Actors/Player")

	# 1) 起跳朝右，空中传入向左输入 → facing 与速度都不该翻转
	_air_state(p, 1)
	p._slam_motion(Vector2.LEFT, 0.016)
	_check("崩山击空中按左不转方向(朝右锁)", p.facing == 1)
	_check("崩山击空中速度仍向右", p.velocity.x > 0.0)

	# 2) 起跳朝左，空中传入向右输入 → 同样不该翻转
	_air_state(p, -1)
	p._slam_motion(Vector2.RIGHT, 0.016)
	_check("崩山击空中按右不转方向(朝左锁)", p.facing == -1)
	_check("崩山击空中速度仍向左", p.velocity.x < 0.0)

	# 3) 崩山裂地斩同样不允许空中转向（回归，本来就不转）
	p._start(&"earth_crush")
	p.facing = 1
	p.slam_launched = true
	p.elevation = 60.0
	p.lift_speed = 0.0
	p.elapsed = 0.5
	p._slam_motion(Vector2.LEFT, 0.016)
	_check("崩山裂地斩空中不转方向", p.facing == 1 and p.velocity.x > 0.0)

	print("[SLAMDIR] TOTAL pass=%d fail=%d" % [_pass, _fail])
	get_tree().quit()
