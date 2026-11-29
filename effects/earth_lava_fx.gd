class_name EarthLavaFx
extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 崩山裂地斩落地岩浆特效（三层复合、世界空间、随落地点生成）：
## 1) 基底层：地面裂纹 11 帧 @10fps（1.1s）播一次，末帧保持到整个特效结束。
## 2) 抛石层：t=0 起，从基地区域随机点抛出小石头（抛物线、两侧随机方向+随机初速），
##    间隔 0.1-0.2s，一直抛到特效结束；石头飞出落回地面高度后消失。
## 3) 血柱层：基底播完后 0.5s（t=1.6s）开始，每 0.05s 一根血柱（两种组件随机），1.5s 共 30 根；
##    每根播自己的 7 帧（0.7s）后消失；血柱段每 0.1s 由 damage_cb 触发一次范围伤害（共 15 次）。
## 时间轴：t=0 落地 → 1.1 基底播完 → 1.6 血柱开始 → 3.1 全部结束。
## 用法：EarthLavaFx.spawn(parent, player_pos, facing, damage_cb)
##   player_pos 为角色脚点世界坐标；基底中心=剑尖（BASE_OFFSET 沿面向镜像）。
##   damage_cb: Callable(origin: Vector2)，player 侧绑定 Combat.strike_area 与伤害数值。

const BASE_FRAMES: SpriteFrames = preload("res://art/fx_lava_base_frames.tres")
const ROCK_FRAMES: SpriteFrames = preload("res://art/fx_lava_rock_frames.tres")
const PILLAR1_FRAMES: SpriteFrames = preload("res://art/fx_lava_pillar1_frames.tres")
const PILLAR2_FRAMES: SpriteFrames = preload("res://art/fx_lava_pillar2_frames.tres")

## 基底中心（剑尖）相对角色脚点的偏移，x 沿面向方向镜像。估放初值，游戏内截图后微调。
const BASE_OFFSET := Vector2(140.0, -35.0)
## 血柱/抛石的随机分布半椭圆（基底内容区近似）。
const BASE_HALF := Vector2(200.0, 60.0)
## 血柱伤害范围半径（供 player 侧 strike_area 使用）。
const DAMAGE_RADIUS := 220.0

const BASE_ANIM_TIME := 1.1      # 基底 11 帧 @10fps
const PILLAR_DELAY := 0.5        # 基底播完后到血柱开始的空窗
const PILLAR_DURATION := 1.5     # 血柱爆发总时长
const PILLAR_INTERVAL := 0.05    # 每 0.05s 一根 → 30 根
const DAMAGE_INTERVAL := 0.1     # 每 0.1s 一次伤害 → 15 次
const ROCK_GRAVITY := 900.0
const FX_Z := 15                 # 与 SlamLandFx 同层；基底再压低、石头抬高层

const _pillar_frames_arr: Array = [PILLAR1_FRAMES, PILLAR2_FRAMES]
const _pillar_heights: Array = [135.0, 181.0]

var t := 0.0
var damage_cb: Callable = Callable()
var _pillar_spawned := 0
var _damage_ticks := 0
var _next_pillar_at := BASE_ANIM_TIME + PILLAR_DELAY
var _next_damage_at := BASE_ANIM_TIME + PILLAR_DELAY
var _next_rock_at := 0.0
var _rng := RandomNumberGenerator.new()


static func spawn(parent: Node, player_pos: Vector2, facing: int, on_damage := Callable()) -> EarthLavaFx:
	var fx: EarthLavaFx = EarthLavaFx.new()
	fx.damage_cb = on_damage
	fx._rng.randomize()
	parent.add_child(fx)
	fx.global_position = player_pos + Vector2(BASE_OFFSET.x * float(facing), BASE_OFFSET.y)
	fx.z_index = FX_Z

	# 基底层：中心即锚点，播一次后自动停在末帧
	var base := AnimatedSprite2D.new()
	base.sprite_frames = BASE_FRAMES
	base.centered = true
	base.flip_h = facing < 0
	base.z_index = -2
	base.animation_finished.connect(func() -> void: base.pause())
	PixelFX.play_clip(base,&"default")
	fx.add_child(base)
	FxTuner.apply(fx, &"earth_lava", facing)
	return fx


func _process(delta: float) -> void:
	_tick(delta)


func _tick(delta: float) -> void:
	t += delta
	_tick_rocks(delta)
	# 血柱段：t=1.6s 起 1.5s，每 0.05s 一根
	if t >= _next_pillar_at and _pillar_spawned < 30:
		_spawn_pillar()
		_next_pillar_at += PILLAR_INTERVAL
	# 伤害段：血柱开始后每 0.1s 一次，共 15 次
	if damage_cb.is_valid() and t >= _next_damage_at and _damage_ticks < 15:
		_damage_ticks += 1
		damage_cb.call(global_position)
		_next_damage_at += DAMAGE_INTERVAL
	# 整个动画结束
	if t >= BASE_ANIM_TIME + PILLAR_DELAY + PILLAR_DURATION:
		set_process(false)
		queue_free()


func _tick_rocks(delta: float) -> void:
	# 抛石：从基地区域随机点抛出，直到特效结束
	if t < BASE_ANIM_TIME + PILLAR_DELAY + PILLAR_DURATION and t >= _next_rock_at:
		_spawn_rock()
		_next_rock_at = t + _rng.randf_range(0.1, 0.2)
	# 已抛出的石头按抛物线运动，落回地面高度后消失
	for child in get_children():
		if child is AnimatedSprite2D and child.has_meta(&"rock_vel"):
			var vel: Vector2 = child.get_meta(&"rock_vel")
			vel.y += ROCK_GRAVITY * delta
			child.position += vel * delta
			child.set_meta(&"rock_vel", vel)
			if child.position.y > 40.0:  # 落回锚点水平面之下 → 消失
				child.queue_free()


func _spawn_pillar() -> void:
	_pillar_spawned += 1
	var which := _rng.randi_range(0, 1)
	var p := AnimatedSprite2D.new()
	p.sprite_frames = _pillar_frames_arr[which]
	p.centered = true
	p.flip_h = _rng.randf() < 0.5
	# 血柱底边贴在基地区域随机点（画布底边≈地面）
	var ground := _random_in_base()
	p.position = Vector2(ground.x, ground.y - _pillar_heights[which] * 0.5 + 8.0)
	p.z_index = 2
	p.scale = Vector2.ONE * _rng.randf_range(0.85, 1.25)
	p.animation_finished.connect(p.queue_free)
	add_child(p)
	PixelFX.play_clip(p,&"default")


func _spawn_rock() -> void:
	var r := AnimatedSprite2D.new()
	r.sprite_frames = ROCK_FRAMES
	r.centered = true
	r.flip_h = _rng.randf() < 0.5
	r.z_index = 3
	r.position = _random_in_base()
	# 两侧随机方向 + 随机初速
	var speed := _rng.randf_range(80.0, 180.0)
	var dir := 1.0 if _rng.randf() < 0.5 else -1.0
	r.set_meta(&"rock_vel", Vector2(dir * speed, _rng.randf_range(-420.0, -260.0)))
	add_child(r)
	r.play(&"default")


## 基底椭圆内均匀随机点（相对锚点）。
func _random_in_base() -> Vector2:
	var ang := _rng.randf_range(0.0, TAU)
	var rad := sqrt(_rng.randf())
	return Vector2(cos(ang) * rad * BASE_HALF.x, sin(ang) * rad * BASE_HALF.y * 0.6)


## 当前仍在飞行的石头数（自测用）。
func _count_rocks() -> int:
	var n := 0
	for child in get_children():
		if child is AnimatedSprite2D and child.has_meta(&"rock_vel") and not child.is_queued_for_deletion():
			n += 1
	return n
