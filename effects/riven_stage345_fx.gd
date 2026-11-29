class_name RivenStage345Fx
extends Node2D

## 二次觉醒·三四五阶段特效（用户 2026-11-25 自创自由序列 52 帧成品）。
## 数据源：素材/二觉大奶狗/3狗站立阶段/三四五.png（512 网格缩 384，见 tools/make_riven_stage345_fx.py）。
##
## 结构（52 帧 @30fps = 1.7333s，非循环，普通混合）：
##   0-5    变身过渡（白线稿→淡金→金蛙渐显）
##   6-17   金蛙站立/蓄力动作
##   18-23  蛙 → 螺旋风暴条带团
##   24-29  金球+轨道环+火舌
##   30-47  龙卷风三档渐大
##   48-51  收尾→收球→星爆→大爆闪
##
## 层级/混合（用户 2026-11-25 拍板）：普通混合，挂在二阶段 allinone（z15）下方 z14。
## 触发：二阶段倒数第三帧（allinone 帧21，elapsed=0.7s）由 player._awaken2_motion 起播。
## 挂点：挂 Player 节点（本体 Sprite 已隐藏不受连累）；锚点按 sheet 蛙期脚底
## (384 画布 y≈315.75，相对画布中心 +123.75) 对齐地面（Player 原点=脚底）→ y=-124。
## sheet 内自带金蛙/风暴/龙卷演出，本体 sprite 保持隐藏，本 fx 即银幕主体。
## 爆闪末帧（50-51 满格）播完 animation_finished 自毁；本体恢复由 player 侧 _start(idle) 处理。

const STAGE_FRAMES: SpriteFrames = preload("res://art/fx_riven_stage345_frames.tres")
## 整体放大倍数（用户 2026-11-25 实机看后拍板：特效放大 1 倍=2x，底部仍贴地）。
const SCALE := 2.0
## sheet 蛙期脚底在未缩放容器局部的偏移：-(315.75 - 192) = -123.75 ≈ -124。
## 缩放后容器 y = BASE_Y * SCALE，保证内容底边（局部 +124×SCALE）仍落在地面（Player 原点=脚底）。
## 龙卷期浮 ~6px×SCALE，尘土扩散可接受；实机微调只动本常量。
const BASE_Y := -124.0
const Z_STAGE := 14

var _main: AnimatedSprite2D
var _speed := 1.0

## 挂到 Player 节点；facing: 1=右 / -1=左；speed: 播放倍速。
static func spawn(player: Node2D, facing: int, speed := 1.0) -> RivenStage345Fx:
	var fx := RivenStage345Fx.new()
	fx._speed = maxf(speed, 0.01)
	player.add_child(fx)
	fx.position = Vector2(0.0, BASE_Y * SCALE)
	fx.scale = Vector2(float(facing) * SCALE, SCALE)
	FxTuner.apply(fx, &"awaken2_stage345", facing)
	return fx

# The hot core of atlas frame 50 lies at (193, 191) on its 384px canvas.
func star_center() -> Vector2:
	return _main.to_global(Vector2(1.0, -1.0))

func _ready() -> void:
	_main = AnimatedSprite2D.new()
	_main.sprite_frames = STAGE_FRAMES
	_main.centered = true  # 画布中心即容器原点（锚点见 BASE_Y 注释）
	_main.z_index = Z_STAGE
	_main.speed_scale = _speed
	add_child(_main)
	_main.play(&"riven_stage345")
	_main.animation_finished.connect(queue_free)
