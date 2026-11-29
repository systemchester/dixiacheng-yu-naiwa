class_name AwakenLavaFx
extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 觉醒「砸地→熔岩冲天迸发」演出编排（2026-11-22 用户授权按 effect319 素材库自主组装）。
## 素材规则：透明底普通叠加（Normal），黑底目录已 key_black 反解为透明底同样 Normal；
## d 层在下 n 层在上。帧率全部 18fps 与本体同步。
## 用法：
##   AwakenLavaFx.spawn_base_d(sprite, facing)  F135 蓄力首帧：地面岩石被顶破（split-d 12 帧
##                                              0.67s），在冲天火光之前先播（用户 18:14 拍板）
##   AwakenLavaFx.spawn_base_n(sprite, facing)  F138 首帧：熔岩圈基底（split-n1 真透明素材
##                                              直接用，4→0→1→2→3），播完定格末帧保持到
##                                              整个动画结束（BASE_HOLD 秒后淡出）
##   AwakenLavaFx.spawn_burst(scene, where)    F140 命中：大爆闪+金色星芒+火星+烟+飞天石头×2
##                                             （白光柱已删——用户 18:09 验收认为像半截火柱）
##   AwakenLavaFx.spawn_pillar(scene, where, facing, rock_count=-1)
##                                             awaken_tick 每段：火柱+烟雾(层级最高)+飞天石头
##                                             （2026-11-22 用户拍板：烟雾正向叠且层级更高；
##                                             飞天石头=exi-particle 外形+particle-d 反向叠打底
##                                             +particle-n 正向叠盖顶，离线合成单贴图随机抛飞）

const BASE_N_FRAMES: SpriteFrames = preload("res://art/fx_awaken_lava_base_n_frames.tres")
const BASE_D_FRAMES: SpriteFrames = preload("res://art/fx_awaken_lava_base_d_frames.tres")
const ROCKS_FRAMES: SpriteFrames = preload("res://art/fx_awaken_lava_rocks_frames.tres")
const IMPACT_FRAMES: SpriteFrames = preload("res://art/fx_awaken_impact_frames.tres")
const PILLAR_D_FRAMES: SpriteFrames = preload("res://art/fx_awaken_pillar_d_frames.tres")
const PILLAR_N_FRAMES: SpriteFrames = preload("res://art/fx_awaken_pillar_n_frames.tres")
const BURST_FRAMES: SpriteFrames = preload("res://art/fx_awaken_burst_frames.tres")
const FLYROCK_FRAMES: SpriteFrames = preload("res://art/fx_awaken_flyrock_frames.tres")
const FIRE_FRAMES: SpriteFrames = preload("res://art/fx_awaken_fire_frames.tres")
const SMOKE_FRAMES: SpriteFrames = preload("res://art/fx_awaken_smoke_frames.tres")

## 基底相对 sprite（脚点）偏移：面前椭圆中心估放（基底 524x177），游戏内调。
## 2026-11-22 用户拍板：整体往右移一个奶蛙身位（本体帧宽 143px）→ x 55+143=198；
## facing 镜像后即「面前一个身位」，砸地伤害/柱阵/burst 全部跟着这个基准走。
## 演出基准：柱阵/burst/多段伤害全部以基底中心为原点（用户 17:54 拍板「以基地为基础，
## 其他配件都是配合他，在基地的上方显示」）——基底中心世界坐标由 player.gd 计算并
## 存入 awaken_tick_origin，配件散布与底锚都以它为原点。
const BASE_OFFSET := Vector2(198.0, -46.0)
## 基底定格末帧保持时长（秒）：「hold 最后一帧到整个动画结束」（用户 18:14 拍板）——
## 覆盖 F140 保持 + 火光冲天全程（16 段×0.2s≈3.5s，用户 18:40 两轮加倍后）再留余量。
const BASE_HOLD := 3.7
## 单帧淡出特效的生命（秒）。
const FLASH_LIFE := 0.16
const SMOKE_LIFE := 0.9
## 火柱下沉量（px）：柱底锚从基底中心平面下插到爆球中部，与爆炸球视觉衔接
## （用户 18:09 验收：火柱太高、要与下面的爆炸球合在一起，有逻辑连贯性）。
const PILLAR_SINK := 60.0
## 火柱横向加粗倍率（用户 18:39 拍板「火光要变粗，比基地宽一点，盖住基底防穿帮」）：
## 火柱原生 316 宽 × 1.9 ≈ 600 > 基底 524 宽，横向拉伸火焰列（无定形光效，拉伸不失真）。
const PILLAR_THICKEN := 1.9
## 火柱末帧定格时长（秒）：柱动画 3 帧@18fps=0.167s，短于 0.2s 柱距会有微空窗——
## 末帧定格 0.1s 再淡出 0.3s，柱寿命 ≈0.57s，相邻柱大量重叠保证火光连续
## （用户 18:57 拍板「火光要连续」）。
const PILLAR_HOLD := 0.1

## z 层级（2026-11-22 用户拍板：基底在奶蛙与怪物之下，火光在其之上）：
## Hall 背景 z=-20（main.tscn 已压）< 基底(-6/-5) < 角色/怪物(0, Actors y_sort) < 火柱阵(13~16)。
const Z_BASE_D := -6
const Z_BASE_N := -5
const Z_PILLAR := 13    # 火柱（d 层）
const Z_FLYROCK := 14   # 飞天石头
const Z_SMOKE := 15     # 烟雾：高于火柱与飞石（用户 18:27 拍板「烟雾的层级要高一些」）
const Z_BURST := 16

## 飞天石头抛飞时长（秒）：单帧贴图靠位移 tween 表现「飞天」，末端 40% 淡出。
const FLYROCK_LIFE := 0.55


## F135 蓄力首帧：地面岩石被顶破层（split-d 12 帧，黑底反向叠），比冲天火光先播——
## 蓄力 0.44s 期间地面崩裂顶起，F140 落地时火柱正好从顶破处冲出（逻辑连贯）。
## 挂场景根、绝对坐标：不跟玩家移动——2026-11-22 19:07 用户抓的搞笑 bug
## （原来挂 Sprite 下，砸地后玩家走动整块熔岩圈跟着人跑）。origin=玩家脚点世界坐标。
static func spawn_base_d(parent: Node2D, origin: Vector2, facing: int) -> void:
	if parent == null:
		return
	var where := origin + Vector2(BASE_OFFSET.x * float(facing), BASE_OFFSET.y)
	var fx := _layer(parent, BASE_D_FRAMES, where, facing < 0, Z_BASE_D)   # 起爆+翻滚+顶破，播完自毁
	FxTuner.apply(fx, &"awaken_lava_base", facing)


## F138 首帧：熔岩圈基底（split-n1 真透明素材直接用，帧序 4→0→1→2→3）。
## n 层不循环动画播完自动定格末帧，BASE_HOLD 秒（覆盖到整个演出结束）后淡出。
## 挂场景根、绝对坐标不跟人（同 spawn_base_d 的 bug fix）。origin=玩家脚点世界坐标。
static func spawn_base_n(parent: Node2D, origin: Vector2, facing: int) -> void:
	if parent == null:
		return
	var where := origin + Vector2(BASE_OFFSET.x * float(facing), BASE_OFFSET.y)
	var fx := _hold_layer(parent, BASE_N_FRAMES, where, facing < 0, Z_BASE_N, BASE_HOLD)  # 定格保持
	FxTuner.apply(fx, &"awaken_lava_base", facing)
	# The opening cel is an opaque charcoal silhouette. Ease it into the glowing cracks.
	var opacity := fx.modulate.a
	fx.modulate.a = opacity * 0.32
	var fps := BASE_N_FRAMES.get_animation_speed(&"default") * maxf(absf(fx.speed_scale), 0.01)
	fx.create_tween().tween_property(fx, "modulate:a", opacity, 1.0 / fps)


## F140 命中：基底中心迸发起爆组（挂场景，绝对坐标不跟人；where=基底中心世界坐标）。
static func spawn_burst(parent: Node2D, where: Vector2, facing: int) -> void:
	if parent == null:
		return
	var flip := facing < 0
	# 大爆闪（单帧快速淡出）
	FxTuner.apply(_fade_layer(parent, BURST_FRAMES, where, flip, Z_BURST, FLASH_LIFE), &"awaken_lava_burst", facing)
	# 金色星芒冲击（4帧）
	FxTuner.apply(_layer(parent, IMPACT_FRAMES, where, flip, Z_BURST - 1), &"awaken_lava_burst", facing)
	# 火星 + 烟
	FxTuner.apply(_fade_layer(parent, FIRE_FRAMES, where + Vector2(0.0, -40.0), flip, Z_BURST - 1, FLASH_LIFE), &"awaken_lava_burst", facing)
	FxTuner.apply(_fade_layer(parent, SMOKE_FRAMES, where + Vector2(0.0, -50.0), flip, Z_PILLAR, SMOKE_LIFE), &"awaken_lava_burst", facing)
	# 宽扁碎石条（split-n2 8帧）贴地弹开
	FxTuner.apply(_layer(parent, ROCKS_FRAMES, where + Vector2(0.0, -30.0), flip, Z_PILLAR), &"awaken_lava_burst", facing)
	# 飞天石头两枚（随机种类，从基底向两侧上方抛飞；exi-particle 实为 6 种石头外形，
	# 不再按 6 帧碎石动画播放——用户 18:27 纠正素材语义）
	for dx in [-46.0, 42.0]:
		_flyrock(parent, where + Vector2(dx * float(facing), -30.0))


## awaken_tick 每段：一根冲天火柱 + 烟雾(正向叠、层级最高) + 随机飞天石头
## （where=基底中心+散布偏移，柱底锚在基底平面上、向上生长——「配件在基底上方显示」）。
## rock_count：飞天石头数量；-1 = 随机 0~2 枚（自测传确定值断言节点数）。
static func spawn_pillar(parent: Node2D, where: Vector2, facing: int, rock_count: int = -1) -> void:
	if parent == null:
		return
	var flip := facing < 0
	# 火柱 422 高：centered 时柱中心上移半高使柱底落在地面点，再整体下沉 PILLAR_SINK
	# 让柱底埋进爆球位置——柱与爆炸球衔接（顶端冲天、底端从球里长出）。
	# PILLAR_THICKEN 横向加粗到 ≈600 宽 > 基底 524：盖住基底防穿帮（用户 18:39 拍板）。
	# 末帧定格+淡出（PILLAR_HOLD）：柱寿命 > 0.2s 柱距，火光连续（用户 18:57 拍板）。
	var pillar := _hold_layer(parent, PILLAR_D_FRAMES, where + Vector2(0.0, -211.0 + PILLAR_SINK), flip, Z_PILLAR, PILLAR_HOLD)
	pillar.scale = Vector2(PILLAR_THICKEN, 1.0)
	FxTuner.apply(pillar, &"awaken_lava_pillar", facing)
	# 烟雾正向叠在火光上（kaaa-n 真透明素材直用），层级高于火柱与飞石（用户 18:27 拍板），
	# 与火柱同倍率加粗、同款定格保证烟雾也连续
	var smoke := _hold_layer(parent, PILLAR_N_FRAMES, where + Vector2(0.0, -94.0 + PILLAR_SINK), flip, Z_SMOKE, PILLAR_HOLD)
	smoke.scale = Vector2(PILLAR_THICKEN, 1.0)
	FxTuner.apply(smoke, &"awaken_lava_pillar", facing)
	# 飞天石头：随机种类向空中抛飞
	var rocks: int = rock_count if rock_count >= 0 else [0, 1, 1, 2][randi() % 4]
	for i in range(rocks):
		_flyrock(parent, where + Vector2(randf_range(-110.0, 110.0), randf_range(-70.0, -20.0)))


## 飞天石头：6 种三层合成贴图（fx_awaken_flyrock r0~r5 单帧动画）随机取一种，
## 从 where 向上抛飞（随机横向漂移），末端淡出自毁。静止显示单帧，飞天感全靠位移。
static func _flyrock(parent: Node2D, where: Vector2) -> void:
	var fx := AnimatedSprite2D.new()
	parent.add_child(fx)
	fx.sprite_frames = FLYROCK_FRAMES
	fx.animation = StringName("r%d" % randi_range(0, 5))  # 不 play：静置显示该种石头
	fx.centered = true
	fx.z_index = Z_FLYROCK
	fx.position = where
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var drift := Vector2(randf_range(-70.0, 70.0), randf_range(-300.0, -180.0))
	var tw := fx.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fx, "position", where + drift, FLYROCK_LIFE)
	tw.tween_property(fx, "modulate:a", 0.0, FLYROCK_LIFE * 0.4).set_delay(FLYROCK_LIFE * 0.6)
	tw.chain().tween_callback(fx.queue_free)


## 播完自毁层（不循环动画播完停在末帧——自毁由 animation_finished 驱动）。
static func _layer(parent: Node2D, frames: SpriteFrames, where: Vector2, flip: bool, z: int) -> AnimatedSprite2D:
	var fx: AnimatedSprite2D = AnimatedSprite2D.new()
	parent.add_child(fx)
	fx.sprite_frames = frames
	fx.animation = &"default"
	fx.centered = true
	fx.flip_h = flip
	fx.z_index = z
	fx.position = where
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.animation_finished.connect(fx.queue_free)
	PixelFX.play_clip(fx,&"default")
	return fx


## 定格保持层：播完停在末帧（不循环），HOLD 秒后淡出销毁——「保持最后一帧一直到结束」。
static func _hold_layer(parent: Node2D, frames: SpriteFrames, where: Vector2, flip: bool, z: int, hold: float) -> AnimatedSprite2D:
	var fx := _layer(parent, frames, where, flip, z)
	fx.animation_finished.disconnect(fx.queue_free)  # 定格不销毁
	var tw: Tween = fx.create_tween()
	tw.tween_interval(maxf(hold, 0.05))
	tw.tween_property(fx, "modulate:a", 0.0, 0.3)
	tw.tween_callback(fx.queue_free)
	return fx


## 单帧淡出层：显示 FLASH 生命后淡出销毁。
static func _fade_layer(parent: Node2D, frames: SpriteFrames, where: Vector2, flip: bool, z: int, life: float) -> AnimatedSprite2D:
	var fx := _layer(parent, frames, where, flip, z)
	fx.animation_finished.disconnect(fx.queue_free)  # 单帧动画不会 finished，用 tween 淡出
	var tw: Tween = fx.create_tween()
	tw.tween_interval(maxf(life, 0.05))
	tw.tween_property(fx, "modulate:a", 0.0, 0.12)
	tw.tween_callback(fx.queue_free)
	return fx
