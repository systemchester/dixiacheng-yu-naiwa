class_name SoulHandFx
extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 噬魂之手视觉容器：挂在玩家 Sprite 下（跟随身体），随 facing 整体镜像。
## 吸取阶段 = 红色粒子循环叠在手部位置（容器原点即拳头 SOUL_GRASP_HAND_OFFSET）；
## 喷出时刻 = 星芒在喷流位置闪现 0.1 秒，随后喷流三叠（横喷+火环+尖刺）同位叠放
##            同时播一遍，最长一段播完后整个容器自毁。
## 全部图层用加色混合（DNF 惯例）：素材里的黑底/黑影自然消隐，只留红光。

const ABSORB_FRAMES: SpriteFrames = preload("res://art/fx_shand_absorb_frames.tres")
const BURST_TEXTURE: Texture2D = preload("res://art/fx_shand_burst.png")
const SPIT_FRAMES: SpriteFrames = preload("res://art/fx_shand_spit_frames.tres")

const BURST_TIME := 0.1                      # 星芒闪现时长（约 2 帧@18fps）
const SPIT_OFFSET := Vector2(110.0, -20.0)   # 喷流中心相对拳头落点的偏移（手前方、约对准被喷目标身体高度，游戏内可调）

var _player: Node = null          # 用于每帧同步 facing 镜像
var _base_x := 0.0                # 锚点基准 x（Sprite 局部，朝右值）；每帧按 facing 镜像
var _absorb_root: Node2D = null   # 吸取阶段图层（喷出时隐藏）
var _spit_root: Node2D = null     # 喷出阶段图层（星芒 + 三叠喷流）
var _burst: Sprite2D = null       # 星芒单帧
var _pulse_sound: AudioStreamPlayer2D


static func spawn(parent: Node, where: Vector2, facing: int, player: Node) -> SoulHandFx:
	var fx: SoulHandFx = SoulHandFx.new()
	parent.add_child(fx)
	# Sprite 用 flip_h 翻转（不带动子节点），锚点必须自行按 facing 镜像
	fx.position = Vector2(where.x * facing, where.y)
	fx.scale = Vector2(facing, 1.0)
	fx.z_index = 14
	fx._player = player
	var cfg: Dictionary = FxTuner.get_override(&"soul_hand")
	var off: Vector2 = cfg.get("offset", where) if not cfg.is_empty() else where
	fx.position = Vector2(off.x * facing, off.y)
	fx._base_x = off.x
	FxTuner.apply(fx, &"soul_hand", facing)
	if not cfg.is_empty():
		fx.position = Vector2(off.x * facing, off.y)
	return fx


func _ready() -> void:
	_absorb_root = Node2D.new()
	add_child(_absorb_root)
	var particles := AnimatedSprite2D.new()
	particles.sprite_frames = ABSORB_FRAMES
	particles.animation = &"absorb"
	# 粒子内容无黑，用默认正向混合：抠白留下的近白过渡边（alpha≈15%）在正向混合下不可见；
	# 若挂加色混合会把整圈近白边缘叠成白雾（2026-11-21 实测教训）。
	_absorb_root.add_child(particles)
	PixelFX.play_clip(particles)


func _process(_delta: float) -> void:
	# 面朝方向镜像：内容 scale.x 翻转 + 锚点 x 翻到手的那一侧
	if _player != null:
		scale.x = _player.facing
		position.x = _base_x * _player.facing


## 加色混合材质（黑底/黑影自然消隐）；每图层共享同一份实例。
static func _add_blend() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return mat


func charge_pulse(charges: int) -> void:
	_absorb_root.scale = Vector2.ONE*(1.08+0.05*charges)
	_absorb_root.modulate = Color(1.18,0.82,0.85)
	var pulse := create_tween().set_parallel()
	pulse.tween_property(_absorb_root,"scale",Vector2.ONE*(1.0+0.035*charges),0.16)
	pulse.tween_property(_absorb_root,"modulate",Color.WHITE,0.16)
	if is_instance_valid(_player) and _player.ha_enabled:
		if not is_instance_valid(_pulse_sound):
			_pulse_sound = AudioStreamPlayer2D.new()
			_pulse_sound.stream = preload("res://art/sfx/body_landing.wav")
			_pulse_sound.volume_db = -16
			add_child(_pulse_sound)
		_pulse_sound.pitch_scale = 0.85+0.17*charges
		_pulse_sound.play()

## 喷出时刻：吸取粒子退场，星芒与三叠喷流播放后自毁。
func play_spit(charges := 0) -> void:
	# 喷出的方向和落点固定在释放瞬间，收招转身时与命中判定保持一致。
	if is_instance_valid(_player):
		reparent(_player.get_parent(),true)
		_player = null
		set_process(false)
	_absorb_root.visible = false
	_spit_root = Node2D.new()
	_spit_root.position = SPIT_OFFSET
	_spit_root.scale = Vector2(1.0+0.12*charges,1.0+0.06*charges)
	add_child(_spit_root)
	_burst = Sprite2D.new()
	_burst.texture = BURST_TEXTURE
	_burst.material = _add_blend()
	_spit_root.add_child(_burst)
	var streams: Array[AnimatedSprite2D] = []
	for anim: StringName in [&"spit_a", &"spit_b", &"spit_c"]:
		var stream := AnimatedSprite2D.new()
		stream.sprite_frames = SPIT_FRAMES
		stream.animation = anim
		stream.material = _add_blend()
		_spit_root.add_child(stream)
		PixelFX.play_clip(stream)
		streams.append(stream)
	streams[0].animation_finished.connect(queue_free)
	var tw := create_tween()
	tw.tween_interval(BURST_TIME)
	tw.tween_callback(_hide_burst)


func _hide_burst() -> void:
	if _burst != null and is_instance_valid(_burst):
		_burst.visible = false


## 被打断时直接退场（不出喷出）。
func abort() -> void:
	queue_free()
