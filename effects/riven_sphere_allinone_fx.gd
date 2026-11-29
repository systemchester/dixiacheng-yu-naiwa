class_name RivenSphereAllInOneFx
extends Node2D

## 二次觉醒·一二阶段合并特效（用户 2026-11-25 自创自由序列 24 帧成品）。
## 数据源：素材/二觉大奶狗/2球阶段/一二.png（512 网格缩 384，见 tools/make_riven_sphere_allinone_fx.py）。
##
## 结构（24 帧 @30fps = 0.8s，非循环）：
##   0-11  金雾聚球（阶段1）
##   12-21 实心金球+尘土垫座（阶段2；引擎侧帧12 起隐藏本体，口径沿用旧球体阶段）
##   22-23 爆开（星形爆→大白爆闪）
##
## 挂点：挂 Player 节点（不挂 Sprite！帧12 起本体 Sprite 会被隐藏，挂 Sprite 下会被连带隐藏），
## 位置=身体中心（沿用旧 RivenSphereFx.BODY_CENTER 用户实机拍板 -98），scale.x=facing 镜像。
## 旧 RivenCastFx（阶段1 金雾血气）与 RivenSphereFx（双层金球）由本脚本替代，旧文件留档不删。

const ALL_FRAMES: SpriteFrames = preload("res://art/fx_riven_sphere_allinone_frames.tres")
## 奶蛙身体中心在 Player 局部的坐标（沿用旧 RivenSphereFx 用户实机拍板值）。
const BODY_CENTER := Vector2(0.0, -98.0)
const Z_MAIN := 15
## 尾帧透明度渐降（用户 2026-11-25 拍板）：最后 6 帧（18-23，球体持续+爆开）
## modulate.a 从 100% 线性降到 70%，为下方三四五阶段（z14，帧21 起播）透出让层。
const FADE_START_FRAME := 18
const FADE_END_FRAME := 23
const FADE_END_ALPHA := 0.7

var _main: AnimatedSprite2D

var _speed := 1.0

## 挂到 Player 节点；facing: 1=右 / -1=左；speed: 播放倍速。
static func spawn(player: Node2D, facing: int, speed := 1.0) -> RivenSphereAllInOneFx:
	var fx := RivenSphereAllInOneFx.new()
	fx._speed = maxf(speed, 0.01)
	player.add_child(fx)
	fx.position = BODY_CENTER
	fx.scale = Vector2(float(facing), 1.0)
	FxTuner.apply(fx, &"awaken2_sphere", facing)
	return fx

func _ready() -> void:
	_main = AnimatedSprite2D.new()
	_main.sprite_frames = ALL_FRAMES
	_main.centered = true  # 画布中心即容器原点（身体中心）
	_main.z_index = Z_MAIN
	_main.speed_scale = _speed
	add_child(_main)
	_main.play(&"riven_sphere_allinone")
	_main.animation_finished.connect(queue_free)

func _process(_delta: float) -> void:
	# 帧18 起 alpha 线性渐降：18=1.0 → 23=0.7（帧 21=0.82，三四五透出时球体已半让层）。
	if _main.frame >= FADE_START_FRAME:
		var t := clampf(float(_main.frame - FADE_START_FRAME) / float(FADE_END_FRAME - FADE_START_FRAME), 0.0, 1.0)
		_main.modulate.a = 1.0 - (1.0 - FADE_END_ALPHA) * t
