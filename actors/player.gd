extends CharacterBody2D

const PixelFX := preload("res://effects/pixel_fx.gd")
const CombatHitSpark := preload("res://effects/hit_spark.gd")

const Brambles := preload("res://world/brambles.gd")

signal action_changed(action: StringName)
signal skill_cancelled(skill: StringName)
signal defeat_landed(at: Vector2)
signal defeat_settled
signal defended
signal grip_repelled(at: Vector2)
signal rebound_evaded
signal silver_landed(at: Vector2, radius: Vector2)
signal weapon_pickup_contact
var can_pick_up_weapon: Callable
signal elevation_changed(height: float)
signal lava_landed(center: Vector2, extent: Vector2)
signal armored  # 霸体生效：技能期间被打但不中断

const Combat = preload("res://actors/combat.gd")
const Knife = preload("res://actors/knife.gd")
const GhostPalette := preload("res://effects/ghost_blade.gdshader")
const GHOST_FULL := 0.65
const GHOST_AUTO_RELEASE := 1.25
const GHOST_FLASH_REACH := 208.0
const GHOST_FLASH_CONTACT := 0.22
const CrushFxFrames: SpriteFrames = preload("res://art/fx_crush_blade_frames.tres")
const AWAKEN2_VOICE: AudioStream = preload("res://art/sfx_naiwa_daxiao.mp3")  # 二觉释放台词（奶蛙大小声，用户 2026-11-25）
const FuryTintShader = preload("res://effects/blood_fury_tint.gdshader")
# 血之狂暴视觉常量：红染强度（0~1）。飘血 y 偏移不写死——各动作帧高不一，
# 改为在 _update_art 里按当前帧的脚底线（帧高一半）动态对齐。
const FURY_TINT_STRENGTH := 0.55
# 噬魂封魔斩（soul_grasp）蓄力型：吸取最长 3 秒，松键或超时进入斩击段。
const SOUL_GRASP_ABSORB_MAX := 3.0    # 最大吸取时长（秒）
const SOUL_GRASP_PULL_RANGE := 300.0  # 吸取范围（≈最右侧最大弧线的远端）
const SOUL_GRASP_HOLD_GAP := 24.0     # 吸住后目标与角色的身位间隔（px）
const SOUL_GRASP_PULL_INTERVAL := 0.1 # 拉动判定间隔（秒）
const SOUL_GRASP_DEPTH := 60.0
const SOUL_GRASP_HAND_OFFSET := Vector2(54.0, -99.0)   # F172 拳头实测帧内 (100,24)；帧 region 108×136 带 margin(178,223,340,248)→虚拟画布 448×384；Sprite.offset=(0,-154)。拳头局部 = offset + (178+100−224, 223+24−192) = (54,−99)。旧值(46,-44)漏算 offset−154 与 margin，偏低 154px
# 噬魂之手（soul_hand）蓄力型：前 3 帧播出拉人后定格吸取，最长 1 秒，松键或超时进入喷出段。
const SOUL_HAND_ABSORB_MAX := 1.0    # 最大吸取时长（秒）
const BLOOD_CHARGE_INTERVAL := 0.32
const BLOOD_CHARGE_MAX := 2
const WAVE_GRAB_REACH := Vector2(79,24)
const SOUL_HAND_HOLD_GAP := 54.0     # 吸住后目标与玩家的间距 = 拳头 x（「固定吸到手的位置」，与目标站位无关）
const SOUL_HAND_SPIT_FRAME := 3      # 喷出段起点帧（击飞结算 + 星芒/喷流特效）
const OutlineShader = preload("res://effects/silhouette.gdshader")
# 霸体金色描边：8 个纯金剪影副本按十字+斜向偏移叠在角色身后，拼出 3px 描边圈。
# 不用 shader 采样邻域像素（AtlasTexture 下会串到图集相邻帧），副本偏移法最稳。
const OUTLINE_COLOR := Color(0.949, 0.722, 0.271, 1.0)  # 项目金 #F2B845
const OUTLINE_OFFSETS: Array[Vector2] = [
	Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3),
	Vector2(3, 3), Vector2(-3, 3), Vector2(3, -3), Vector2(-3, -3),
]
# 攻击动作 → skills.png 里的刀光图标编号（共 6 个，0~5）。
const SLASH_ICON := {
	&"cut_1": 0, &"cut_2": 1, &"cut_3": 2, &"cut_4": 3,
	&"quick_pair": 1, &"dual": 4, &"rise": 5, &"charge": 2, &"charge_rise":5,
	&"thrust": 3, &"dash_thrust": 3, &"overhead": 0, &"scoop": 4, &"air_cut": 5, &"air_return": 4, &"backstep_cut":4,
	&"slash_1": 0, &"slash_2": 1, &"slash_3": 3,
	&"dual_1": 4, &"dual_2": 4, &"dual_3": 4, &"dual_4": 4,
	&"dual_short": 4, &"blood_sword": 2, &"cross": 0, &"soul_hand": 4,
	&"soul_grasp": 4, &"eruption": 2, &"slam": 5, &"earth_crush": 5,
}
const GROUND := [&"idle", &"run", &"walk", &"guard", &"crouch"]
const REBOUND_LAND := 0.14
const REBOUND_MIN := 0.20
const REBOUND_MAX := 1.50
const REBOUND_EXIT := 0.18
const REBOUND_COOLDOWN := 6.0
const DODGE_TIME := 0.48
const CinderWave := preload("res://world/anvil_wave.gd")
const EarthWave := preload("res://world/earth_wave.gd")
const BloodCross := preload("res://world/blood_cross.gd")
const DODGE_DISTANCE := 208.0
const DODGE_HEIGHT := 24.0
# The jump atlas shifts the head between poses. Align it to the resting pose
# while the legs tuck and extend, so the artwork follows the same low arc as the body.
const DODGE_POSE_OFFSETS := [
	Vector2(0,-1), Vector2(-12,-11), Vector2(-12,9), Vector2(-12,7),
	Vector2(-12,7), Vector2(-12,9), Vector2(-12,-11), Vector2.ZERO
]
const DODGE_INVULNERABLE := 0.32
const PRECISE_BACKSTEP_TIME := 0.12
const DODGE_COOLDOWN := 0.65
const DOUBLE_TAP_WINDOW := 0.24
const COMMAND_STEP_WINDOW := 0.30
const COMMAND_KEYS := {&"move_up":Vector2i.UP,&"move_down":Vector2i.DOWN,&"move_left":Vector2i.LEFT,&"move_right":Vector2i.RIGHT}
# C 搓招（独立系统）：整套方向Sequence在窗口内完成，再用C 确认。
const COMMAND_SEQUENCE_WINDOW := 0.50   # 整套搓招时限：首方向到C 确认 <= 0.5s
const SOAR_DURATION := 20.0              # 翔跃 buff 持续
const SOAR_JUMP_SCALE := 2.0             # 翔跃跳跃高度倍率
const COMMAND_FONT := preload("res://arena/ui_font.tres")
const SILVER_ADVANCE := 121.0  # 银光落刃前冲一个奶蛙宽度（idle F0 像素宽实测 121px）
const SILVER_FALL_GRAVITY := 2600.0  # 银光落刃专属下落加速度：比通用 gravity(1310) 大一倍，加速感明显
const SILVER_FALL_INIT := 320.0  # 银光落刃起手下坠初速（用户 2026-11-24：按下立刻开始下落、初速加大、线性加速到落地）
# 普攻连段序列：按一次 J 推进一段。
# 无 buff / 只暴走 → 单刀三段（播完回 idle）
# 血之狂暴        → 双刀四段（播完循环回第一段）
# 血狂 + 暴走      → 双刀前两段（循环）
const CUTS := [&"slash_1", &"slash_2", &"slash_3"]
const DUAL_CUTS := [&"dual_1", &"dual_2", &"dual_3", &"dual_4"]
const DUAL_CUTS_SHORT := [&"dual_1", &"dual_2"]
const BUFF_SPEED_SCALE := 1.12
const FRENZY_FPS_SCALE := 1.6  # 暴走期间 J 普攻攻速倍率（单刀三段/双刀段都提速）
const COMBO_CANCEL_FRAMES := {
	&"slash_1": 4, &"slash_2": 4,
	&"dual_1": 5, &"dual_2": 4, &"dual_3": 4,
	&"cut_1": 4, &"cut_2": 4, &"cut_3": 3,
}
const X_CUTS := [&"slash_1", &"slash_2", &"slash_3", &"dual_1", &"dual_2", &"dual_3", &"dual_4", &"quick_pair"]
const TRIPLE_POSES := [&"charge",&"thrust",&"overhead"]
const TRIPLE_CONTACT := [2,4,3]
const MOON_RETURN_FRAME := 4
const DRAW_SLASH_SHEET := preload("res://art/pixelfx/draw_slash.png")
# 拔刀斩：复用 quick_pair 的 F41..F47（index 5..11，21fps）。按住蓄力保持 F41，松键挥砍。
const DRAW_POSE_BASE := 5          # F41 在 quick_pair 中的帧索引
const DRAW_POSE_COUNT := 7         # F41..F47 共 7 帧
const DRAW_SWING_FPS := 21.0       # quick_pair 原始帧率
const DRAW_HIT_POSE := 3           # 挥砍第 4 帧(F44)命中
const DRAW_CHARGE_MAX := 2.0       # 满蓄力时间 2s：横向判定从 100% 线性增到 200%
# 拔刀蓄力特效：现成聚气序列 grandwaveoncharge（26 帧，正向叠加/加法混合，真透明）
const DRAW_CHARGE_SHEET := preload("res://art/fx_draw_charge/charge.png")
const DRAW_CHARGE_FX_COUNT := 26
const DRAW_CHARGE_FX_OFFSET := Vector2(0.0, -80.0)   # 角色身上（相对脚点，压在上身与身体叠加）
const MOON_END_FRAME := 10
const CROSS_FINISH_START := 10
const SLASH3_LAUNCH := 0.6     # 无buff普攻第三段：小浮空强度（1.0=上挑整挑）
const GUARD_HIT_FRAME := 1     # 格挡成功闪帧：guard 动画第2帧（F152）
const GUARD_FLASH_TIME := 0.15 # 格挡成功闪帧持续时长（约2帧@15fps），过后回第1帧
# 新技能：eruption/cross/slam/soul_hand/soul_grasp/earth_crush/awaken 为普通触发；
# blood_sword(血剑) 已隐藏下架——未找到特效、无键位绑定；动画/数据/命中逻辑保留，找到特效后可随时恢复。
# charge/thrust/throw 按键已被覆盖（动画保留），仅在代码里以动作名调用时可用。
# throw(T) 2026-11-22 按键下架，T 让给觉醒 awaken；不进 SKILLS 避免无效输入轮询，霸体走 _has_armor 特判。
# frenzy(暴走) 是 buff 开关，与 focus 同样走独立分支，不进 SKILLS。
const SKILLS := [&"rise", &"overhead", &"scoop",
	&"eruption", &"cross", &"slam", &"soul_hand", &"soul_grasp", &"earth_crush", &"awaken", &"awaken2"]
# awaken2(二次觉醒) 2026-11-24：按键 8，普通触发（走 SKILLS 循环自带 CD 判断+霸体）。
# 2026-11-25 一二阶段合并：本体复用 frenzy 动画，特效层 RivenSphereAllInOneFx
# 24帧@30fps（聚球→金球→爆开一气呵成），帧12 起隐藏本体，播完回 idle。
const SKILL_COOLDOWNS := {
	&"ghost_flash":7.0,
	&"reverse_cut":8.0,
	&"moon_slash":4.0,
	&"draw_slash":6.0,
	&"earth_wave":3.0,
	&"charge":5.0,
	&"ghost_slash":3.5,
	&"silver_fall":3.0,
	&"wave_grab":5.0,
	&"triple_cut":4.0,
	&"rise":1.5, &"cross":2.0, &"slam":3.0, &"soul_hand":4.0,
	&"eruption":6.0, &"soul_grasp":8.0, &"earth_crush":10.0, &"awaken":45.0,
	&"awaken2":45.0,  # 占位：与一觉对齐，实际 CD 待定（2026-11-24）
}
# 觉醒(awaken)：两段式大招。T 第一段=挂刀(awaken)，播完进入挂刀 buff 可走动；
# 挂刀中再按 T 或超时 → 拔刀砸地(awaken_slash)，落地一次伤害+熔岩冲天多段，砸地时清 buff。
# awaken_slash 不进 SKILLS（InputMap 无此 action，避免输入循环报错），霸体走 _has_armor 特判。
# TODO(素材)：挂刀期间背后刀跟随视觉、熔岩圈/冲天迸发特效均未到位（用户整理中），先留挂点。
const AWAKEN_READY_MAX := 30.0      # 挂刀 buff 最长 30 秒，超时自动拔刀
const AWAKEN_READY_FRAME := 11      # 挂刀动画末帧（占位）：进 buff；换真素材后按实际末帧对齐
const AWAKEN_SLASH_HIT_FRAME := 7   # 拔刀砸地命中帧=F140(index7 劈到底)；本体 8 帧 F135x3+136~140
const AWAKEN2_SPEED := 0.7                                 # 二觉整体释放倍速（动画/位移/震屏/闪光统一倍率）
const AWAKEN2_FPS := 30.0 * AWAKEN2_SPEED                  # 有效帧率：21fps（原 30fps × 0.7）
const AWAKEN2_ST345_START := 21.0 / AWAKEN2_FPS            # 三四五起播=二阶段倒数第三帧（帧21，0.7x≈1.0s；二阶段 allinone 24帧≈1.143s）
const AWAKEN2_TOTAL_TIME := (21.0 + 52.0) / AWAKEN2_FPS    # 全程≈3.476s（0.7x）：三四五起播 + 52帧
const AWAKEN2_POUNCE_START := (21.0 + 18.0) / AWAKEN2_FPS  # 飞扑起=4阶段起点帧18（0.7x≈1.857s）：金蛙起扑→化作螺旋风暴
const AWAKEN2_POUNCE_END := (21.0 + 30.0) / AWAKEN2_FPS    # 飞扑止=龙卷落地帧30（0.7x≈2.429s）：位移在此收束，龙卷/收尾/爆闪纯演出显形
const AWAKEN2_POUNCE_DIST := 240.0                         # 飞扑距离≈两个奶蛙身位（idle F0 宽 121px×2；实机微调只动本常量）
const AWAKEN2_FINALE_SPAWN := (21.0 + 48.0) / AWAKEN2_FPS  # 末尾闪光起爆点=收尾帧48（0.7x≈3.286s）：黑幕先压，帧50 星爆白闪（fx 内部时间轴）
const AWAKEN2_HIT_T := (21.0 + 50.0) / AWAKEN2_FPS         # 伤害段=末尾爆炸帧50星爆（0.7x≈3.381s）：全屏一次定点伤害
const AWAKEN2_HIT_DAMAGE := 210                        # 爆炸基础伤害：高爆发大招，走 _damage 享受血之狂暴与武器加成
const AWAKEN2_HIT_RADIUS := 9999.0                         # 全屏半径（训练场宽远小于此值）
const AWAKEN2_SHAKE_CAST := Vector2(4.0, 0.15 / AWAKEN2_SPEED)   # 全程节拍①：起手小震（强度, 时长）
const AWAKEN2_SHAKE_BURST := Vector2(6.0, 0.22 / AWAKEN2_SPEED)  # 节拍②：二阶段爆开/三四五接棒
const AWAKEN2_SHAKE_POUNCE := Vector2(5.0, AWAKEN2_POUNCE_END - AWAKEN2_POUNCE_START)  # 飞扑全程连续震屏（时长=飞扑窗口，combat_feedback 内线性衰减）
const AWAKEN_SLASH_CHANGE_FRAME := 0  # 蓄力段 F135 首帧：刀位置正/反叠 change 特效（3帧@18fps 与 F135x3 同步）
const AWAKEN_SLASH_FX_FRAME := 5      # 劈砍段 F138 首帧：面前正/反叠 slash 特效（n3/d4 帧@18fps）
# F140 末帧保持：本体 8/18s 播完，面前 slash-d(4帧) 自 F138(index5) 起播 9/18s 才完——
# 差 1 帧（2026-11-22 用户要求：保持 F140 到特效完全播完才能动）。改特效帧数/帧率后需同步调整。
const AWAKEN_SLASH_HOLD := 1.0 / 18.0
const AWAKEN_SLASH_DAMAGE := 32
const AWAKEN_SLASH_RADIUS := 150.0  # 砸地/熔岩冲天伤害半径（占位）
const AWAKEN_TICKS := 16            # 熔岩冲天多段段数：伤害每 0.2s 一段，总窗 3.2s（用户 18:40 拍板：火光时间两轮各加倍 0.1→0.2 柱距、8→16 段）
const AWAKEN_TICK_GAP := 0.2
const AWAKEN_TICK_DAMAGE := 6       # 每段 6 点，16 段 96 + 砸地 32 = 128（触发血狂可达 179，受 Boss 上限钳制）
const AWAKEN_PILLAR_EVERY := 1      # 每段伤害起一根火柱（0.2s 柱距=与伤害同频）——用户 18:57
									# 反馈每 2 段一根（0.4s）火光断断续续，改回同频保证连续
const AWAKEN_TICK_DELAY := 5.0 / 18.0  # 首段延迟：地面岩石顶破(split-d 12帧@18fps)播完才起火光
									   # 冲天——命中帧 index7 时顶破还剩 (12-7)/18 秒（用户 18:27 拍板）
const BUFF_DURATION := 999.0       # 血之狂暴持续（常驻）
const FRENZY_DURATION := 20.0      # 暴走持续 20 秒
const FRENZY_WAVE_RADIUS := 150.0  # 暴走红环冲击波判定半径（对齐怒气爆发的 150 惯例）
const FRENZY_WAVE_DAMAGE := 18     # 冲击波一次伤害（暴走开场震荡 + 出血）
const LONG_PRESS := 0.3          # 崩山击长按阈值
## 崩山裂地斩武器特效挂点：特效画布的「缺口锚点」已归一到画布正中，
## 本常量 = 该锚点相对 Sprite 节点原点（脚点水平线）的偏移初值，游戏内微调。
## 崩山裂地斩武器特效每阶段挂点（脚点局部坐标，x 沿 facing 镜像）。
## 推导：本体剑身橙像素质心 ↔ fx 内容质心对齐（详见 tools/make_crush_blade_fx.py 头注释），
## fx 内容保持原画布位置进图集，方向不做镜像。游戏内微调只动这张表。
const CRUSH_FX_PHASE_POS := {
	&"charge": Vector2(92.0, -76.0),    # 用户 2026-11-22 游戏内手调（F2 输出）
	&"up0": Vector2(80.0, -70.0),
	&"up1": Vector2(85.0, -72.0),
	&"up2": Vector2(82.0, -77.0),
	&"fall": Vector2(81.0, -83.0),
	&"land": Vector2(96.0, -76.0),
}
const BODY_WIDTH := 64.0         # 1 身位像素
const BLOOD_DASH := BODY_WIDTH * 2.0  # 血剑前冲 2 身位 = 128px
const ERUPTION_TICKS := 8             # 怒气爆发：连续 8 段伤害
const ERUPTION_CONTACT_FRAME := 6
const ERUPTION_TICK_GAP := 0.055      # 每段间隔≈1帧(18fps)，8 段约 0.39s
const ERUPTION_TICK_DAMAGE := 7       # 每段 7 点，合计 56（6s CD AoE）
# Each entry is [active zero-based frame, forward reach in pixels, base damage].
const HITS := {
	&"reverse_cut": [[2,110,26]],
	&"moon_slash": [[1,99,16],[MOON_RETURN_FRAME+2,115,22]],
	&"full_moon": [[4,134,32]],
	&"backstep_cut": [[1,119,15]],
	&"cut_1": [[1, 144, 12]], &"cut_2": [[2, 148, 14]],
	&"cut_3": [[1, 126, 16]], &"cut_4": [[1, 166, 22]],
	&"slash_1": [[2, 140, 12]], &"slash_2": [[2, 146, 14]], &"slash_3": [[3, 158, 20]],
	&"dual_1": [[3, 146, 11]], &"dual_2": [[2, 151, 13]],
	&"dual_3": [[2, 142, 15]], &"dual_4": [[2, 169, 23]],
	&"dual_short": [[3, 146, 12], [10, 151, 16]],
	&"quick_pair": [[2, 115, 12], [8, 120, 15]],
	&"dash_thrust": [[4, 148, 17]],
	&"rise": [[4, 134, 21]], &"charge_rise": [[4, 96, 28]], &"charge_finish": [[3, 123, 38]],
	&"thrust": [[4, 203, 24]], &"overhead": [[3, 145, 28]],
	&"scoop": [[6, 169, 32]], &"air_cut": [[1, 90, 13]], &"air_return": [[1, 108, 15]],
	&"dual": [[3, 146, 11], [8, 151, 13], [15, 142, 15], [21, 169, 23]],
	# 新技能命中帧：[帧, 前伸, 伤害]
	&"blood_sword": [[11, 150, 44], [12, 150, 44], [13, 150, 44]],
	&"cross": [[2, 140, 16], [8, 132, 18], [13, 150, 28]],
	&"soul_hand": [[2, 130, 24]],
	&"soul_grasp": [[11, 300, 74]],  # 斩击距离对齐吸取范围（8s CD 高阶聚怪斩）
}

var chamber_wind := 0.0
@export var walk_speed := 205.0
@export var sprint_speed := 348.0
@export var depth_ratio := 0.58
@export var jump_speed := 488.0
@export var gravity := 1310.0
@export var limit_movement := false
@export var floor_bounds := Rect2(44, 308, 872, 135)

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var shadow: Polygon2D = $Shadow
@onready var aura: Node2D = $Aura

var action: StringName = &"idle"
var facing := 1
var sprinting := false
var tap_direction := 0
var tap_left := 0.0
var tap_released := false
var command_steps: Array[Vector2i] = []
var command_left := 0.0
var buff_seq: Array[Vector2i] = []       # C 搓招：方向序列缓冲
var buff_seq_left := 0.0                 # C 搓招：整套剩余时间
var soar_left := 0.0                     # 翔跃 buff 剩余时间
var pending_side := 0
var pending_turn_side := 0
var using_command := false
var sprint_direction := 0
var last_dodge_echo := Vector2.ZERO
var dodge_cut_at := 0.0
enum BackstepCounter { NONE, READY, GRAB }
var backstep_counter := BackstepCounter.NONE
var cinder_landing := false
var elevation := 0.0
var reported_elevation := 0.0
var lift_speed := 0.0
var silver_radius := Vector2.ZERO
var silver_pierced := false
var silver_recovery := 0.0
var silver_start_x := 0.0            # 银光落刃起手位置：前冲一个身位的起点
var silver_start_elevation := 1.0    # 银光落刃起手高度：按下落比例推进位移
var buff_left := 0.0
var frenzy_left := 0.0
var elapsed := 0.0
var defeat_landing_time := -1.0
var last_frame := -1
var pending: StringName = &""
var dungeon_cooldowns := false
var downward_return := false
enum LandingGrab { NONE, READY, DESCENDING }
var landing_grab := LandingGrab.NONE
var rebound_requested := false
var rebound_notified := false
var rebound_exit_left := 0.0
var cooldowns: Dictionary[StringName,float] = {}
var buffer_left := 0.0
var chain_queued := false
var last_basic_press := 0.0
var basic_open_side := 0
var cut_connected := false
var wave_victim: Node2D
var throw_released := false
var thrown_target: Node2D
var wave_arc: AnimatedSprite2D
var wave_throw_side := 1
var rush_cut_stage := 0
var shoulder_blocked := false
var ghost_release_at := -1.0
var draw_release_at := -1.0     # 拔刀斩：-1=蓄力中(保持F41)；>=0=松键/自动释放瞬间的 elapsed
var draw_charge_power := 0.0    # 本次拔刀斩蓄力比例 [0,1]，释放时冻结并传给 Combat 做范围放大
var draw_charge_fx: Sprite2D = null   # 拔刀蓄力聚气序列（跟随 sprite，按蓄力比例切帧）
var ghost_blade: AnimatedSprite2D  # 蓄力期紫色旋涡（保留不变）
var ghost_cut_fx: GhostBladeFx     # 出刀段新刀光（两组真透明序列，固定挂奶蛙前方）
var queued_cut_direction := Vector2.ZERO
var rush_cut_depth := 0.0
const MAX_AIR_CUTS := 2
var air_cuts_used := 0
var air_contact := false
var recoil := 0.0
var reverse_window := 0.0
var reverse_side := 0
var action_held_time := 0.0     # 崩山击：按键按住时长，判定短按/长按
var slam_launched := false      # 崩山击：是否已起跳
var slam_land_hold := 0.0       # 崩山击：落地后保持 F69 的剩余时间
var ha_enabled := true          # F5 总开关：X 普攻奶蛙"ha"音效（关时回落 swing）
var dash_left := 0.0            # 血剑：剩余前冲距离
var absorb_target: Node2D = null  # 噬魂系：当前被吸取的目标
var grip_resisted := false
var vortex_targets: Array[Node2D] = []
var blood_sword_hit_done := false  # 血剑：冲锋段命中一次后不再重复结算
var eruption_tick_left: int = 0    # 怒气爆发：剩余段数
var eruption_tick_clock: float = 0.0
var eruption_series := 0
var eruption_tick_origin: Vector2 = Vector2.ZERO  # 释放瞬间脚下，多段不随人飘
var awaken_ready_left := 0.0       # 觉醒挂刀 buff 剩余时间（>0 = 挂刀中，可走动；超时自动拔刀）
var awaken_auto_pending := false   # 挂刀超时时不在地面：等回地面再自动拔刀
var awaken_tick_left: int = 0      # 觉醒熔岩冲天：剩余段数
var awaken_tick_clock: float = 0.0
var resolving_awaken_tick := false
var awaken_tick_origin: Vector2 = Vector2.ZERO  # 砸地瞬间脚下，多段不随人飘
var _awaken2_body_hidden := false  # 二觉：实心金球成形后本体已隐藏，离开动作时必须恢复（防隐形蛙）
var _awaken2_stage: RivenStage345Fx
var _awaken2_stage345_spawned := false  # 二觉：三四五阶段特效已起播（帧21 一次性触发）
var _awaken2_pounce_origin_x := 0.0  # 二觉：龙卷飞扑起点 x（_start 进动作时记录）
var _awaken2_burst_shaken := false   # 二觉：节拍②爆开中震已触发（0.8s 一次性）
var _awaken2_pounce_shaken := false  # 二觉：飞扑全程连续震屏已触发（帧18 一次性，时长=窗口）
var _awaken2_finale_spawned := false # 二觉：末尾全屏闪光 fx 已起爆（2.3s 一次性）
var _awaken2_hit_done := false       # 二觉：末尾爆炸全屏伤害已结算（帧50 一次性）
var guard_flash := 0.0        # 格挡成功闪帧剩余时间：>0 时格挡定格第2帧
var guard_push := 0.0
const INPUT_BUFFER := 0.23
const PARRY_WINDOW := 0.18
var parry_left := 0.0
const RIPOSTE_WINDOW := 0.48
var riposte_left := 0.0
var riposte_foe: Node2D
var riposte_stop_x := 0.0
var _outline_copies: Array[AnimatedSprite2D] = []  # 金色描边剪影副本（霸体时显示）
var _fury_fx: AnimatedSprite2D = null   # 血之狂暴身上循环飘血（Sprite 子节点）
var _tint_mat: ShaderMaterial = null    # 血之狂暴红染材质（挂主 Sprite）
var soul_grasp_absorb_left := 0.0   # 噬魂封魔斩：剩余吸取时间（>0 = 吸取中）
var soul_grasp_pull_clock := 0.0    # 噬魂封魔斩：拉动判定倒计时
var soul_grasp_fx: SoulGraspFx = null   # 噬魂封魔斩视觉容器
var soul_hand_absorb_left := 0.0  # 噬魂之手：剩余吸取时间（>0 = 吸取中）
var blood_charges := 0
var cross_trail: CrossSlashFx
var soul_hand_fx: SoulHandFx = null     # 噬魂之手视觉容器
var _crush_fx: AnimatedSprite2D = null  # 崩山裂地斩武器特效层（Sprite 子节点，跟跳跃/翻转）
var _awaken_blade: AwakenBladeFx = null  # 觉醒挂刀：背后刀+生成闪光（Sprite 子节点，buff 期间持续跟随）

func _ready() -> void:
	ha_enabled = Journey.voice_enabled
	sprite.pause()
	_build_outline()
	_build_fury_visuals()
	_render_pose(0)

func apply_carried_buffs() -> void:
	var data: Dictionary = Journey.take_carried_buffs()
	if data.is_empty():
		return
	buff_left = maxf(buff_left, float(data.get("buff_left", 0.0)))
	frenzy_left = maxf(frenzy_left, float(data.get("frenzy_left", 0.0)))
	awaken_ready_left = maxf(awaken_ready_left, float(data.get("awaken_ready_left", 0.0)))
	if awaken_ready_left > 0.0 and _awaken_blade == null:
		_awaken_blade = AwakenBladeFx.spawn(sprite)
		_awaken_blade.set_facing(facing)
	_update_art()

## 血之狂暴视觉：偏红 shader 挂主 Sprite + 飘血循环挂 Sprite 身上。
## 旧程序化金色光环（$Aura）就此退役隐藏。
func _build_fury_visuals() -> void:
	_tint_mat = ShaderMaterial.new()
	_tint_mat.shader = FuryTintShader
	_tint_mat.set_shader_parameter("strength", 0.0)
	sprite.material = _tint_mat
	_fury_fx = BloodFuryFx.new()
	sprite.add_child(_fury_fx)
	_fury_fx.visible = false
	aura.visible = false

## 构建金色描边层：与 Sprite 同帧同步的纯色剪影副本。
## 层级用树序控制（move_child 到最前），画在 Shadow/Sprite 之前、背景之后——
## 注意：主场景 Hall 背景 z=-20（2026-11-22 觉醒基底压层时显式化），z=-1 仍在其上可见；
## 但描边走树序而非负 z（负 z 会画到 Shadow/本体之前之外的全场景层级去）。
func _build_outline() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = OutlineShader
	mat.set_shader_parameter("tint", OUTLINE_COLOR)
	for offset in OUTLINE_OFFSETS:
		var copy := AnimatedSprite2D.new()
		copy.sprite_frames = sprite.sprite_frames
		copy.material = mat
		copy.offset = sprite.offset
		copy.position = sprite.position + offset
		copy.animation = sprite.animation
		copy.frame = 0
		copy.visible = false
		copy.pause()
		add_child(copy)
		move_child(copy, 0)
		_outline_copies.append(copy)

## 把描边副本同步到当前帧姿态（帧/朝向/离地高度），只在霸体动作期间显示。
func _sync_outline() -> void:
	if _outline_copies.is_empty():
		return
	var show_outline := _has_armor() and not _awaken2_body_hidden
	for i in range(_outline_copies.size()):
		var copy := _outline_copies[i]
		copy.visible = show_outline
		copy.position = sprite.position + OUTLINE_OFFSETS[i]
		copy.flip_h = sprite.flip_h
		copy.animation = sprite.animation
		copy.frame = sprite.frame

## 霸体判定：技能动作期间不被打断（J 普攻连段、focus/frenzy 不在 SKILLS，不享受霸体）。
## awaken_slash（觉醒拔刀砸地）与已下架按键的 throw 不在 SKILLS，霸体在此特判。
func _has_armor() -> bool:
	if action == &"soul_hand": return last_frame < 2
	return action in SKILLS or action in [&"awaken_slash", &"throw"] or (action == &"charge" and last_frame in [1,2,3]) or (action == &"charge_finish" and last_frame in [2,3])

func wields_heavy_sword() -> bool:
	return Journey.Weapons.ITEMS[Journey.equipped_weapon].key == "cinder"

func ghost_flash_input() -> bool:
	if action == &"quick_pair": return true
	var side := Input.get_axis("move_left","move_right")
	return action in [&"idle",&"run",&"walk"] and side != 0 and (Input.is_action_pressed("sprint") or sprint_direction == signf(side))

func can_cross_grab() -> bool:
	return action == &"cross" and cut_connected and not chain_queued and last_frame < CROSS_FINISH_START and cooldown_left(&"soul_hand") <= 0

func cooldown_left(skill: StringName) -> float:
	if skill == &"awaken" and awaken_ready_left > 0.0 and action != &"awaken_slash":
		return 0.0
	return cooldowns.get(skill,0.0)

func _reset_taps() -> void:
	tap_direction = 0
	tap_left = 0.0
	tap_released = false
	sprint_direction = 0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_taps()
		command_steps.clear()
		buff_seq.clear()
		buff_seq_left = 0.0
		if action in CUTS or action in DUAL_CUTS or action in [&"triple_cut",&"moon_slash"]:
			chain_queued = false
			queued_cut_direction = Vector2.ZERO
		if pending_side != 0 or pending in [&"attack",&"attack_pair",&"charge_finish",&"dash_thrust"] or (action == &"backstep_cut" and pending == &"silver_fall"):
			pending = &""
			pending_side = 0

func _read_command(event: InputEvent) -> StringName:
	if not event.is_pressed(): return &""
	var cross_input := action == &"cross" and not chain_queued and last_frame < CROSS_FINISH_START
	if action not in GROUND and action not in X_CUTS and action != &"thrust" and not cross_input:
		command_steps.clear()
		return &""
	for key: StringName in COMMAND_KEYS:
		if event.is_action_pressed(key):
			command_steps.append(COMMAND_KEYS[key])
			if command_steps.size()>3: command_steps.pop_front()
			command_left = COMMAND_STEP_WINDOW
			return &""
	var skill: StringName = &""
	if event.is_action_pressed("rise") and not Input.is_action_pressed("block") and command_steps.size()>=2:
		var last := command_steps[-1]
		if last == Vector2i.UP and command_steps[-2] == Vector2i.UP:
			skill = &"ghost_slash"
		elif last == Vector2i.DOWN and command_steps[-2] == Vector2i.DOWN:
			skill = &"earth_wave"
		elif last == Vector2i.UP and command_steps[-2] == Vector2i.DOWN:
			skill = &"moon_slash"
		elif last.x != 0:
			if command_steps.size()==3 and command_steps[0]==Vector2i.UP and command_steps[1]==-last:
				skill = &"draw_slash"
			elif command_steps[-2] == last:
				skill = &"charge"
			elif command_steps[-2] == Vector2i.DOWN:
				skill = &"soul_hand" if command_steps.size()==3 and command_steps[0]==last else &"wave_grab"
			elif command_steps[-2] == Vector2i.UP:
				skill = &"triple_cut"
	# Keep the final direction until the caller copies it into the input buffer.
	if cross_input and skill != &"soul_hand": skill = &""
	if skill != &"" and Journey.command_locked(skill): skill = &""
	if skill == &"": command_steps.clear()
	return skill

## C 搓招识别：方向序列 + C 确认，整套须在 COMMAND_SEQUENCE_WINDOW 内完成。
## 上上+C=翔跃；下右+C=血之狂暴；上+C=暴走。空格跳跃。
func _read_buff_command(event: InputEvent) -> StringName:
	if not event.is_pressed(): return &""
	if action not in GROUND and action not in X_CUTS and action != &"slam":
		return &""
	# 方向键入队；第一个方向启动整套计时（后续方向不重置——整套 0.5s 内完成）
	for key: StringName in COMMAND_KEYS:
		if event.is_action_pressed(key) and not Input.is_action_pressed("block"):
			if buff_seq.is_empty(): buff_seq_left = COMMAND_SEQUENCE_WINDOW
			buff_seq.append(COMMAND_KEYS[key])
			if buff_seq.size() > 2: buff_seq.pop_front()
			return &""
	# C 确认（物理键码，不受两套键位方案影响）
	if event is InputEventKey and event.physical_keycode == KEY_C and not event.echo:
		var skill: StringName = &""
		if buff_seq_left > 0.0:
			var n := buff_seq.size()
			if n >= 2 and buff_seq[n-1] == Vector2i.UP and buff_seq[n-2] == Vector2i.UP:
				skill = &"soar"
			elif n >= 2 and buff_seq[n-2] == Vector2i.DOWN and buff_seq[n-1] == Vector2i.RIGHT:
				skill = &"focus"
			elif n >= 1 and buff_seq[n-1] == Vector2i.UP:
				skill = &"frenzy"
		buff_seq.clear()
		buff_seq_left = 0.0
		return skill
	return &""

## 搓招生效：血狂/暴走复用按键那条 request 路径；翔跃直接挂 buff。
func _apply_buff_command(skill: StringName) -> void:
	match skill:
		&"soar":
			soar_left = SOAR_DURATION
			_show_command_name("翔跃",Color(0.55,0.92,1.0))
		&"focus":
			if buff_left > 0.0 or action == &"focus":
				buff_left = 0.0
				if action == &"focus": _start(&"idle")
				_show_command_name("血之狂暴 解除",Color(1.0,0.55,0.5))
			else:
				pending = &"focus"
				pending_side = 0
				buffer_left = INPUT_BUFFER
				if ha_enabled: $BloodBuff.play()
				_show_command_name("血之狂暴",Color(1.0,0.35,0.3))
		&"frenzy":
			if frenzy_left > 0.0 or action == &"frenzy":
				frenzy_left = 0.0
				if action == &"frenzy": _start(&"idle")
				_show_command_name("暴走 解除",Color(1.0,0.75,0.4))
			else:
				pending = &"frenzy"
				pending_side = 0
				buffer_left = INPUT_BUFFER
				if ha_enabled: $Frenzy.play()
				_show_command_name("暴走",Color(1.0,0.65,0.2))

## 搓招成功时头顶飘出招式名：跟随角色，上浮淡出后自毁。
func _show_command_name(text: String, tint: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font",COMMAND_FONT)
	label.add_theme_font_size_override("font_size",22)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate = tint
	label.position = Vector2(-90.0,-268.0)
	label.size = Vector2(180.0,40.0)
	label.add_theme_color_override("font_outline_color",Color(0.06,0.04,0.05,0.95))
	label.add_theme_constant_override("outline_size",5)
	label.z_index = 40
	add_child(label)
	var fade := label.create_tween()
	fade.set_parallel(true)
	fade.tween_property(label,"position:y",label.position.y-26.0,0.85)
	fade.tween_property(label,"modulate:a",0.0,0.85)
	fade.chain().tween_callback(label.queue_free)

func _direction_tap(event: InputEvent, direction: int) -> void:
	if not event.is_pressed():
		if direction == sprint_direction:
			sprint_direction = 0
		if direction == tap_direction:
			tap_released = true
		return
	sprint_direction = 0
	if action not in [&"idle",&"run",&"walk"]:
		return
	if direction == tap_direction and tap_released and tap_left > 0.0:
		sprint_direction = direction
		if is_inside_tree() and get_parent() != null:
			var dust := CombatHitSpark.new()
			dust.setup(global_position, CombatHitSpark.Kind.DUST, direction, Color(0.86, 0.80, 0.68))
			get_parent().add_child(dust)
	tap_direction = direction
	tap_released = false
	tap_left = DOUBLE_TAP_WINDOW

func _unhandled_input(event: InputEvent) -> void:
	if action == &"defeat": return
	if event is InputEventKey and event.echo:
		return
	var command := _read_command(event)
	var command_side := 0
	if command != &"":
		command_side = facing if command_steps[-1].x == 0 else command_steps[-1].x
		command_steps.clear()
	if event.is_action("move_left"):
		_direction_tap(event,-1)
	elif event.is_action("move_right"):
		_direction_tap(event,1)
	if action == &"wave_grab" and not throw_released:
		if event.is_action_pressed("move_left"): wave_throw_side = -1
		elif event.is_action_pressed("move_right"): wave_throw_side = 1
	# F5 总开关：切换 J 普攻奶蛙"ha"音效（关=回落 swing，再按恢复）
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F5:
		ha_enabled = not ha_enabled
		Journey.voice_enabled = ha_enabled
		get_viewport().set_input_as_handled()
		return
	# C 搓招：方向序列 + C 确认，整套 0.5s 内完成。空格跳跃。
	var buff_skill := _read_buff_command(event)
	if buff_skill != &"":
		_apply_buff_command(buff_skill)
		return
	var request: StringName = &""
	if pending == &"guard" and event.is_action_released("block"):
		pending = &""
	if landing_grab == LandingGrab.DESCENDING: return
	if action == &"pickup": return
	if backstep_counter != BackstepCounter.NONE and event.is_action_pressed("soul_hand") and cooldown_left(&"soul_hand") <= 0:
		backstep_counter = BackstepCounter.GRAB
		pending = &""
		pending_side = 0
		return
	if event.is_action_pressed("attack") and action in [&"dodge",&"backstep_cut"]:
		if action == &"dodge":
			dodge_cut_at = elapsed
			cinder_landing = wields_heavy_sword()
			pending = &""
			_start(&"backstep_cut")
		return
	if action == &"down" and event.is_action_pressed("duck"):
		rebound_requested = cooldown_left(&"rebound") <= 0
		return
	if event.is_action_pressed("dodge"):
		if cooldown_left(&"dodge") <= 0 and (action in GROUND or action in X_CUTS or throw_released or grip_resisted):
			pending = &""
			cooldowns[&"dodge"] = DODGE_COOLDOWN
			_start(&"dodge")
			_update_art()
			_leave_dodge_echo()
		return
	if action == &"rebound": return
	if action == &"slam" and event.is_action_pressed("slam"):
		if slam_launched and slam_land_hold <= 0: chain_queued = true
		return
	if action == &"cross" and event.is_action_pressed("cross"):
		if last_frame < CROSS_FINISH_START: chain_queued = true
		return
	if action == &"moon_slash" and (event.is_action_pressed("moon_slash") or (using_command and event.is_action_pressed("rise"))):
		chain_queued = true
		queued_cut_direction.x = Input.get_axis("move_left","move_right")
		return
	if action == &"triple_cut" and (event.is_action_pressed("overhead") or (using_command and event.is_action_pressed("rise") and not Input.is_action_pressed("block"))):
		if rush_cut_stage < 2 and not chain_queued:
			queued_cut_direction = Input.get_vector("move_left","move_right","move_up","move_down")
			chain_queued = true
		return
	if action in X_CUTS and event.is_action_pressed("block"):
		request = &"guard"
	elif command != &"":
		if cooldown_left(command)>0: return
		request = command
	elif event.is_action_pressed("ghost_slash"):
		request = &"ghost_flash" if ghost_flash_input() else &"ghost_slash"
		if cooldown_left(request) > 0 or action == request: return
	elif event.is_action_pressed("earth_wave"):
		if cooldown_left(&"earth_wave") > 0: return
		request = &"earth_wave"
	elif event.is_action_pressed("moon_slash"):
		if cooldown_left(&"moon_slash") > 0: return
		request = &"moon_slash"
	elif event.is_action_pressed("draw_slash"):
		if cooldown_left(&"draw_slash") > 0: return
		request = &"draw_slash"
	elif event.is_action_pressed("attack") and action == &"charge_rise" and wields_heavy_sword():
		request = &"charge_finish"
	elif event.is_action_pressed("attack") and action == &"quick_pair":
		request = &"dash_thrust"
	elif event.is_action_pressed("attack"):
		if reverse_window > 0:
			facing = reverse_side
			recoil = 0
			pending = &""
			pending_side = 0
			_start(&"reverse_cut")
			_update_art()
			return
		if action in GROUND and Input.is_action_pressed("move_down") and can_pick_up_weapon.is_valid() and can_pick_up_weapon.call():
			pending = &""
			_start(&"pickup")
			get_viewport().set_input_as_handled()
			return
		if Input.is_action_pressed("block") and can_riposte():
			pending = &""
			pending_side = 0
			_start(&"thrust")
			return
		if action == &"silver_fall":
			return  # 银光落刃落地前不响应普攻（用户 2026-11-24：落地前不能再放其他技能）
		# 空中 ↓+普攻 = 银光落刃（用户 2026-11-24 拍板空中键位：只按 X=空中斩击、↓+X=落刃）。
		# CD 未好不吞键，回落普通空中斩击。直接落 pending（提前 return 会跳过函数尾部的 pending=request）。
		if action in [&"jump",&"air_cut"] and Input.is_action_pressed(&"move_down") \
				and cooldown_left(&"silver_fall") <= 0:
			pending = &"silver_fall"
			pending_side = 0
			buffer_left = INPUT_BUFFER
			return
		if action == &"air_cut":
			if air_cuts_used < MAX_AIR_CUTS and not chain_queued:
				queued_cut_direction.x = Input.get_axis("move_left","move_right")
				downward_return = Input.is_action_pressed(&"move_down")
				chain_queued = true
			return
		if action == &"air_return":
			return
		if action in CUTS or action in DUAL_CUTS:
			if not chain_queued or action == &"slash_3":
				queued_cut_direction.x = Input.get_axis("move_left","move_right")
				last_basic_press = elapsed
			chain_queued = true
			return
		request = &"attack"
		if action in GROUND and pending in [&"attack",&"attack_pair"]:
			if pending == &"attack_pair": return
			queued_cut_direction.x = Input.get_axis("move_left","move_right")
			request = &"attack_pair"
		else:
			basic_open_side = 0
			if action in GROUND:
				var side := Input.get_axis("move_left","move_right")
				basic_open_side = facing if side == 0 else int(signf(side))
	elif event.is_action_pressed("rise") and action == &"silver_fall" and not Input.is_action_pressed("block"):
		return
	elif event.is_action_pressed("rise") and action in [&"jump",&"air_cut",&"air_return",&"backstep_cut"]:
		if cooldown_left(&"silver_fall") > 0: return
		request = &"silver_fall"
	elif event.is_action_pressed("rise") and Input.is_action_pressed("block"):
		if cooldown_left(&"wave_grab") > 0: return
		request = &"wave_grab"
	elif event.is_action_pressed("leap"):
		if action == &"silver_fall": return
		request = &"jump"
	elif event is InputEventKey and event.physical_keycode == KEY_C and event.pressed and not event.echo and Input.is_action_pressed("move_down"):
		if action == &"silver_fall":
			return  # 银光落刃落地前不响应跳跃
		# ↓+C 搓出后跳闪避（DNF 原生输入，用户 2026-11-24 需求）：
		# 与 K 后跳同条件同参数（CD 0.65 / 无敌 0.32 / 位移 208，方向固定背向面朝）；
		# CD 未好或状态不允许（空中等）时回落普通跳，不吞键。K 键路径不动。
		if cooldown_left(&"dodge") <= 0 \
				and (action in GROUND or action in X_CUTS or throw_released or grip_resisted):
			pending = &""
			cooldowns[&"dodge"] = DODGE_COOLDOWN
			_start(&"dodge")
			_update_art()
			_leave_dodge_echo()
			return
		request = &"jump"
	elif event.is_action_pressed("focus"):
		# Q 是蓄势强化开关：蓄势中或已激活时再按则取消，否则播蓄势动画开场。
		if buff_left > 0.0 or action == &"focus":
			buff_left = 0.0
			if action == &"focus":
				_start(&"idle")  # 中断蓄势，防止后续帧再次开启 buff
		else:
			request = &"focus"
			if ha_enabled:
				$BloodBuff.play()  # 血之狂暴：按下 Q 即播（0-3s）
	elif event.is_action_pressed("frenzy"):
		# Y 是暴走开关：与蓄势各自独立计时。暴走期间普攻走双刀（阶段3做分段限制）。
		if frenzy_left > 0.0 or action == &"frenzy":
			frenzy_left = 0.0
			if action == &"frenzy":
				_start(&"idle")
		else:
			request = &"frenzy"
			if ha_enabled:
				$Frenzy.play()  # 暴走：按下 Y 即播（4-6s）
	elif event.is_action_pressed("awaken"):
		# T 是觉醒两段键：挂刀中再按=拔刀砸地；未挂刀=挂刀起手。
		if action == &"awaken_slash":
			return
		if awaken_ready_left > 0.0:
			request = &"awaken_slash"
		else:
			if cooldown_left(&"awaken") > 0.0:
				return
			request = &"awaken"
			if ha_enabled:
				$EarthCrush.play()  # 挂刀起手：4 秒笑声段（10-14s）
	else:
		for skill in SKILLS:
			if event.is_action_pressed(skill):
				if cooldown_left(skill) > 0.0:
					return
				request = skill
				# 技能音效：按键按下即播（不等动画帧）
				if skill == &"soul_grasp":
					if ha_enabled:
						$SoulSeal.play()  # 嗜魂封魔斩（9-10s）
				elif skill == &"slam" or skill == &"earth_crush":
					if ha_enabled:
						$EarthCrush.play()  # 崩山击/崩山裂地斩（10-14s）
				break
	if request != &"":
		pending = request
		pending_side = command_side
		var held_dir := Input.get_axis("move_left", "move_right")
		pending_turn_side = int(signf(held_dir)) if (command_side == 0 and held_dir != 0.0 and request not in [&"attack", &"attack_pair", &"jump", &"wave_grab"]) else 0
		buffer_left = INPUT_BUFFER

func _physics_process(delta: float) -> void:
	if action == &"defeat":
		_defeat_motion(delta)
		return
	var axis := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not cooldowns.is_empty():
		for skill: StringName in cooldowns.keys():
			var remaining := cooldowns[skill] - delta
			if remaining <= 0.0:
				cooldowns.erase(skill)
			else:
				cooldowns[skill] = remaining
	tap_left = maxf(0.0,tap_left-delta)
	soar_left = maxf(0.0,soar_left-delta)
	if not command_steps.is_empty():
		command_left -= delta
		if command_left <= 0: command_steps.clear()
	if not buff_seq.is_empty():
		buff_seq_left -= delta
		if buff_seq_left <= 0.0: buff_seq.clear()
	if sprint_direction != 0 and signf(axis.x) != sprint_direction:
		sprint_direction = 0
	var sprint := Input.is_action_pressed("sprint") or sprint_direction != 0
	if action in GROUND and axis.x != 0.0:
		facing = 1 if axis.x > 0.0 else -1
	if pending != &"":
		_try_request(sprint and axis.x != 0.0)
		buffer_left -= delta
		if buffer_left <= 0.0:
			pending = &""
			pending_side = 0
			pending_turn_side = 0
	elapsed += delta
	buff_left = maxf(0.0, buff_left - delta)
	frenzy_left = maxf(0.0, frenzy_left - delta)
	# 觉醒挂刀 buff 倒计时：超时自动拔刀（空中则标记，等回地面触发）
	if awaken_ready_left > 0.0:
		awaken_ready_left = maxf(0.0, awaken_ready_left - delta)
		if awaken_ready_left == 0.0:
			if action in GROUND:
				pending = &"awaken_slash"
				pending_side = 0
				buffer_left = 0.23
			else:
				awaken_auto_pending = true
	if awaken_auto_pending and action in GROUND and pending == &"":
		awaken_auto_pending = false
		pending = &"awaken_slash"
		pending_side = 0
		buffer_left = 0.23
	guard_flash = maxf(0.0, guard_flash - delta)
	rebound_exit_left = maxf(0.0,rebound_exit_left-delta)
	parry_left = maxf(0.0,parry_left-delta)
	riposte_left = maxf(0.0,riposte_left-delta)
	reverse_window = maxf(0.0,reverse_window-delta)
	if eruption_tick_left > 0:
		eruption_tick_clock -= delta
		while eruption_tick_left > 0 and eruption_tick_clock <= 0.0:
			_eruption_tick()
	if awaken_tick_left > 0:
		awaken_tick_clock -= delta
		if awaken_tick_clock <= 0.0:
			_awaken_tick()
	velocity = Vector2.ZERO
	if action == &"down" and rebound_requested and elevation <= 0.0 and elapsed >= REBOUND_LAND:
		recoil = 0
		pending = &""
		rebound_notified = false
		_start(&"rebound")
		if dungeon_cooldowns: cooldowns[&"rebound"] = REBOUND_COOLDOWN
		if ha_enabled: $ReboundSound.play()
	elif action == &"rebound":
		_render_pose(sprite.sprite_frames.get_frame_count(&"crouch")-1)
		queue_redraw()
		if elapsed >= REBOUND_MAX or (elapsed >= REBOUND_MIN and not Input.is_action_pressed("duck")):
			_start(&"idle")
			rebound_exit_left = REBOUND_EXIT
	elif action == &"pickup":
		_pickup_motion()
	elif action in [&"dodge",&"backstep_cut"]:
		_dodge_motion(delta)
	elif action in GROUND:
		_ground_motion(axis,sprint,delta)
	elif action == &"silver_fall":
		_silver_motion(delta)
	elif action in [&"jump", &"air_cut", &"air_return"]:
		_air_motion(axis, sprint, delta)
	elif action in [&"slam", &"earth_crush"]:
		_slam_motion(axis, delta)
	elif action == &"wave_grab":
		_wave_grab_motion()
	elif action == &"ghost_slash":
		_ghost_slash_motion(delta)
	elif action == &"draw_slash":
		_draw_slash_motion(delta)
	elif action == &"ghost_flash":
		_ghost_flash_motion()
	elif action == &"triple_cut":
		_triple_cut_motion(delta)
	elif action == &"moon_slash":
		var frame := mini(int(elapsed*24),MOON_END_FRAME-1)
		_advance(frame)
		if elapsed >= MOON_END_FRAME/24.0:
			if chain_queued and queued_cut_direction.x != 0: facing = int(signf(queued_cut_direction.x))
			_start(&"full_moon" if chain_queued else &"idle")
	elif action == &"charge":
		_shoulder_motion(delta)
	elif action == &"soul_grasp":
		_soul_grasp_motion(delta)
	elif action == &"soul_hand":
		_soul_hand_motion(delta)
	elif action == &"awaken2":
		_awaken2_motion(delta)
	else:
		_action_motion(delta)
	if elevation != reported_elevation:
		reported_elevation = elevation
		elevation_changed.emit(elevation)
	move_and_slide()
	if limit_movement:
		position = position.clamp(floor_bounds.position, floor_bounds.end)
	if action == &"silver_fall" and silver_recovery <= 0.0:
		_silver_contact()
	sprinting = action == &"run" and sprint and not velocity.is_zero_approx()
	$RunDust.process_material.direction = Vector3(-facing,-0.55,0)
	$RunDust.emitting = sprinting
	_update_art()
	if action in [&"dodge",&"backstep_cut"] and elevation>0 and global_position.distance_squared_to(last_dodge_echo) >= 18.0 * 18.0:
		_leave_dodge_echo()

func _pickup_motion() -> void:
	var count := sprite.sprite_frames.get_frame_count(&"crouch")
	var fps := sprite.sprite_frames.get_animation_speed(&"crouch")
	var step := mini(int(elapsed*fps),2*count-1)
	_render_pose(mini(step,2*count-1-step))
	if last_frame < count-1 and step >= count-1:
		weapon_pickup_contact.emit()
	last_frame = step
	if elapsed >= 2*count/fps: _start(&"idle")

func _dodge_progress(t: float) -> float:
	# Speed stays close to its takeoff value through the apex, then falls to zero.
	return (6.0*t - pow(t,6)) / 5.0

func _dodge_motion(delta: float) -> void:
	var cutting := action == &"backstep_cut"
	var flight := elapsed+dodge_cut_at if cutting else elapsed
	var t := clampf(flight / DODGE_TIME,0,1)
	var previous := clampf((flight-delta) / DODGE_TIME,0,1)
	var progress := _dodge_progress(t)
	velocity.x = -facing * DODGE_DISTANCE * (progress-_dodge_progress(previous)) / delta
	elevation = 4.0 * DODGE_HEIGHT * progress * (1.0-progress)
	if cutting:
		var frame := mini(2,int(elapsed*18.0))
		_advance(frame)
		if t >= 1.0 and frame >= 1 and cinder_landing:
			cinder_landing = false
			var wave := CinderWave.new()
			wave.weapon_damage = _damage(10,&"backstep_cut")
			wave.remaining = 165.0
			wave.facing = facing
			wave.position = position
			get_parent().add_child(wave)
		if t >= 1.0 and elapsed >= 0.19:
			_start(&"idle")
	elif t >= 1.0:
		if backstep_counter == BackstepCounter.GRAB and cooldown_left(&"soul_hand") <= 0:
			var side := Input.get_axis("move_left","move_right")
			if side != 0: facing = int(signf(side))
			_start(&"soul_hand")
		else:
			_start(&"idle")
	else:
		var frames := sprite.sprite_frames.get_frame_count(&"jump")
		_render_pose(mini(int(t * frames),frames-1))

func _leave_dodge_echo() -> void:
	last_dodge_echo = global_position
	_pose_echo(Vector2.ZERO,Color("#94d9ff9e"))

func _pose_echo(offset: Vector2, tint: Color) -> void:
	var echo := Sprite2D.new()
	echo.texture = sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
	echo.offset = sprite.offset
	echo.flip_h = sprite.flip_h
	echo.top_level = true
	echo.z_index = sprite.z_index - 1
	echo.modulate = tint
	add_child(echo)
	echo.global_transform = sprite.global_transform
	echo.global_position += offset
	var fade := echo.create_tween()
	fade.tween_property(echo,"modulate:a",0.0,0.18)
	fade.tween_callback(echo.queue_free)

func _try_request(horizontal_sprint: bool) -> void:
	if pending == &"ghost_flash":
		if action not in [&"idle",&"run",&"walk"] and not (action == &"quick_pair" and cut_connected): return
		_start(pending)
	elif pending == &"guard":
		if Input.is_action_pressed("block") and action in X_CUTS:
			if not cut_connected: return
			_start(&"guard")
			parry_left = maxf(0.0,PARRY_WINDOW-(INPUT_BUFFER-buffer_left))
	elif pending == &"dash_thrust":
		if action == &"quick_pair":
			if last_frame < HITS[&"quick_pair"][0][0]: return
			_start(pending)
	elif pending == &"charge_finish":
		if action == &"charge_rise" and wields_heavy_sword():
			if not cut_connected: return
			_start(pending)
	elif pending == &"soul_hand" and action == &"air_return" and landing_grab == LandingGrab.READY:
		landing_grab = LandingGrab.DESCENDING
		lift_speed = minf(lift_speed,-580.0)
	elif pending == &"silver_fall":
		if action == &"backstep_cut":
			if not can_backstep_dive(): return
			_start(&"silver_fall")
		elif action in [&"jump",&"air_cut",&"air_return"]:
			# 空中 ↓+普攻 直出落刃（2026-11-24：不再要求先命中空中目标）。
			# 上升期等够 16 高度；下落期任意高度立即发动（否则低空按 ↓+X 会永久卡在 pending）。
			if elevation >= 16 or lift_speed <= 0:
				_start(&"silver_fall")
			elif lift_speed > 0:
				return
	elif action == &"jump" and pending == &"attack" and air_cuts_used < MAX_AIR_CUTS:
		air_cuts_used += 1
		_start(&"air_cut")
	elif pending == &"jump" and (action in GROUND or (action in [&"rise",&"triple_cut",&"ghost_slash",&"charge_rise",&"full_moon",&"slash_3",&"eruption"] and air_contact)):
		var takeoff := jump_speed * (SOAR_JUMP_SCALE if soar_left > 0.0 else 1.0)
		lift_speed = takeoff * 0.76 if action == &"slash_3" else takeoff
		elevation = 0.01
		air_cuts_used = 0
		_start(&"jump")
	elif pending == &"overhead" and horizontal_sprint and (action in [&"idle",&"run",&"walk"] or (action in X_CUTS and cut_connected)):
		if cooldown_left(&"triple_cut") <= 0:
			facing = int(signf(Input.get_axis("move_left","move_right")))
			_start(&"triple_cut")
	elif (pending == &"scoop" and horizontal_sprint and action in [&"idle",&"run",&"walk"]) or (pending in [&"scoop",&"charge"] and action == &"quick_pair" and cut_connected):
		if cooldown_left(&"charge") <= 0: _start(&"charge")
	elif action in [&"thrust",&"reverse_cut"] and cut_connected and pending == &"attack":
		_start(_combo()[0])
	elif pending in [&"attack",&"rise"] and can_chase_wall_throw():
		_start(_combo()[0] if pending == &"attack" else &"rise")
	elif action == &"scoop" and air_contact and pending in [&"overhead",&"soul_hand"]:
		_start(pending)
	elif action in [&"reverse_cut",&"soul_grasp"] and cut_connected and pending == &"wave_grab":
		_start(pending)
	elif action in [&"reverse_cut",&"dash_thrust"] and cut_connected and pending in [&"soul_hand",&"rise"]:
		_start(pending)
	elif action in [&"soul_grasp",&"draw_slash",&"ghost_flash"] and cut_connected and pending in [&"rise",&"soul_hand"]:
		if action == &"ghost_flash":
			var side := Input.get_axis("move_left","move_right")
			if side != 0: facing = int(signf(side))
		_start(pending)
	elif action in [&"rise",&"silver_fall",&"slam",&"full_moon",&"eruption",&"triple_cut",&"charge_rise",&"scoop"] and air_contact and pending in [&"wave_grab",&"soul_hand",&"overhead",&"slam",&"cross",&"eruption",&"moon_slash"]:
		if pending != &"wave_grab":
			var held_x := Input.get_axis("move_left","move_right")
			var turn_side := int(signf(held_x)) if held_x != 0 else pending_turn_side
			if turn_side != 0 and pending_side == 0: facing = turn_side
		_start(pending)
	elif air_contact and pending == &"soul_hand" and action == &"moon_slash" and not chain_queued:
		_start(pending)
	elif pending == &"soul_hand" and can_cross_grab():
		_start(pending)
	elif (action in X_CUTS or action == &"thrust") and cut_connected and pending in [&"rise",&"scoop",&"soul_hand",&"soul_grasp",&"cross",&"slam",&"wave_grab",&"triple_cut",&"ghost_slash",&"earth_wave",&"moon_slash",&"draw_slash",&"eruption",&"earth_crush",&"overhead",&"awaken",&"awaken_slash",&"awaken2"]:
		if pending != &"wave_grab":
			var held_x := Input.get_axis("move_left","move_right")
			var turn_side := int(signf(held_x)) if held_x != 0 else pending_turn_side
			if turn_side != 0 and pending_side == 0: facing = turn_side
		_start(pending)
	elif action not in GROUND:
		return
	elif pending in [&"attack",&"attack_pair"]:
		var follow := pending == &"attack_pair"
		var running := horizontal_sprint and action in [&"idle",&"run",&"walk"]
		if basic_open_side != 0: facing = basic_open_side
		_start(&"quick_pair" if running else _combo()[0])
		if follow and running:
			pending = &"dash_thrust"
			buffer_left = INPUT_BUFFER
			return
		chain_queued = follow
	else:
		_start(pending)
	pending = &""
	pending_side = 0
	pending_turn_side = 0

func _is_town_scene() -> bool:
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		return false
	return Journey.TOWNS.has(scene_root.scene_file_path)

func _ground_motion(axis: Vector2, sprint: bool, delta: float) -> void:
	if Input.is_action_pressed("block"):
		_start(&"guard")
		if axis.x != 0: facing = int(signf(axis.x))
		if Input.is_action_just_pressed("block"):
			parry_left = PARRY_WINDOW
	elif Input.is_action_pressed("duck"):
		_start(&"crouch")
	elif axis != Vector2.ZERO:
		_start(&"run" if sprint or not _is_town_scene() else &"walk")
		velocity = axis * Vector2(1.0, depth_ratio) * (sprint_speed if sprint else walk_speed)
		if buff_left > 0.0:
			velocity *= BUFF_SPEED_SCALE
		velocity.x *= 1.0 + signf(axis.x)*chamber_wind
		if dungeon_cooldowns:
			velocity *= Brambles.speed_factor(get_tree(),global_position)
	else:
		_start(&"idle")
	var fps := sprite.sprite_frames.get_animation_speed(action)
	if action == &"run" and not sprint:
		fps *= 0.76
	var count := sprite.sprite_frames.get_frame_count(action)
	var index := int(elapsed * fps)
	var pose := index % count if action in [&"idle", &"run", &"walk"] else mini(index, count - 1)
	if action == &"guard":
		velocity.x = guard_push
		guard_push = move_toward(guard_push,0,900.0*delta)
		# 按住格挡定格第1帧；成功格挡后闪一次第2帧再回第1帧
		pose = GUARD_HIT_FRAME if guard_flash > 0.0 else 0
	_render_pose(pose)

func can_backstep_dive() -> bool:
	return action == &"backstep_cut" and cut_connected and elevation >= 16 and cooldown_left(&"silver_fall") <= 0

func _silver_motion(delta: float) -> void:
	var air_pose := 2  # F104 = air_cut 第3帧，全程保持到落地
	if silver_recovery > 0:
		silver_recovery -= delta
		if silver_recovery <= 0: _start(&"idle")
		return
	# 立刻开始下落（用户 2026-11-24）：无前摇悬停，初速 -SILVER_FALL_INIT 已在 _start 置好，
	# 期间重力恒定 → 下落速度线性增加直到落地；前冲 121px 仍按高度比例推进。
	lift_speed -= SILVER_FALL_GRAVITY*delta
	elevation = maxf(0,elevation+lift_speed*delta)
	_render_silver_pose(air_pose)
	_apply_silver_advance(delta)

func _silver_contact() -> void:
	if not silver_pierced and elevation <= 36:
		silver_pierced = true
		$Swing.play()
		Combat.strike(get_tree(),global_position,facing,42,elevation,_damage(16,&"silver_fall"),0.0,awaken_ready_left>0)
	if elevation > 0: return
	lift_speed = 0
	silver_recovery = 0.20
	_render_pose(sprite.sprite_frames.get_frame_count(&"slam")-1)
	SilverWaveFx.spawn(get_tree().current_scene, global_position)  # 地面椭圆冲击波（伤害仍走下方 silver_radius 椭圆判定）
	silver_landed.emit(global_position,silver_radius)
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	for target in get_tree().get_nodes_in_group("fighter_targets"):
		var feet: Vector2 = target.global_position + Vector2(target.pull_x,0)
		var offset := feet-global_position
		if target.air_elevation>30 or (offset/silver_radius).length_squared()>1: continue
		if Combat.blocked(covers,global_position,feet): continue
		var side := facing if is_zero_approx(offset.x) else int(signf(offset.x))
		if target.receive_weapon_hit(_damage(30,&"silver_fall"),side,0.58,global_position.x) and target.is_in_group("fighter_targets") and not target.has_super_armor():
			_confirm_air_contact(target)

func _air_motion(axis: Vector2, sprint: bool, delta: float) -> void:
	velocity = axis * Vector2(1.0, depth_ratio) * (sprint_speed if sprint else walk_speed) * 0.78
	if axis.x != 0.0 and action == &"jump":
		facing = 1 if axis.x > 0.0 else -1
	lift_speed -= gravity * delta
	elevation += lift_speed * delta
	if elevation <= 0.0 and lift_speed < 0.0:
		elevation = 0.0
		lift_speed = 0.0
		_start(&"soul_hand" if landing_grab == LandingGrab.DESCENDING else &"idle")
		return
	if action in [&"air_cut", &"air_return"]:
		var index := mini(2, int(elapsed * 16.0))
		_advance(index)
		if action == &"air_cut" and index == 2 and chain_queued:
			# 第一刀走完后可转身接第二刀，挥空也消耗次数。
			if queued_cut_direction.x != 0: facing = int(signf(queued_cut_direction.x))
			_restart_air_cut()
		if index >= 1 and lift_speed < 0.0:
			lift_speed -= 380.0 * delta
	else:
		var phase := clampf((jump_speed - lift_speed) / (2.0 * jump_speed), 0.0, 0.999)
		_render_pose(int(phase * sprite.sprite_frames.get_frame_count(&"jump")))

## 空中斩击续轮：不换动作（_start 会被 action==next 早退拦下），直接重置帧计时重走 F102-104，
## 命中表 HITS[&"air_cut"] 随 last_frame=-1 重新结算，每轮各自出伤害。
func _restart_air_cut() -> void:
	air_cuts_used += 1
	elapsed = 0.0
	last_frame = -1
	chain_queued = false
	cut_connected = false
	air_contact = false

## 崩山裂地斩武器特效层：anim 传 &"" 隐藏。挂 Sprite 子节点自动跟随跳跃高度，
## 翻转与挂点 x 镜像随 facing；段内重复调用幂等，跨段才重置播放。
func _set_crush_fx(anim: StringName) -> void:
	if _crush_fx == null:
		_crush_fx = AnimatedSprite2D.new()
		_crush_fx.sprite_frames = CrushFxFrames
		_crush_fx.centered = true
		_crush_fx.z_index = 15
		# 普通混合（同崩山击/十字斩）：源白底已在离线 make_crush_blade_fx.py v4 抠白成
		# 透明底（含 unmatte 去白边），运行时红色原样绘出保鲜红。
		# 实证教训：MUL 会把暗红内容×暗背景压成近黑（大血爆变黑框），已弃用。
		_crush_fx.visible = false
		sprite.add_child(_crush_fx)
	if anim == &"":
		_crush_fx.visible = false
		return
	_crush_fx.visible = true
	_crush_fx.flip_h = facing < 0
	var pos: Vector2 = CRUSH_FX_PHASE_POS.get(anim, Vector2.ZERO)
	_crush_fx.position = Vector2(pos.x * float(facing), pos.y)
	_crush_fx.scale = Vector2.ONE
	_crush_fx.rotation = 0.0
	_crush_fx.modulate = Color.WHITE
	_crush_fx.speed_scale = 1.0
	FxTuner.apply(_crush_fx, &"crush_blade", facing)
	if _crush_fx.animation != anim:
		_crush_fx.animation = anim
		_crush_fx.frame = 0
		PixelFX.play_clip(_crush_fx)

## 崩山击：起跳 F94-97 → 空中定格 F66 直到落地 → 落地砸击 F69 保持 3 帧。
## 崩山裂地斩：准备 F151×7 → 起跳 F95-97、升空维持 F97 → 下落全程 F66 → 落地 F69 保持 7 帧。
## 起跳后连续按住本招键 0.3 秒可加快前进。崩山击再次点 I 可提前劈落。
func _slam_motion(_axis: Vector2, delta: float) -> void:
	# 崩山击起跳后锁定方向：_axis 不参与朝向，facing 保持起跳瞬间的值，空中不接受转向。
	var count := sprite.sprite_frames.get_frame_count(action)
	var fps := sprite.sprite_frames.get_animation_speed(action)
	var prep_frames := 7 if action == &"earth_crush" else 0
	var is_prep := elapsed < prep_frames / fps
	if is_prep:
		# 准备阶段：站定，播 F151 准备帧
		_render_pose(mini(int(elapsed * fps), prep_frames - 1))
		if action == &"earth_crush":
			_set_crush_fx(&"charge")
	else:
		if not slam_launched:
			slam_launched = true
			lift_speed = jump_speed
			elevation = 0.01
			air_cuts_used = 0
		if action_held_time >= 0 and action_held_time < LONG_PRESS:
			action_held_time = minf(LONG_PRESS,action_held_time+delta) if Input.is_action_pressed(action) else -1.0
		var diving := action == &"slam" and chain_queued and elapsed >= 4.0/fps
		if diving: lift_speed = minf(lift_speed,-540.0)
		lift_speed -= gravity * delta
		elevation += lift_speed * delta
		# 方向在起跳瞬间锁定（facing 由地面阶段决定），空中不再随 axis 改写。
		var speed_factor := 1.5 if action_held_time >= LONG_PRESS else 1.0
		velocity.x = facing * walk_speed * (0.36 if diving else speed_factor)
		var landed := elevation <= 0.0 and lift_speed < 0.0
		if landed:
			elevation = 0.0
			lift_speed = 0.0
			velocity.x = 0.0
		# 落地砸击只在真正落地那一帧触发（修复：此前误挂在起跳后首帧，导致空中提前出 F69 与命中）
		if landed and slam_land_hold == 0.0:
			# 落地砸击：单次范围命中 + 击飞（音效已改到按键按下时播，补一记挥刃砸击体感）
			$Swing.pitch_scale = 0.78
			$Swing.play()
			_swing_shake(3.8, 0.11)
			_spawn_slash()
			if action == &"earth_crush":
				# 崩山裂地斩：落地岩浆三层复合（基底+抛石+血柱），血柱段 15 次范围伤害由回调结算
				var lava := EarthLavaFx.spawn(get_tree().current_scene, global_position, facing,
					func(origin: Vector2) -> void:
						Combat.strike_area(get_tree(), origin, EarthLavaFx.DAMAGE_RADIUS, 0.0, _damage(5,&"earth_crush"), 0.0, false, awaken_ready_left > 0.0))
				lava_landed.emit(lava.global_position,EarthLavaFx.BASE_HALF)
			else:
				# 崩山击落地气浪：翼上角下拼合成完整形状，锚点=刀中段（偏移常量在 slam_land_fx.gd）
				SlamLandFx.spawn(get_tree().current_scene, global_position, facing)
			var is_slam := action == &"slam"
			var reach := Combat.SLAM_REACH if is_slam else 150.0
			var extra_depth := Combat.SLAM_EXTRA_DEPTH if is_slam else 0.0
			var confirm := _confirm_launcher if is_slam else Callable()
			var land_damage := 42 if is_slam else 34
			Combat.strike(get_tree(), global_position, facing, reach, 0.0, _damage(land_damage,action), 1.0,
				awaken_ready_left > 0.0, false, confirm, false, false, extra_depth)
			slam_land_hold = (7.0 if action == &"earth_crush" else 3.0) / fps
		if slam_land_hold > 0.0:
			slam_land_hold = maxf(0.0, slam_land_hold - delta)
			_render_pose(count - 1)  # 落地保持末帧 F69
			if action == &"earth_crush":
				_set_crush_fx(&"land")
			if slam_land_hold == 0.0:
				_start(&"idle")
		else:
			var air_t := elapsed - prep_frames / fps
			var idx: int
			if action == &"earth_crush":
				# 上升：F95,F96,F97 顺序、之后维持 F97；下落：全程 F66（帧表 idx prep+3）
				idx = prep_frames + (3 if lift_speed < 0.0 else mini(int(air_t * fps), 2))
				match idx - prep_frames:
					0: _set_crush_fx(&"up0")
					1: _set_crush_fx(&"up1")
					2: _set_crush_fx(&"up2")
					3: _set_crush_fx(&"fall")
			else:
				# slam 空中钳位在 F66（倒数第2帧）直到落地；F69 只在落地保持段出
				idx = prep_frames + mini(int(air_t * fps), count - 2 - prep_frames)
			_render_pose(mini(idx, count - 1))

func _ghost_flash_motion() -> void:
	if elapsed < GHOST_FLASH_CONTACT:
		_render_pose(0 if elapsed < 0.09 else 1)
		return
	if last_frame < 2:
		var origin := global_position
		var travel := GHOST_FLASH_REACH
		if limit_movement:
			travel = minf(travel,absf((floor_bounds.end.x if facing > 0 else floor_bounds.position.x)-position.x))
		for guard in get_tree().get_nodes_in_group("shield_bearers"):
			if guard.can_screen(origin,facing,travel):
				travel = minf(travel,maxf(0.0,(guard.global_position.x-origin.x)*facing-16.0))
		var collision := move_and_collide(Vector2(facing*travel,0))
		var distance := absf(global_position.x-origin.x)
		var reach := distance
		if collision:
			reach = maxf(reach,(collision.get_position().x-origin.x)*facing+1)
		_render_pose(2)
		if distance > 12:
			for fraction in [1.0,0.64,0.30]:
				_pose_echo((origin-global_position)*float(fraction),Color("#bfa2ff99"))
			var arc := _blade_arc((origin-global_position)*0.5+Vector2(0,-55),facing,2.4,GhostPalette)
			arc.scale = Vector2(distance/145.0,0.24)
			SlashFx.spawn(get_tree().current_scene, &"ghost_flash",
				(origin + global_position) * 0.5 + Vector2(0.0, -56.0 - elevation),
				facing, {"core": Color("#f4ecff"), "edge": Color("#b47cff"), "wake": Color("#54208e")},
				distance * 0.62, SlashFx.Style.WIDE_IAIDO)
		if ha_enabled: $Swing.play()
		$Swing.pitch_scale = 0.84
		_swing_shake(3.8, 0.10)
		Combat.strike(get_tree(),origin,facing,reach,0,_damage(62,action),0,awaken_ready_left>0,false,_confirm_cut,true)
	last_frame = 2+mini(3,int((elapsed-GHOST_FLASH_CONTACT)*16))
	_render_pose(last_frame)
	if elapsed >= 0.54: _start(&"idle")

func _draw_slash_motion(_delta: float) -> void:
	# 蓄力段：完全锁定（velocity 在本帧已被清零、不改 facing），奶蛙保持 F41。
	if draw_release_at < 0:
		_render_pose(0)
		draw_charge_power = clampf(elapsed / DRAW_CHARGE_MAX, 0.0, 1.0)
		var hold_action: StringName = &"rise" if using_command else &"draw_slash"
		# 松键即放；或满 2s 自动释放（两者取先到者）。
		if Input.is_action_pressed(hold_action) and elapsed < DRAW_CHARGE_MAX:
			return
		# 冻结蓄力比例，收掉聚气特效，进入挥砍段。
		_clear_draw_charge_fx()
		draw_release_at = elapsed
	# 挥砍段：F41→F47，21fps 推进；第 F44 帧命中。
	var swing := elapsed - draw_release_at
	var frame := clampi(floori(swing * DRAW_SWING_FPS), 0, DRAW_POSE_COUNT - 1)
	if frame >= DRAW_HIT_POSE and last_frame < DRAW_HIT_POSE:
		if ha_enabled: $Swing.play()
		$Swing.pitch_scale = lerpf(0.94, 0.76, draw_charge_power)
		_swing_shake(lerpf(3.2, 5.2, draw_charge_power), 0.12)
		_spawn_draw_sweep(1.0 + draw_charge_power)
		cut_connected = Combat.draw_slash(get_tree(),global_position,facing,_damage(roundi(lerpf(42.0,76.0,draw_charge_power)),action),awaken_ready_left>0,1.0+draw_charge_power)
	last_frame = frame
	_render_pose(frame)
	if swing >= DRAW_POSE_COUNT / DRAW_SWING_FPS: _start(&"idle")

func _spawn_draw_sweep(reach_scale: float = 1.0) -> void:
	if Journey.debug_slash_overrides.has(&"draw_slash"):
		var cfg: Dictionary = Journey.debug_slash_overrides[&"draw_slash"]
		var off: Vector2 = cfg.get("offset", Vector2(74.0, -56.0))
		var drift_v: Vector2 = cfg.get("drift", Vector2(14.0, 0.0))
		SlashFx.spawn(
			sprite,
			&"draw_slash",
			Vector2(off.x * float(facing), off.y),
			facing,
			_slash_colors(&"draw_slash"),
			float(cfg.get("reach", 185.0 * reach_scale)),
			int(cfg.get("style", SlashFx.Style.WIDE_IAIDO)),
			true,
			Vector2(drift_v.x * float(facing), drift_v.y),
			float(cfg.get("scale", 1.0)),
			float(cfg.get("rot_deg", 0.0)),
			float(cfg.get("life", -1.0)),
			cfg
		)
		return
	# 使用原版 PixelFX (melee/spin-slash) 双层透明切片，保持原汁原味像素色彩与前后景层次。
	for layer in 2:
		var depth := -18.0 if layer == 0 else 18.0
		var arc := Sprite2D.new()
		arc.texture = DRAW_SLASH_SHEET
		arc.hframes = 5
		arc.vframes = 8
		arc.centered = false
		arc.scale = Vector2(2.45 * float(facing) * reach_scale, 1.6)
		arc.position = position + Vector2(0.0, depth)
		arc.offset = Vector2(-104.0, -84.0 - (35.0 + depth) / arc.scale.y)
		arc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var first := layer * 20
		arc.frame = first
		get_parent().add_child(arc)
		var playback := arc.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		PixelFX.grid(arc, arc.texture.get_size() / Vector2(5, 8), 5, first, first + 19, 20.0 / 0.34)
		playback.tween_interval(0.34)
		playback.tween_callback(arc.queue_free)
		FxTuner.apply(arc, &"draw_sweep", facing)

# 拔刀蓄力：现成 26 帧聚气序列，按蓄力比例映射帧号（黄→红渐进），加法混合渲染。
func _spawn_draw_charge_fx() -> void:
	_clear_draw_charge_fx()
	var fx := Sprite2D.new()
	fx.centered = true
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.position = DRAW_CHARGE_FX_OFFSET
	fx.z_index = 14
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = mat
	sprite.add_child(fx)
	fx.texture = DRAW_CHARGE_SHEET
	fx.hframes = 6
	fx.vframes = 5
	PixelFX.grid(fx, DRAW_CHARGE_SHEET.get_size() / Vector2(6,5),6,0,DRAW_CHARGE_FX_COUNT-1,DRAW_CHARGE_FX_COUNT / DRAW_CHARGE_MAX)
	draw_charge_fx = fx

func _clear_draw_charge_fx() -> void:
	if draw_charge_fx != null and is_instance_valid(draw_charge_fx):
		draw_charge_fx.queue_free()
	draw_charge_fx = null

func _ghost_slash_motion(delta: float) -> void:
	if ghost_release_at < 0:
		var side := Input.get_axis("move_left","move_right")
		if side != 0: facing = int(signf(side))
		var charge := clampf(elapsed/GHOST_FULL,0,1)
		_render_pose(0)  # 蓄力保持 F135（ghost_slash 动画首帧）
		ghost_blade.position = Vector2(-14*facing,-161)
		ghost_blade.scale = Vector2.ONE*lerpf(0.22,0.68,charge)
		if elapsed >= GHOST_FULL and elapsed-delta < GHOST_FULL and ha_enabled:
			$GhostTone.play()
		if Input.is_action_pressed(&"rise" if using_command else &"ghost_slash") and elapsed < GHOST_AUTO_RELEASE:
			return
		ghost_release_at = elapsed
	# 出刀段：8 帧（F135,136,137,138,139,140,140,140），10fps 对齐素材。
	var swing := elapsed-maxf(0.09,ghost_release_at)
	var frame := clampi(floori(swing*10),0,7)
	# 命中在 index2 = F137，与刀光特效首帧同时出现（伤害逻辑不动）。
	if frame >= 2 and last_frame < 2:
		var power := clampf(ghost_release_at/GHOST_FULL,0,1)
		var full := ghost_release_at >= GHOST_FULL
		var reach := lerpf(113,178,power)
		# 蓄力旋涡用毕即收（用户拍板：只换出刀刀光，旋涡不再借身播 finish_arc）
		if is_instance_valid(ghost_blade):
			ghost_blade.queue_free()
			ghost_blade = null
		# 新刀光：两组真透明序列挂回 sprite，逐帧跟随刀尖
		_clear_ghost_cut_fx()
		ghost_cut_fx = GhostBladeFx.spawn(sprite,facing)
		if ha_enabled: $Swing.play()
		$Swing.pitch_scale = 0.88
		_swing_shake(3.4, 0.10)
		Combat.strike(get_tree(),global_position,facing,reach,0,_damage(roundi(lerpf(26,56,power)),action),0.65 if full else 0.0,awaken_ready_left>0,false,_confirm_air_contact if full else Callable())
	last_frame = frame
	_render_pose(frame)
	if swing >= 0.8: _start(&"idle")

func _clear_ghost_cut_fx() -> void:
	if is_instance_valid(ghost_cut_fx):
		ghost_cut_fx.queue_free()
	ghost_cut_fx = null

func _triple_cut_motion(delta: float) -> void:
	var pose: StringName = TRIPLE_POSES[rush_cut_stage]
	var count := sprite.sprite_frames.get_frame_count(pose)
	var fps := 21.0
	var frame := mini(int(elapsed*fps),count-1)
	var contact: int = TRIPLE_CONTACT[rush_cut_stage]
	if frame <= contact:
		var advance := Vector2(facing,rush_cut_depth*0.36).normalized()*345.0
		if not test_move(global_transform,advance*delta):
			velocity = advance
		elif advance.y != 0 and not test_move(global_transform,Vector2(0,advance.y*delta)):
			velocity.y = advance.y
		elif advance.y != 0 and not test_move(global_transform,Vector2(advance.x*delta,0)):
			velocity.x = advance.x
	if last_frame < contact and frame >= contact:
		var finish := rush_cut_stage == 2
		$Swing.pitch_scale = 0.84 if finish else (1.04 if rush_cut_stage == 1 else 1.12)
		$Swing.play()
		if finish:
			_swing_shake(3.0, 0.09)
		_spawn_slash()
		Combat.strike(get_tree(),global_position,facing,110,0,_damage(28 if finish else (18 if rush_cut_stage == 1 else 16),action),0.65 if finish else 0.0,awaken_ready_left > 0,false,_confirm_launcher if finish else Callable())
	last_frame = frame
	_render_pose(frame)
	if elapsed < count/fps: return
	if chain_queued and rush_cut_stage < 2:
		rush_cut_stage += 1
		var held := Input.get_vector("move_left","move_right","move_up","move_down")
		var horizontal := held.x if held.x != 0 else queued_cut_direction.x
		if horizontal != 0: facing = int(signf(horizontal))
		rush_cut_depth = signf(held.y if held.y != 0 else queued_cut_direction.y)
		queued_cut_direction = Vector2.ZERO
		chain_queued = false
		elapsed = 0
		last_frame = -1
		_render_pose(0)
	else:
		_start(&"idle")

func _shoulder_motion(delta: float) -> void:
	var fps := sprite.sprite_frames.get_animation_speed(&"charge")
	var frame := int(elapsed*fps)
	if frame in [1,2,3]:
		var speed := 540.0
		var contact := Combat.shoulder_contact(get_tree(),global_position,facing,25+speed*delta)
		if contact:
			var power := _damage(18,&"charge")
			if contact.has_method("receive_weapon_hit"):
				shoulder_blocked = not contact.receive_weapon_hit(power,facing,0,global_position.x)
				if not shoulder_blocked and awaken_ready_left > 0: AwakenMarkFx.apply(contact)
			else:
				contact.strike(power,facing)
				shoulder_blocked = contact.hp > 0
			frame = 4
			elapsed = frame/fps
		else:
			velocity.x = facing*speed
	if frame >= sprite.sprite_frames.get_frame_count(&"charge"):
		_start(&"idle" if shoulder_blocked else &"charge_rise")
		return
	last_frame = frame
	_render_pose(frame)

func _action_motion(delta: float) -> void:
	var pose := sprite.animation
	var count := sprite.sprite_frames.get_frame_count(pose)
	var fps := sprite.sprite_frames.get_animation_speed(pose)
	# 暴走期间 J 普攻提速；仅血之狂暴激活时亦略微加快挥刀节奏
	if frenzy_left > 0.0 and (action in X_CUTS or action == &"dash_thrust"):
		fps *= FRENZY_FPS_SCALE
	elif buff_left > 0.0 and (action in X_CUTS or action == &"dash_thrust"):
		fps *= BUFF_SPEED_SCALE
	var index := maxi(maxi(0, last_frame), mini(int(elapsed * fps), count - 1))
	_advance(index)
	if action == &"blood_sword" and index >= 5:
		# 血剑：前5帧站定蓄力，第6帧起冲锋；2身位128px分摊在后9帧
		velocity.x = facing * (BLOOD_DASH / (9.0 / fps))
	elif action == &"dash_thrust" and index < 4:
		var reach := 12.0 + 215.0*delta
		if not Combat.shoulder_contact(get_tree(),global_position,facing,reach):
			velocity.x = facing*215.0
	elif action == &"thrust" and index < 4:
		var travel := minf(140.0*delta,maxf(0,(riposte_stop_x-global_position.x)*facing))
		# 盾牌已经横在刀路上时，脚步停在盾面前，刀锋交给正常格挡判定。
		for guard in get_tree().get_nodes_in_group("shield_bearers"):
			if guard.can_screen(global_position,facing,travel+12):
				travel = minf(travel,maxf(0,(guard.global_position.x-global_position.x)*facing-12))
		var step := Vector2(facing*travel,0)
		if travel > 0 and not Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,global_position+step,8):
			velocity = step/delta
	elif action == &"quick_pair" and index in [2, 3, 8]:
		velocity.x = facing * 125.0
	elif action in CUTS and index <= 1:
		velocity.x = facing * 85.0
	elif action in DUAL_CUTS and index <= 2:
		velocity.x = facing * 105.0
	elif action == &"rise" and index in [1, 2, 3]:
		velocity.x = facing * 95.0
	elif action == &"overhead" and index in [1, 2]:
		velocity.x = facing * 90.0
	elif action in [&"hurt", &"down"]:
		if elevation > 0.0:
			lift_speed -= gravity * delta
			elevation = maxf(0.0,elevation+lift_speed*delta)
			if elevation <= 0.0: lift_speed = 0.0
		velocity.x = recoil
		recoil = move_toward(recoil, 0.0, 640.0 * delta)
	var hold := 0.37 if action == &"down" else 0.0
	if action in [&"overhead",&"scoop"]:
		hold = 0.12
	if action == &"eruption":
		hold = 0.22  # 喷发末段后留出按键追击的收势时间。
	if action == &"awaken_slash":
		hold = AWAKEN_SLASH_HOLD  # 保持 F140 到 slash 特效完全播完（期间维持霸体，不可操作）
	var can_early_chain := chain_queued and COMBO_CANCEL_FRAMES.has(action) and index >= int(COMBO_CANCEL_FRAMES[action])
	if can_early_chain or (elapsed >= count / fps + hold and (action not in [&"hurt",&"down"] or elevation <= 0.0)):
		if chain_queued and (action in CUTS or action in DUAL_CUTS):
			# 单刀末段收完才重新起手，过早的按键不能越过收招。
			if action != &"slash_3" or elapsed-last_basic_press <= INPUT_BUFFER:
				var combo := _combo()
				var next_index := (combo.find(action)+1) % combo.size()
				if queued_cut_direction.x != 0: facing = int(signf(queued_cut_direction.x))
				_start(combo[next_index])
				return
		_start(&"idle")

## 二次觉醒（awaken2）2026-11-25 全阶段合并版：一二 24 帧 + 三四五 52 帧，全 30fps。
## 0-0.4s：本体复用 frenzy（12帧@18fps 播完定格），allinone 聚雾段；
## 0.4s：实心金球成形，隐藏本体+描边（口径沿用旧球体阶段，影子保留）；
## 0.7s（二阶段倒数第三帧）：三四五 52 帧起播（普通混合 z14 在 allinone z15 下方），
##   allinone 尾 6 帧（18-23）alpha 1.0→0.7 线性渐降让层，0.8s 自毁后由三四五接棒；
## 1.3-1.7s：4阶段飞扑（帧18蛙起扑→帧30龙卷落地）前扑 240px（ease-out，velocity 推进保留
##   碰撞），飞扑全程连续震屏；龙卷落地后位移收束，龙卷/收尾纯演出，fx/影子随 Player 前移；
## 2.367s：帧50 星爆——全屏一次 9999999 定点伤害（不走 _damage 缩放）+ 全屏闪光演出（fx 内
##   黑幕/光环ADD/白闪/大震）；
## 2.433s：三四五爆开末帧播完，_start(idle) 自动恢复本体——奶蛙显形在位移后的位置。
func _awaken2_motion(delta: float) -> void:
	var spd: float = Journey.debug_awaken2_speed
	if not is_equal_approx(spd, AWAKEN2_SPEED):
		elapsed += delta * (spd / AWAKEN2_SPEED - 1.0)
	var index := mini(int(elapsed * 18.0 * AWAKEN2_SPEED), 11)
	_advance(index)
	if elapsed >= 12.0 / AWAKEN2_FPS and not _awaken2_body_hidden:
		# 实心金球成形（特效帧12）：藏本体+描边，影子保留（2026-11-24 口径沿用）
		_awaken2_body_hidden = true
		sprite.visible = false
		_sync_outline()
	if elapsed >= AWAKEN2_ST345_START and not _awaken2_stage345_spawned:
		# 三四五阶段（52帧@30fps*AWAKEN2_SPEED，普通混合 z14 在 allinone z15 下方）：
		# 从二阶段倒数第三帧（帧21）起播；allinone 尾帧 alpha 渐降让层，自毁后由本层接棒。
		_awaken2_stage345_spawned = true
		_awaken2_stage = RivenStage345Fx.spawn(self, facing, spd)
	if elapsed >= 24.0 / AWAKEN2_FPS and not _awaken2_burst_shaken:
		# 全程节拍②：二阶段爆开末帧（allinone 自毁、三四五接棒）
		_awaken2_burst_shaken = true
		var sc2 := get_tree().current_scene
		if sc2 != null and sc2.has_method("shake"):
			sc2.shake(AWAKEN2_SHAKE_BURST.x, AWAKEN2_SHAKE_BURST.y)
	if elapsed >= AWAKEN2_HIT_T and not _awaken2_hit_done:
		# 伤害段：末尾爆炸（帧50 星爆）全屏高爆发大招，走 _damage 享血狂与武器加成；
		# 原点=飞扑后的新位置，半径覆盖全屏；mark_fx=true 带命中特效，不叠出血。
		_awaken2_hit_done = true
		Combat.strike_area(get_tree(), global_position, AWAKEN2_HIT_RADIUS, 0.0,
			_damage(AWAKEN2_HIT_DAMAGE, &"awaken2"), 0.0, false, true)
	if elapsed >= AWAKEN2_FINALE_SPAWN and not _awaken2_finale_spawned:
		# 节拍③：末尾爆炸全屏闪光（黑幕+光环ADD+白闪+大震在 fx 内部时间轴，龙卷定格起爆）
		_awaken2_finale_spawned = true
		var sc3 := get_tree().current_scene
		if sc3 != null:
			var center := _awaken2_stage.star_center() if is_instance_valid(_awaken2_stage) else global_position + Vector2(0, -248)
			RivenFinaleFlashFx.spawn(sc3, center, spd, facing)
	if elapsed >= AWAKEN2_POUNCE_START and not _awaken2_pounce_shaken:
		# 飞扑全程连续震屏：起扑时一次调用，时长=飞扑窗口（帧18→30），combat_feedback 内线性衰减到 0
		_awaken2_pounce_shaken = true
		var sc4 := get_tree().current_scene
		if sc4 != null and sc4.has_method("shake"):
			sc4.shake(AWAKEN2_SHAKE_POUNCE.x, AWAKEN2_SHAKE_POUNCE.y)
	if elapsed >= AWAKEN2_POUNCE_START and elapsed < AWAKEN2_POUNCE_END:
		# 4阶段全程向前飞扑（帧18-47：蛙起扑变身风暴→金球→龙卷，ease-out：起扑快、收势缓）。
		# velocity 推进保留墙体碰撞（口径同银光落刃 _apply_silver_advance）；fx 与影子是
		# 子节点随之整体前移，动画结束后奶蛙在位移后的新位置显形（_start(idle) 恢复本体）。
		var p := (elapsed - AWAKEN2_POUNCE_START) / (AWAKEN2_POUNCE_END - AWAKEN2_POUNCE_START)
		var target_x := _awaken2_pounce_origin_x + float(facing) * AWAKEN2_POUNCE_DIST * (1.0 - (1.0 - p) * (1.0 - p))
		velocity.x = (target_x - global_position.x) / maxf(delta, 0.0001)
	else:
		velocity.x = 0.0  # 飞扑窗口外不上力（聚球段/交接/收尾爆闪均原地定格）
	if elapsed >= AWAKEN2_TOTAL_TIME:
		_start(&"idle")  # _start 内恢复本体可见性

## 噬魂封魔斩：前 6 帧（F170→F172）播放并定格为吸取姿势，可长按最长 3 秒；
## 期间每 0.1s 把最右侧弧线范围内的目标向身边拉动；松开技能键或超时 → 斩击段。
## 松键锁住当前站位，第 11 帧按实际刀口结算，随后放开。
func _soul_grasp_motion(delta: float) -> void:
	var count := sprite.sprite_frames.get_frame_count(action)
	var fps := sprite.sprite_frames.get_animation_speed(action)
	if soul_grasp_absorb_left > 0.0:
		# 吸取段：正常播完前 6 帧后定格在 F172（帧 5）
		var index := mini(int(elapsed * fps), 5)
		_advance(index)
		if index >= 5:
			soul_grasp_absorb_left -= delta
			soul_grasp_pull_clock -= delta
			if soul_grasp_pull_clock <= 0.0:
				soul_grasp_pull_clock = SOUL_GRASP_PULL_INTERVAL
				_soul_grasp_pull()
			if soul_grasp_absorb_left <= 0.0 or not Input.is_action_pressed(&"soul_grasp"):
				soul_grasp_absorb_left = 0.0
				elapsed = 6.0 / fps
				last_frame = 5  # 斩击段从帧 6 推进，不重复结算吸取段
				_advance(6)
	else:
		# 斩击段：从帧 6 起正常推进，播完回 idle
		var index := mini(int(elapsed * fps), count - 1)
		_advance(index)
		if elapsed >= count / fps:
			_start(&"idle")

## 噬魂封魔斩吸取：把最右侧弧线范围内的目标吸到身前 SOUL_GRASP_HOLD_GAP 处按住。
func _soul_grasp_pull() -> void:
	var caught: Array[Node2D] = []
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var shields := Combat.screening_shields(get_tree(),global_position,facing,SOUL_GRASP_PULL_RANGE,covers,SOUL_GRASP_DEPTH)
	for target in get_tree().get_nodes_in_group("fighter_targets"):
		if not target is Node2D or not target.has_method("hold_pull_position"):
			continue
		if target.has_super_armor() or (target.pull_active and target not in vortex_targets): continue
		var feet: Vector2 = target.global_position+Vector2(target.pull_x,0)
		var ahead := (feet.x-global_position.x)*facing
		if ahead < 0 or ahead > SOUL_GRASP_PULL_RANGE or absf(feet.y-global_position.y) > SOUL_GRASP_DEPTH or target.air_elevation > elevation+104: continue
		if Combat.blocked(covers,global_position,feet) or shields.any(func(g): return g==target or g.screens_ally(global_position,target)):
			continue
		target.pull_toward(target.pull_x-facing*maxf(ahead-SOUL_GRASP_HOLD_GAP,0))
		if target.pull_active:
			target.pull_lane = global_position.y
			caught.append(target)
	for target in vortex_targets:
		if is_instance_valid(target) and target not in caught: target.release_pull()
	vortex_targets = caught

## 斩击/被打断时放开被吸住的目标（美术体自行滑回原位）。
func _release_soul_grasp_pull() -> void:
	for target in vortex_targets:
		if is_instance_valid(target): target.release_pull()
	vortex_targets.clear()

## 噬魂之手吸住：把目标美术体固定按在拳头前方（间距 = SOUL_HAND_HOLD_GAP，绝对定位）。
## pull_toward 是相对目标原位的偏移，须按当前根点距离换算；dummy 侧 pull_active 每帧平滑趋近。
## 每帧调用：目标被外力推移或玩家走动时都保持贴在手上。
func _soul_hand_hold() -> void:
	if not is_instance_valid(absorb_target):
		return
	if not absorb_target.pull_active or not absorb_target.is_in_group("fighter_targets") or Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,absorb_target.global_position+Vector2(absorb_target.pull_x,0)):
		absorb_target.release_pull()
		absorb_target = null
		return
	var offset: Vector2 = (absorb_target as Node2D).global_position - global_position
	var ahead := offset.x * facing
	var shift: float = maxf(ahead - SOUL_HAND_HOLD_GAP, 0.0)
	absorb_target.pull_toward(-facing * shift)

func _catch_wave_target() -> void:
	var covers := get_tree().get_nodes_in_group("dungeon_cover")
	var shields := Combat.screening_shields(get_tree(),global_position,facing,WAVE_GRAB_REACH.x,covers)
	var nearest := Vector3.INF
	var front: Node2D
	for target in get_tree().get_nodes_in_group("fighter_targets"):
		if not target.has_method("pull_toward"): continue
		var feet: Vector2 = target.global_position + Vector2(target.pull_x,0)
		var offset := feet - global_position
		var ahead := offset.x*facing
		var order := Combat.body_contact_order(ahead,offset.y,float(target.get_meta("hit_radius",22)))
		if ahead < 0 or order.x > WAVE_GRAB_REACH.x or absf(offset.y)>WAVE_GRAB_REACH.y or target.air_elevation>76: continue
		if order >= nearest or Combat.blocked(covers,global_position,feet): continue
		if shields.any(func(guard): return guard.screens_ally(global_position,target)): continue
		nearest = order
		front = target
	if not is_instance_valid(front) or front.pull_active: return
	# 捞斩从盾底挑起，用武器命中入口播放破盾反馈并先锁住首领的破绽。
	if not front.receive_weapon_hit(_damage(8,action),facing,0.48,global_position.x,true): return
	if not front.is_in_group("fighter_targets"): return
	if not front.pull_active:
		if front.has_super_armor(): _repel_grip(front)
		return
	wave_victim = front
	front.pull_toward(global_position.x + facing*47 - front.global_position.x)
	wave_arc = AnimatedSprite2D.new()
	wave_arc.sprite_frames = CrossSlashFx.FINISH_ARC_FRAMES
	wave_arc.animation = &"finish_arc"
	wave_arc.scale = Vector2(0.55,0.55)
	wave_arc.z_index = 15
	wave_arc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(wave_arc)

func _wave_holds_target() -> bool:
	return is_instance_valid(wave_victim) and wave_victim.pull_active and wave_victim.is_in_group("fighter_targets")

func can_chase_wall_throw() -> bool:
	if not throw_released or not is_instance_valid(thrown_target): return false
	return thrown_target.is_in_group("fighter_targets") and "wall_rebound" in thrown_target and thrown_target.wall_rebound and thrown_target.airborne

func _throw_target(body: Node2D, downward := false) -> void:
	body.spit_out(facing,downward)
	thrown_target = body
	throw_released = true

func has_grab_protection() -> bool:
	if action == &"wave_grab": return _wave_holds_target()
	return action == &"soul_hand" and is_instance_valid(absorb_target) and absorb_target.pull_active and absorb_target.is_in_group("fighter_targets")

func _release_wave() -> void:
	if is_instance_valid(wave_victim): wave_victim.release_pull()
	wave_victim = null
	if is_instance_valid(wave_arc): wave_arc.queue_free()
	wave_arc = null

func _exit_tree() -> void:
	_release_soul_grasp_pull()
	if is_instance_valid(wave_victim): wave_victim.release_pull()
	if is_instance_valid(absorb_target): absorb_target.release_pull()

func _wave_grab_motion() -> void:
	# 捞斩图集十帧：探剑、锁定、波轮两击、抛出。空挥只播探剑和收势。
	var frame := mini(int(elapsed*15),9)
	if is_instance_valid(wave_arc):
		if not _wave_holds_target() or Combat.blocked(get_tree().get_nodes_in_group("dungeon_cover"),global_position,wave_victim.global_position+Vector2(wave_victim.pull_x,0)):
			_release_wave()
	for step in range(last_frame+1,frame+1):
		if step == 2:
			if ha_enabled: $Swing.play()
			_catch_wave_target()
		if not is_instance_valid(wave_victim): continue
		if step in [4,6,8]:
			var center: Vector2 = wave_victim.global_position + Vector2(wave_victim.pull_x,0)
			var finish := step == 8
			var reverse_throw := finish and wave_throw_side != facing
			if finish: facing = wave_throw_side
			var height: float = 48+wave_victim.air_elevation
			var arc := FlashFx.spawn(get_parent(),4,center+Vector2(0,-height),facing,2.0 if finish else 1.35,0.16,Color("#9ee6ff"))
			arc.rotation = facing*(step-4)*0.85
			Combat.strike_wave_ring(get_tree(),center,height,_damage(28 if finish else 10,action),awaken_ready_left>0)
			if not _wave_holds_target():
				_release_wave()
			elif finish:
				_throw_target(wave_victim,reverse_throw)
				_release_wave()
	last_frame = frame
	if is_instance_valid(wave_arc) and is_instance_valid(wave_victim):
		wave_arc.global_position = wave_victim.global_position + Vector2(wave_victim.pull_x,-48-wave_victim.air_elevation)
		wave_arc.rotation = facing*(elapsed-2.0/15)*TAU*2.5
		wave_arc.frame = frame%2
	_render_pose(frame)
	if elapsed >= 10.0/15: _start(&"idle")

## 噬魂之手：前 3 帧（F170→F172）播放，第 3 帧命中拉人并定格为吸取姿势，可长按最长 1 秒；
## 期间每帧把吸住的目标按在拳头处；松开技能键或超时 → 喷出段（帧 3 起）：目标击飞 + 星芒/喷流特效，播完回 idle。
func _soul_hand_motion(delta: float) -> void:
	var count := sprite.sprite_frames.get_frame_count(action)
	var fps := sprite.sprite_frames.get_animation_speed(action)
	if soul_hand_absorb_left > 0.0:
		# 吸取段：正常播完前 3 帧后定格在 F172（帧 2）
		var index := mini(int(elapsed * fps), 2)
		_advance(index)
		if index >= 2:
			soul_hand_absorb_left -= delta
			_soul_hand_hold()
			var held := Input.is_action_pressed(&"rise" if using_command else &"soul_hand")
			if held and is_instance_valid(absorb_target) and absorb_target.bleeding_at_grip:
				var charges := mini(BLOOD_CHARGE_MAX,floori((SOUL_HAND_ABSORB_MAX-soul_hand_absorb_left)/BLOOD_CHARGE_INTERVAL))
				if charges>blood_charges:
					blood_charges = charges
					soul_hand_fx.charge_pulse(charges)
			if soul_hand_absorb_left <= 0.0 or not is_instance_valid(absorb_target) or not held:
				soul_hand_absorb_left = 0.0
				elapsed = float(SOUL_HAND_SPIT_FRAME) / fps
				last_frame = SOUL_HAND_SPIT_FRAME - 1  # 喷出段从帧 3 推进，不重复结算吸取段
				_advance(SOUL_HAND_SPIT_FRAME)
	else:
		# 喷出段：从帧 3 起正常推进，播完回 idle
		var index := mini(int(elapsed * fps), count - 1)
		_advance(index)
		if elapsed >= count / fps:
			_start(&"idle")

func _blade_cue_due(frame: int, contact: int) -> bool:
	if action in [&"moon_slash", &"full_moon", &"soul_hand"]: return false
	if action == &"blood_sword" and contact != 11: return false
	if action == &"cross" and chain_queued and contact >= CROSS_FINISH_START: return false
	var cue := swing_frame(action, contact)
	var cfg: Dictionary = Journey.debug_slash_overrides.get(action, {})
	if cfg.has("trigger_frame"):
		var first: int = HITS[action][0][0]
		cue = maxi(0, cue + int(cfg.trigger_frame) - swing_frame(action, first))
	return frame == cue

func _advance(index: int) -> void:
	# 挑空强度：上挑/升龙/满月=高浮空；双刀三四段、后撤/回身斩、捞斩均提供清晰浮空窗口；slash_3 维持 0.6 小浮空。
	var launch: float = 0.0
	if action in [&"rise",&"charge_rise",&"full_moon"]:
		launch = 1.06
	elif action == &"scoop":
		launch = 0.85
	elif action in [&"dual_4",&"cut_4"]:
		launch = 0.82
	elif action in [&"dual_3",&"cut_3"]:
		launch = 0.56
	elif action == &"slash_3":
		launch = SLASH3_LAUNCH
	for i in range(last_frame + 1, index + 1):
		for hit in HITS.get(action, []):
			if _blade_cue_due(i, hit[0]):
				_spawn_slash(hit[0])
			if hit[0] == i:
				# 血剑：冲锋三帧只结算一次命中，命中后不再重复打击同一目标
				if action == &"blood_sword" and blood_sword_hit_done:
					continue
				if action == &"cross" and chain_queued and i >= CROSS_FINISH_START:
					$Swing.pitch_scale = 0.86
					$Swing.play()
					var blade := BloodCross.new()
					blade.facing = facing
					blade.weapon_damage = _damage(hit[2],action)
					blade.mark_on_hit = awaken_ready_left > 0
					blade.position = position
					get_parent().add_child(blade)
					continue
				if action in X_CUTS and ha_enabled:
					$Ha.play()  # J 普攻命中：AudioStreamRandomizer 随机播一条奶蛙"ha"（F5 开关）
				$Swing.pitch_scale = 0.84 if action in [&"slash_3", &"cut_4", &"dual_4", &"overhead", &"charge_finish", &"backstep_cut"] else (1.08 if action in [&"dual_1", &"dual_2", &"dual_3", &"air_cut", &"thrust"] else 0.98)
				$Swing.play()
				if action in [&"overhead", &"charge_finish", &"soul_grasp"]:
					_swing_shake(3.5, 0.10)
				if action in [&"moon_slash",&"full_moon"]:
					_moon_arc(i)
				var finisher := action in [&"slash_3", &"dual_4", &"air_return"]
				var confirm := _confirm_air_contact if action in [&"rise",&"charge_rise",&"full_moon",&"air_cut",&"air_return"] else Callable()
				if action == &"moon_slash" and i >= MOON_RETURN_FRAME:
					launch = 0.67
					confirm = _confirm_air_contact
				if action == &"air_return" and downward_return: confirm = _drive_down
				if action == &"soul_hand": confirm = _confirm_grip
				if action == &"backstep_cut" or (action == &"cross" and i < CROSS_FINISH_START): confirm = _confirm_cut
				var can_chain := action in X_CUTS or action in [&"thrust",&"dash_thrust",&"soul_grasp",&"reverse_cut"]
				if can_chain: confirm = _confirm_cut
				if action in [&"charge_rise",&"slash_3"]: confirm = _confirm_launcher
				if action == &"scoop": confirm = _confirm_rising_target
				if action in [&"charge_finish",&"overhead"]: confirm = _hammer_down
				if action == &"reverse_cut": confirm = _confirm_reverse_cut
				var landed := Combat.strike(get_tree(), global_position, facing, hit[1], elevation, _damage(hit[2],_weapon_skill()), launch, awaken_ready_left > 0.0, finisher, confirm, can_chain, action == &"soul_hand", 0.0, _blade_contact_world(i))
				if action == &"soul_grasp": _release_soul_grasp_pull()
				if action == &"blood_sword" and landed > 0:
					blood_sword_hit_done = true
		if action == &"soul_hand" and i == 0:
			# 吸取开始：起视觉容器（红色粒子叠手部循环），重置蓄力计时
			soul_hand_absorb_left = SOUL_HAND_ABSORB_MAX
			soul_hand_fx = SoulHandFx.spawn(sprite, SOUL_GRASP_HAND_OFFSET, facing, self)
		elif action == &"soul_hand" and i == 2:
			# 吸取命中：把身前目标固定吸到拳头处按住（绝对定位，与站位距离无关）
			_soul_hand_hold()
		elif action == &"soul_hand" and i == SOUL_HAND_SPIT_FRAME:
			# 喷出：目标横向击飞 + 挑飞；粒子退场，星芒闪现后喷流三叠在手前方播放
			var caught := is_instance_valid(absorb_target) and absorb_target.is_in_group("fighter_targets") and bool(absorb_target.pull_active)
			if caught:
				Combat.soul_burst(get_tree(),global_position,facing,_damage(12+12*blood_charges,action),awaken_ready_left > 0,blood_charges)
				if absorb_target.is_in_group("fighter_targets"):
					_throw_target(absorb_target)
				else: absorb_target.release_pull()
			absorb_target = null
			if soul_hand_fx != null:
				if caught: soul_hand_fx.play_spit(blood_charges)
				else: soul_hand_fx.abort()
				soul_hand_fx = null
		elif action == &"eruption" and i == ERUPTION_CONTACT_FRAME:
			# 怒气爆发：特效从脚下炸开，随后连续 8 段范围命中（总伤害 24，每段 3）
			eruption_series = EruptionFx.spawn(get_tree().current_scene, global_position).get_instance_id()
			eruption_tick_origin = global_position
			eruption_tick_left = ERUPTION_TICKS
			eruption_tick_clock = 0.0
			_eruption_tick()
		elif action == &"cross" and i == 0:
			# 官方十字斩第一/二段：横斩痕 gif 10 帧 1:1 盖住前 10 帧（F42-47 + F61-64）
			cross_trail = CrossSlashFx.spawn_slash(get_tree().current_scene,
					global_position + Vector2(facing * 78.0, -104.0 - elevation), facing)
		elif action == &"cross" and i == CROSS_FINISH_START:
			if chain_queued:
				_blade_arc(Vector2(facing*46,-70),facing,1.8).scale = Vector2(0.52,0.58)
			else:
				CrossSlashFx.spawn_finish(get_tree().current_scene,
					global_position + Vector2(facing * 78.0, -104.0 - elevation), facing)
		elif action == &"focus" and i == 0:
			# 血之狂暴起手血光：10 帧真透明特效从左手心冒出、向右上飘散，跟随本体一次播完自毁。
			# 挂 Sprite 子节点跟随身体；容器整体按 facing 镜像（朝左时血光改向左飘）。
			BloodBurstFx.spawn(sprite, SOUL_GRASP_HAND_OFFSET, facing)
		elif action == &"focus" and i == 7:
			buff_left = BUFF_DURATION
		elif action == &"awaken" and i == AWAKEN_READY_FRAME:
			# 觉醒挂刀完成：进入挂刀 buff（可走动，30 秒内再按 T 拔刀，超时自动拔刀）
			# 同帧在背后生成觉醒刀（刀本体 + 反向叠闪光一次，播完只留刀）
			awaken_ready_left = AWAKEN_READY_MAX
			if _awaken_blade == null:
				_awaken_blade = AwakenBladeFx.spawn(sprite)
				_awaken_blade.set_facing(facing)
		elif action == &"awaken_slash" and i == AWAKEN_SLASH_CHANGE_FRAME:
			# 拔刀蓄力段 F135x3：刀位置正向叠 change-n + 反向叠 change-d（3帧@18fps 同步）；
			# 同时地面岩石被顶破（split-d 12帧）——在冲天火光之前先播（用户 18:14 拍板）
			var blade_offset := _awaken_blade.position * Vector2(facing, 1) if is_instance_valid(_awaken_blade) else AwakenSlashFx.CHANGE_OFFSET
			AwakenSlashFx.spawn_change(sprite, facing, blade_offset)
			# 地面岩石顶破：挂场景根、生成瞬间锁定世界坐标——砸在地上一个坑，
			# 不跟玩家走（2026-11-22 19:07 用户抓的 bug：原来挂 Sprite 下会跟着人跑）
			AwakenLavaFx.spawn_base_d(get_tree().current_scene, sprite.global_position, facing)
		elif action == &"awaken_slash" and i == AWAKEN_SLASH_FX_FRAME:
			# 劈砍段 F138~140：面前正向叠 slash-n(3帧) + 反向叠 slash-d(4帧)，d 晚收一拍
			AwakenSlashFx.spawn_slash(sprite, facing)
			# F138 熔岩圈基底：挂场景根、锁定砸地落点（坑留在原地不跟人）；split-n1 真透明
			# 直接用（4→0→1→2→3），播完定格末帧保持到演出结束
			AwakenLavaFx.spawn_base_n(get_tree().current_scene, sprite.global_position, facing)
		elif action == &"awaken_slash" and i == AWAKEN_SLASH_HIT_FRAME:
			# 觉醒拔刀砸地：清挂刀 buff + 背后刀离场 + 一次范围伤害（不挑空）+ 熔岩冲天多段起表
			awaken_ready_left = 0.0
			awaken_auto_pending = false
			if _awaken_blade != null:
				_awaken_blade.queue_free()
				_awaken_blade = null
			# 演出基准点 = 基底中心（熔岩圈）世界坐标：柱阵/burst/多段伤害全部以它为准，
			# 配件特效围绕基底散布并从基底上方生长（用户 17:54 拍板「以基地为基础」）。
			awaken_tick_origin = sprite.global_position + Vector2(
				AwakenLavaFx.BASE_OFFSET.x * float(facing), AwakenLavaFx.BASE_OFFSET.y)
			awaken_tick_left = AWAKEN_TICKS
			# 不立即 _awaken_tick()：首段等地面岩石顶破(split-d)播完才起火光冲天（用户 18:27 拍板）
			awaken_tick_clock = AWAKEN_TICK_DELAY
			if ha_enabled:
				$AwakenFull.play()  # 拔刀砸地：完整奶蛙原声（14.77s）
			Combat.strike_area(get_tree(), awaken_tick_origin, AWAKEN_SLASH_RADIUS,
				elevation, _damage(AWAKEN_SLASH_DAMAGE,&"awaken"), 0.0, false, true, 0, Callable(), _awaken_damage_limit.bind(0))
			# 熔岩冲天迸发起爆：大爆闪+白光柱+金色星芒+火星+烟+碎石条（基底中心，绝对坐标不跟人）
			var scene := get_tree().current_scene
			if scene != null:
				AwakenLavaFx.spawn_burst(scene, awaken_tick_origin, facing)
		elif action == &"frenzy" and i == 6:
			frenzy_left = FRENZY_DURATION
			# 暴走红环：脚下炸开一圈（DNF effect306/b-01，6帧 10fps 播完自毁），
			# 冲击波一次范围伤害并使敌人出血（5 秒每秒掉血），伴随一次屏幕抖动
			var scene := get_tree().current_scene
			Combat.strike_area(get_tree(), global_position, FRENZY_WAVE_RADIUS,
				elevation, _damage(FRENZY_WAVE_DAMAGE), 0.0, true, awaken_ready_left > 0.0)
			BerserkFx.spawn(scene, global_position)
			if scene != null and scene.has_method("shake"):
				scene.shake()
		elif action == &"soul_grasp" and i == 0:
			# 吸取开始：起视觉容器（鬼手+漩涡+光球+五弧线），重置蓄力计时
			soul_grasp_absorb_left = SOUL_GRASP_ABSORB_MAX
			soul_grasp_pull_clock = 0.0
			soul_grasp_fx = SoulGraspFx.spawn(sprite, SOUL_GRASP_HAND_OFFSET, facing, self)
		elif action == &"soul_grasp" and i == 6:
			for target in vortex_targets:
				if is_instance_valid(target): target.hold_pull_position()
			if soul_grasp_fx != null:
				soul_grasp_fx.play_slash()
				soul_grasp_fx = null
		elif action == &"earth_wave" and i == 3:
			$Swing.play()
			EarthWave.spawn_swing(sprite,facing)
			var wave := EarthWave.new()
			wave.facing = facing
			wave.weapon_damage = _damage(32,action)
			wave.mark_on_hit = awaken_ready_left > 0
			wave.position = position
			get_parent().add_child(wave)
		elif action == &"throw" and i == 2:
			var blade := Knife.new()
			blade.facing = facing
			blade.power = _damage(14)
			get_parent().add_child(blade)
			blade.global_position = global_position + Vector2(facing * 42.0, 0.0)
	last_frame = index
	_render_pose(index)

## 怒气爆发单段：首段击飞，后续段在空中续浮；8 段合计 24 点。
func _eruption_tick() -> void:
	if eruption_tick_left <= 0:
		return
	var is_first: bool = eruption_tick_left == ERUPTION_TICKS
	eruption_tick_left -= 1
	eruption_tick_clock += ERUPTION_TICK_GAP
	var launch := 0.0
	var contact := Callable()
	if is_first:
		launch = 1.0
		if ha_enabled: $Frenzy.play()
	elif eruption_tick_left == 0:
		launch = 0.8
		contact = _confirm_rising_target
	else:
		contact = _suspend_in_eruption
	Combat.strike_area(get_tree(), eruption_tick_origin, Combat.ERUPTION_RADIUS, elevation,
		_damage(ERUPTION_TICK_DAMAGE, action), launch, false, awaken_ready_left > 0.0, eruption_series, contact)

func _suspend_in_eruption(target: Node2D) -> void:
	# 中段把敌人短暂托在可追击的高度，末段才再次向上推。
	if "air_speed" in target and target.airborne and not target.has_super_armor():
		target.air_speed = minf(target.air_speed,65)

func _confirm_rising_target(target: Node2D) -> void:
	if "air_speed" in target and target.air_speed > 0 and not target.has_super_armor():
		_confirm_air_contact(target)

# 第 0 段为砸地。熔岩按累计伤害取整，让低血量目标的 16 次扣血合计也符合上限。
func _awaken_damage_limit(target: Node, tick: int) -> int:
	if not "max_hp" in target: return 2147483647
	var health := int(target.max_hp)
	var boss: bool = target.get("boss") == true
	if tick == 0: return floori(health * (0.12 if boss else 0.28))
	var lava_budget := floori(health * (0.20 if boss else 0.48))
	return floori(float(lava_budget * tick)/AWAKEN_TICKS) - floori(float(lava_budget * (tick-1))/AWAKEN_TICKS)

func _awaken_tick() -> void:
	if awaken_tick_left <= 0:
		return
	awaken_tick_left -= 1
	awaken_tick_clock = AWAKEN_TICK_GAP
	resolving_awaken_tick = true
	Combat.strike_area(get_tree(), awaken_tick_origin, AWAKEN_SLASH_RADIUS,
		elevation, _damage(AWAKEN_TICK_DAMAGE,&"awaken"), 0.0, false, true, 0, Callable(), _awaken_damage_limit.bind(AWAKEN_TICKS - awaken_tick_left))
	resolving_awaken_tick = false
	var tick_no := AWAKEN_TICKS - 1 - awaken_tick_left  # 当前 0 起段号
	# 冲天火柱阵：每 AWAKEN_PILLAR_EVERY 段一根（火柱+烟雾+随机飞天石头），横向散开从基底上生长
	if tick_no % AWAKEN_PILLAR_EVERY != 0:
		return
	var scene := get_tree().current_scene
	if scene != null:
		var pillar_where := awaken_tick_origin + Vector2(
			(randf_range(-70.0, 70.0)) * (1.0 if tick_no % 4 == 0 else 0.35), 0.0)
		AwakenLavaFx.spawn_pillar(scene, pillar_where, facing)

func _confirm_cut(_target: Node2D) -> void:
	cut_connected = true

func _confirm_reverse_cut(target: Node2D) -> void:
	cut_connected = true
	if target.has_method("remember_reverse_cut"): target.remember_reverse_cut()

func _confirm_grip(target: Node2D) -> void:
	if target.has_method("pull_toward") and target.pull_active:
		absorb_target = target
	elif target.has_method("has_super_armor") and target.has_super_armor():
		_repel_grip(target)

func _repel_grip(target: Node2D) -> void:
	grip_resisted = true
	var radius := float(target.get_meta("hit_radius",22))
	var feet: Vector2 = target.global_position+Vector2(target.pull_x,0)
	var face_x := clampf(feet.x-facing*radius,minf(feet.x,global_position.x),maxf(feet.x,global_position.x))
	grip_repelled.emit(Vector2(face_x,feet.y-target.air_elevation-minf(72,float(target.get_meta("hit_height",128))*0.5)))

## 当前 J 普攻的连段序列，由 buff 状态决定。
func _combo() -> Array:
	if buff_left > 0.0 and frenzy_left > 0.0:
		return DUAL_CUTS_SHORT  # 血狂+暴走：双刀前两段循环
	elif buff_left > 0.0:
		return DUAL_CUTS        # 血之狂暴：双刀四段循环
	return CUTS                 # 无 buff / 只暴走：单刀三段（暴走时加速）

func _confirm_air_contact(target: Node2D) -> void:
	if "airborne" in target and target.airborne: air_contact = true

func _confirm_launcher(target: Node2D) -> void:
	cut_connected = true
	if target.is_in_group("fighter_targets") and not target.has_super_armor():
		_confirm_air_contact(target)

func _hammer_down(target: Node2D) -> void:
	if target.has_method("drive_down"): target.drive_down()

func _drive_down(target: Node2D) -> void:
	_confirm_air_contact(target)
	if target.has_method("drive_down"):
		target.drive_down()
		if target.driven_down: landing_grab = LandingGrab.READY

func _weapon_skill() -> StringName:
	if action == &"full_moon": return &"moon_slash"
	if action == &"charge_rise": return &"charge"
	if action == &"backstep_cut" and not cinder_landing: return &"basic"
	return &"basic" if action in X_CUTS or action in [&"dual_short",&"air_cut",&"air_return",&"dash_thrust"] else action

func _damage(base: int, skill: StringName = &"") -> int:
	var multiplier := 1.4 if buff_left > 0.0 else 1.0
	return roundi(base * multiplier * (1.0+Journey.weapon_bonus(skill)/100.0) * Journey.debug_player_damage)

func _swing_shake(strength: float, duration: float) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("shake"):
		scene.shake(strength, duration, facing)

func _slash_colors(skill_key: StringName) -> Dictionary:
	var has_weapon := Journey.weapon_bonus(skill_key) > 0
	var weapon_tint: Color = Journey.Weapons.ITEMS[Journey.equipped_weapon].tint if has_weapon else Color.WHITE
	return SlashFx.resolve_palette(buff_left > 0.0, frenzy_left > 0.0, weapon_tint, has_weapon)

const BLADE_ANCHORS := {
	&"slash_1": [Vector2(58, -34), Vector2(12, 8)],
	&"slash_2": [Vector2(-46, -32), Vector2(-23, -17)],
	&"slash_3": [Vector2(112, -33), Vector2(42, -85)],
	&"cut_1": [Vector2(100, -92), Vector2(12, 51)],
	&"cut_2": [Vector2(115, -36), Vector2(-18, 6)],
	&"cut_3": [Vector2(99, -133), Vector2(-8, -13)],
	&"cut_4": [Vector2(111, -83), Vector2(27, 52)],
	&"dual_1": [Vector2(96, -94), Vector2(-10, 31)],
	&"dual_2": [Vector2(105, -83), Vector2(9, 28)],
	&"dual_3": [Vector2(73, -89), Vector2(4, -32)],
	&"dual_4": [Vector2(108, -36), Vector2(15, 14)],
	&"dual_short": [Vector2(96, -94), Vector2(-8, 22)],
	&"quick_pair": [Vector2(58, -34), Vector2(9, 4)],
	&"rise": [Vector2(112, -33), Vector2(42, -85)],
	&"charge_rise": [Vector2(112, -33), Vector2(42, -85)],
	&"charge_finish": [Vector2(119, -44), Vector2(7, 12)],
	&"slam": [Vector2(108, -25), Vector2(10, 5)],
	&"earth_crush": [Vector2(108, -25), Vector2(10, 5)],
	&"air_cut": [Vector2(47, -32), Vector2(8, 14)],
	&"air_return": [Vector2(46, -23), Vector2(7, 6)],
	&"thrust": [Vector2(114, -77), Vector2(8, 0)],
	&"dash_thrust": [Vector2(114, -77), Vector2(8, 0)],
	&"blood_sword": [Vector2(72, -76), Vector2(54, 0)],
	&"soul_grasp": [Vector2(73, -89), Vector2(6, -40)],
	&"scoop": [Vector2(105, -20), Vector2.ZERO],
	&"overhead": [Vector2(116, -104), Vector2.ZERO],
	&"charge": [Vector2(76, -92), Vector2(12, -24)],
	&"backstep_cut": [Vector2(46, -23), Vector2(7, 6)],
	&"reverse_cut": [Vector2(115, -36), Vector2(-18, 6)],
	&"cross": [Vector2(-54, -37), Vector2(-10, -7)],
	&"moon_slash": [Vector2(100, -92), Vector2(12, 51)],
	&"full_moon": [Vector2(112, -33), Vector2(42, -85)],
	&"draw_slash": [Vector2(52.0, -38.0), Vector2(14.0, 0.0)],
}

# The blade can enter the visible sweep one pose before or after damage is resolved.
const SWING_FRAMES := {
	&"slash_2": {2: 1}, &"slash_3": {3: 2},
	&"dual_2": {2: 1}, &"dual_3": {2: 3}, &"dual_4": {2: 3},
	&"air_return": {1: 0}, &"backstep_cut": {1: 0},
	&"soul_grasp": {11: 9},
}
static func swing_frame(pose: StringName, contact: int) -> int:
	var cues: Dictionary = SWING_FRAMES.get(pose, {})
	return cues.get(contact, contact)

const BLADE_CONTACTS := {
	&"quick_pair": {8: Vector2(-62,-32)},
	&"dual_short": {10: Vector2(81,-28)},
	&"cross": {8: Vector2(14,-162), 13: Vector2(133,-126)},
	&"blood_sword": {12: Vector2(139,-69), 13: Vector2(139,-69)},
}

const BLADE_TUNING := {
	&"slash_1": {"scale": 0.59, "rot": -8.0, "life": 0.108},
	&"slash_2": {"scale": 0.59, "rot": -24.0, "life": 0.116},
	&"slash_3": {"scale": 0.72, "rot": 12.0, "life": 0.158},
	&"cut_1": {"scale": 0.79, "rot": 6.0, "life": 0.138},
	&"cut_2": {"scale": 0.69, "rot": 8.0, "life": 0.124},
	&"cut_3": {"scale": 0.68, "rot": -26.0, "life": 0.114},
	&"cut_4": {"scale": 0.78, "rot": 6.0, "life": 0.153},
	&"dual_1": {"scale": 0.67, "rot": -6.0, "life": 0.134},
	&"dual_2": {"scale": 0.65, "rot": 12.0, "life": 0.13},
	&"dual_3": {"scale": 0.7, "rot": -17.0, "life": 0.142},
	&"dual_4": {"scale": 0.72, "rot": 3.0, "life": 0.136},
	&"dual_short": {"scale": 0.69, "rot": 0.0, "life": 0.129},
	&"quick_pair": {"scale": 0.6, "rot": -5.0, "life": 0.105},
	&"rise": {"scale": 0.76, "rot": 12.0, "life": 0.158},
	&"charge_rise": {"scale": 0.9, "rot": 12.0, "life": 0.158},
	&"charge_finish": {"scale": 0.8, "rot": 4.0, "life": 0.14},
	&"slam": {"scale": 0.74, "rot": 6.0, "life": 0.135},
	&"earth_crush": {"scale": 0.74, "rot": 6.0, "life": 0.135},
	&"air_cut": {"scale": 0.66, "rot": 30.0, "life": 0.115},
	&"air_return": {"scale": 0.63, "rot": 22.0, "life": 0.106},
	&"thrust": {"scale": 0.65, "rot": 0.0, "life": 0.146},
	&"dash_thrust": {"scale": 0.72, "rot": 0.0, "life": 0.146},
	&"blood_sword": {"scale": 0.76, "rot": 0.0, "life": 0.155},
	&"soul_grasp": {"scale": 0.38, "rot": -17.0, "life": 0.138},
	&"charge": {"scale": 0.67, "rot": -12.0, "life": 0.12},
	&"backstep_cut": {"scale": 0.61, "rot": 18.0, "life": 0.112},
	&"reverse_cut": {"scale": 0.67, "rot": 5.0, "life": 0.121},
	&"cross": {"scale": 0.57, "rot": -5.0, "life": 0.121},
	&"moon_slash": {"scale": 0.71, "rot": 6.0, "life": 0.135},
	&"full_moon": {"scale": 0.72, "rot": 12.0, "life": 0.158},
	&"draw_slash": {"scale": 1.12, "rot": -4.0},
}

func _blade_offset(pose: StringName, contact: int, fallback: Vector2) -> Vector2:
	var stroke: Dictionary = BLADE_CONTACTS.get(pose, {})
	return stroke.get(contact, fallback)

func _blade_contact_world(contact: int) -> Vector2:
	var pose := &"cut_2" if action == &"moon_slash" and contact >= MOON_RETURN_FRAME else action
	if not BLADE_ANCHORS.has(pose): return Vector2.INF
	var anchor: Array = BLADE_ANCHORS[pose]
	var point := _blade_offset(pose, contact, anchor[0])
	var cfg: Dictionary = Journey.debug_slash_overrides.get(action, {})
	point += Vector2(cfg.get("offset", anchor[0])) - Vector2(anchor[0])
	if swing_frame(action, contact) < contact:
		point += Vector2(cfg.get("drift", anchor[1]))
	return sprite.to_global(Vector2(point.x * facing, point.y))

func _spawn_slash(contact_frame := -1) -> void:
	var pose: StringName = TRIPLE_POSES[rush_cut_stage] if action == &"triple_cut" else action
	if pose in [&"overhead",&"scoop"]:
		AwakenSlashFx.spawn_slash(sprite, facing, pose == &"scoop")
		return
	var anchor: Array = BLADE_ANCHORS.get(pose, [Vector2(68.0, -66.0), Vector2(10.0, 6.0)])
	var tune: Dictionary = BLADE_TUNING.get(pose, {})
	var raw_offset := _blade_offset(pose, contact_frame, anchor[0])
	var raw_drift: Vector2 = anchor[1]
	var colors := _slash_colors(_weapon_skill())
	var reach := 128.0
	for hit: Array in HITS.get(action, []):
		if contact_frame < 0 or hit[0] == contact_frame:
			reach = float(hit[1]) * 0.88
			break
	var style_override := -1
	var scale_mul: float = float(tune.get("scale", 1.0))
	var rot_deg: float = float(tune.get("rot", 0.0))
	var life_override := float(tune.get("life", -1.0))
	var slash_alpha := 1.0
	var slash_tint := Color.WHITE
	var slash_mix := 0.0
	var px_override: Dictionary = {}
	if Journey.debug_slash_overrides.has(pose):
		var cfg: Dictionary = Journey.debug_slash_overrides[pose]
		raw_offset += Vector2(cfg.get("offset",anchor[0]))-Vector2(anchor[0])
		raw_drift = cfg.get("drift", raw_drift)
		reach = float(cfg.get("reach", reach))
		style_override = int(cfg.get("style", -1))
		scale_mul = float(cfg.get("scale", scale_mul))
		rot_deg = float(cfg.get("rot_deg", rot_deg))
		life_override = float(cfg.get("life", life_override))
		slash_alpha = float(cfg.get("alpha", 1.0))
		slash_tint = cfg.get("tint", Color.WHITE)
		slash_mix = float(cfg.get("tint_mix", 0.0))
		px_override = cfg
	var where := Vector2(raw_offset.x * float(facing), raw_offset.y)
	var drift := Vector2(raw_drift.x * float(facing), raw_drift.y)
	var fx := SlashFx.spawn(sprite, pose, where, facing, colors, reach, style_override, true, drift, scale_mul, rot_deg, life_override, px_override)
	if fx and frenzy_left > 0.0 and (action in X_CUTS or action == &"dash_thrust"):
		fx.set_playback_rate(FRENZY_FPS_SCALE)
	elif fx and buff_left > 0.0 and (action in X_CUTS or action == &"dash_thrust"):
		fx.set_playback_rate(BUFF_SPEED_SCALE)
	if fx != null and (not is_equal_approx(slash_alpha, 1.0) or slash_mix > 0.0):
		var mul := Color.WHITE.lerp(slash_tint, slash_mix)
		fx.modulate = Color(mul.r, mul.g, mul.b, clampf(slash_alpha, 0.05, 1.0))

func _moon_arc(frame: int) -> void:
	var full := action == &"full_moon"
	var returning := not full and frame >= MOON_RETURN_FRAME
	var arc := _blade_arc(Vector2(facing*(72 if full else 58),-73),facing,1.5 if full else 2.1)
	arc.scale = Vector2(0.83,0.78) if full else Vector2(0.62,0.48)
	arc.rotation = facing*deg_to_rad(-31 if returning else (6 if full else 38))
	var moon_colors := {"core": Color("#edfbff"), "edge": Color("#75d4ff"), "wake": Color("#2a5f9e"), "preset": "ice"}
	var moon_pose: StringName = &"full_moon" if full else (&"cut_2" if returning else &"moon_slash")
	var moon_anchor: Array = BLADE_ANCHORS.get(moon_pose, [Vector2(56.0, -48.0), Vector2(10.0, 4.0)])
	var moon_tune: Dictionary = BLADE_TUNING.get(moon_pose, {})
	var moon_off: Vector2 = moon_anchor[0]
	var moon_drift: Vector2 = moon_anchor[1]
	SlashFx.spawn(sprite, moon_pose,
		Vector2(moon_off.x * float(facing), moon_off.y),
		facing, moon_colors, 148.0 if full else 120.0,
		-1, true, Vector2(moon_drift.x * float(facing), moon_drift.y),
		float(moon_tune.get("scale", 1.0)), float(moon_tune.get("rot", 0.0)), float(moon_tune.get("life", -1.0)))

func _blade_arc(offset: Vector2, side: int, speed: float, palette: Shader = preload("res://effects/moon_arc.gdshader")) -> AnimatedSprite2D:
	var arc := AnimatedSprite2D.new()
	arc.sprite_frames = CrossSlashFx.FINISH_ARC_FRAMES
	arc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arc.position = position+offset
	arc.flip_h = side < 0
	arc.z_index = 15
	var ink := ShaderMaterial.new()
	ink.shader = palette
	arc.material = ink
	get_parent().add_child(arc)
	arc.animation_finished.connect(arc.queue_free)
	PixelFX.play_clip(arc,&"finish_arc",speed)
	return arc

func _spawn_cancel_flash(next_skill: StringName) -> void:
	if not is_inside_tree():
		return
	skill_cancelled.emit(next_skill)
	_pose_echo(Vector2.ZERO, Color("#5be3ffa8"))
	if get_parent() != null:
		FlashFx.spawn(get_parent(), 5, global_position + Vector2(0.0, -48.0), facing, 0.85, 0.12, Color("#8bf0ff"))

func _start(next: StringName) -> void:
	if action == next:
		return
	var is_skill_cancel := (action in X_CUTS or action in [&"thrust",&"backstep_cut",&"reverse_cut",&"scoop",&"rise",&"full_moon",&"charge_rise",&"soul_grasp",&"draw_slash",&"ghost_flash"]) and next not in [&"idle",&"run",&"walk",&"hurt",&"down",&"defeat"] and next not in X_CUTS
	if is_skill_cancel:
		_spawn_cancel_flash(next)
	backstep_counter = BackstepCounter.NONE
	grip_resisted = false
	if action == &"triple_cut" and pending in [&"soul_hand",&"wave_grab"] and next != pending:
		pending = &""
		pending_side = 0
	if action == &"eruption":
		eruption_tick_left = 0
	if action == &"backstep_cut":
		cinder_landing = false
	if action == &"quick_pair" and pending == &"ghost_flash" and next != pending:
		pending = &""
		pending_side = 0
	landing_grab = LandingGrab.NONE
	if not (action == &"hurt" and next == &"idle"):
		reverse_window = 0
	if next == &"charge": shoulder_blocked = false
	if next == &"moon_slash": queued_cut_direction = Vector2.ZERO
	if next == &"awaken2":
		# 二觉特效：一二阶段合并 24 帧挂 Player（帧12 本体隐藏时不受连累），一次性随动作自毁
		_awaken2_body_hidden = false
		_awaken2_stage345_spawned = false
		_awaken2_burst_shaken = false
		_awaken2_pounce_shaken = false
		_awaken2_finale_spawned = false
		_awaken2_hit_done = false
		_awaken2_pounce_origin_x = global_position.x
		RivenSphereAllInOneFx.spawn(self, facing, Journey.debug_awaken2_speed)
		if ha_enabled:
			# 释放台词：奶蛙大小声（一次性 2D 音源，播完自毁，不随动作中断）
			var voice := AudioStreamPlayer2D.new()
			voice.stream = AWAKEN2_VOICE
			add_child(voice)
			voice.play()
			voice.finished.connect(voice.queue_free)
		# 全程节拍①：起手小震（聚雾聚球前摇）
		var sc := get_tree().current_scene
		if sc != null and sc.has_method("shake"):
			sc.shake(AWAKEN2_SHAKE_CAST.x, AWAKEN2_SHAKE_CAST.y)
	if next == &"thrust":
		riposte_stop_x = global_position.x
		if is_instance_valid(riposte_foe):
			var gap := (riposte_foe.global_position.x-global_position.x)*facing
			riposte_stop_x += facing*clampf(gap-34,0,24)
	riposte_left = 0.0
	riposte_foe = null
	using_command = pending_side != 0 and next == pending
	if using_command: facing = pending_side
	if next == &"wave_grab":
		var throw_input := Input.get_axis("move_left","move_right")
		wave_throw_side = facing if is_zero_approx(throw_input) else int(signf(throw_input))
	if next not in GROUND: command_steps.clear()
	if action == &"rebound": queue_redraw()
	if action == &"wave_grab": _release_wave()
	if action == &"cross" and is_instance_valid(cross_trail):
		cross_trail.hide()
		cross_trail.queue_free()
		cross_trail = null
	if action == &"cross": command_steps.clear()
	if action == &"ghost_slash":
		if is_instance_valid(ghost_blade):
			ghost_blade.queue_free()
			ghost_blade = null
		_clear_ghost_cut_fx()
	if next not in GROUND: rebound_exit_left = 0.0
	rebound_requested = false
	if action == &"soul_grasp" and next != &"soul_grasp":
		if pending == &"wave_grab" and next != pending:
			pending = &""
			pending_side = 0
		# 离开噬魂封魔斩（被打断/自然结束）：视觉容器与蓄力状态一并回收
		soul_grasp_absorb_left = 0.0
		if soul_grasp_fx != null:
			soul_grasp_fx.abort()
			soul_grasp_fx = null
		_release_soul_grasp_pull()
	if action == &"soul_hand" and next != &"soul_hand":
		# 离开噬魂之手（被打断/自然结束）：视觉容器与蓄力状态一并回收，吸住的目标放开
		soul_hand_absorb_left = 0.0
		blood_charges = 0
		if soul_hand_fx != null:
			soul_hand_fx.abort()
			soul_hand_fx = null
		if absorb_target != null and is_instance_valid(absorb_target) and absorb_target.has_method("release_pull"):
			absorb_target.release_pull()
		absorb_target = null
	if action == &"earth_crush" and next != &"earth_crush":
		# 离开崩山裂地斩：武器特效层隐藏（须在 action=next 赋值前判断旧动作）
		_set_crush_fx(&"")
	if _awaken2_body_hidden and next != &"awaken2":
		# 离开二觉（被打断/自然结束）：恢复被隐藏的本体（防隐形蛙保险，2026-11-24 口径沿用）
		_awaken2_body_hidden = false
		sprite.visible = true
	if action == &"awaken2" and next == &"defeat":
		for child in get_children():
			if child is RivenSphereAllInOneFx or child is RivenStage345Fx:
				child.queue_free()
	if action == &"draw_slash" and next != &"draw_slash":
		# 离开拔刀斩（被打断/自然结束）：身上聚气特效一并回收
		_clear_draw_charge_fx()
	action = next
	guard_push = 0.0
	throw_released = false
	thrown_target = null
	if next == &"draw_slash":
		draw_release_at = -1.0
		draw_charge_power = 0.0
	if next == &"ghost_slash":
		ghost_release_at = -1.0
		ghost_blade = AnimatedSprite2D.new()
		ghost_blade.sprite_frames = SoulGraspFx.SWIRL_FRAMES
		var palette := ShaderMaterial.new()
		palette.shader = GhostPalette
		ghost_blade.material = palette
		ghost_blade.z_index = 15
		ghost_blade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.add_child(ghost_blade)
		PixelFX.play_clip(ghost_blade,&"swirl")
	if next == &"silver_fall":
		silver_radius = Vector2(51,21).lerp(Vector2(108,43),clampf(elevation/88,0,1))
		silver_pierced = false
		silver_recovery = 0
		silver_start_x = global_position.x
		silver_start_elevation = maxf(elevation, 1.0)
		lift_speed = -SILVER_FALL_INIT  # 起手即下坠，不用等前摇
	if next == &"triple_cut":
		rush_cut_stage = 0
		rush_cut_depth = signf(Input.get_axis("move_up","move_down"))
		queued_cut_direction = Vector2.ZERO
	if next != &"air_return": downward_return = false
	if next not in [&"idle",&"run",&"walk",&"jump",&"air_cut",&"air_return"]:
		_reset_taps()
	if dungeon_cooldowns and not Journey.debug_no_cooldown and SKILL_COOLDOWNS.has(next):
		cooldowns[next] = SKILL_COOLDOWNS[next]
	elapsed = 0.0
	last_frame = -1
	chain_queued = false
	cut_connected = false
	air_contact = false
	guard_flash = 0.0
	parry_left = 0.0
	blood_sword_hit_done = false
	if next in [&"slam", &"earth_crush"]:
		slam_launched = false
		slam_land_hold = 0.0
		action_held_time = 0.0
	if next == &"draw_slash":
		_spawn_draw_charge_fx()  # elapsed 已归零后再建特效，保证首帧对齐
	_render_pose(0)
	action_changed.emit(action)

## 银光落刃空中段：直接指定 air_cut 动画与 F104 帧，不走 slam 映射。
func _render_silver_pose(index: int) -> void:
	sprite.animation = &"air_cut"
	sprite.frame = index
	_sync_outline()

## 银光落刃前冲：按下落进度推进，落地那帧恰好走满一个奶蛙宽度。
## 用 velocity 而非直接改 position，保留 move_and_slide 的墙体碰撞。
func _apply_silver_advance(delta: float) -> void:
	var progress := 1.0 - clampf(elevation / maxf(silver_start_elevation, 1.0), 0.0, 1.0)
	var target_x := silver_start_x + float(facing) * SILVER_ADVANCE * progress
	velocity.x = (target_x - global_position.x) / maxf(delta, 0.0001)

func _render_pose(index: int) -> void:
	match action:
		&"ghost_flash": sprite.animation = &"thrust" if index >= 2 else &"guard"
		&"dash_thrust": sprite.animation = &"thrust"
		&"reverse_cut": sprite.animation = &"cut_2"
		&"draw_slash":
			sprite.animation = &"quick_pair"
			index = DRAW_POSE_BASE + clampi(index,0,DRAW_POSE_COUNT-1)
		&"moon_slash":
			sprite.animation = &"cut_1" if index < MOON_RETURN_FRAME else &"cut_2"
			if index >= MOON_RETURN_FRAME: index -= MOON_RETURN_FRAME
		&"full_moon": sprite.animation = &"rise"
		&"earth_wave": sprite.animation = &"overhead"
		&"charge_rise": sprite.animation = &"rise"
		&"charge_finish": sprite.animation = &"overhead"
		&"ghost_slash": sprite.animation = &"ghost_slash"
		&"backstep_cut": sprite.animation = &"air_return"
		&"silver_fall": sprite.animation = &"slam"
		&"awaken2": sprite.animation = &"frenzy"  # 二觉：本体复用暴走 buff 动画（F156-167）
		&"triple_cut": sprite.animation = TRIPLE_POSES[rush_cut_stage]
		&"wave_grab": sprite.animation = &"scoop"
		&"rebound", &"pickup": sprite.animation = &"crouch"
		&"dodge": sprite.animation = &"jump"
		_: sprite.animation = action
	sprite.frame = index
	_sync_outline()

func _update_art() -> void:
	sprite.position = Vector2(0,-roundf(elevation))
	if action == &"dodge":
		sprite.position += DODGE_POSE_OFFSETS[sprite.frame] * Vector2(facing,1) * sprite.scale
	sprite.flip_h = facing < 0
	if _awaken_blade != null:
		# F136 is the first pose with the drawn sword in hand.
		_awaken_blade.visible = action != &"awaken_slash" or sprite.frame < 3
		_awaken_blade.set_facing(facing)  # 挂刀期间走动转身：刀跟着换边并镜像
	_sync_outline()
	shadow.scale = Vector2.ONE * (1.0 - minf(elevation / 370.0, 0.36))
	# 血之狂暴视觉：红染强度 + 飘血显隐随 buff 实时开关，保留旧光环的呼吸感
	var fury_on := buff_left > 0.0 and action != &"defeat"
	_tint_mat.set_shader_parameter("strength", FURY_TINT_STRENGTH if fury_on else 0.0)
	_fury_fx.visible = fury_on
	_fury_fx.modulate.a = 0.85 + 0.15 * sin(buff_left * 8.0)
	# 飘血帧框底缘对齐脚底：DNF 图集帧带 margin 虚框（get_size 含 padding，
	# 且 margin.position 会平移可见内容），可见脚底（节点本地）=
	#   offset.y + margin.pos.y + region.h - get_size().h/2
	# 飘血自身无 margin 居中绘制，帧框底缘 = 自身 y + 显示半高，令其贴住脚底线。
	# 各动作帧的 region/margin 不同，所以每帧重算而不是写死常量。
	if fury_on:
		var atlas := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture
		var feet_y: float = 0.0
		if atlas != null:
			feet_y = sprite.offset.y + atlas.margin.position.y + atlas.region.size.y - atlas.get_size().y * 0.5
		else:
			feet_y = sprite.offset.y + sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size().y * 0.5
		_fury_fx.position.y = feet_y - BloodFuryFx.DISPLAY_HALF_HEIGHT

func is_guarding_from(from_x: float) -> bool:
	return action == &"guard" and (from_x-global_position.x)*facing >= 0

func can_riposte() -> bool:
	if riposte_left <= 0 or not is_instance_valid(riposte_foe) or riposte_foe.is_queued_for_deletion(): return false
	return riposte_foe.is_in_group("fighter_targets") and riposte_foe.opening_left > 0 and is_guarding_from(riposte_foe.global_position.x)

func try_timed_guard(from_x: float, attacker: Node2D = null) -> bool:
	if parry_left <= 0 or not is_guarding_from(from_x):
		return false
	parry_left = 0.0
	guard_flash = GUARD_FLASH_TIME
	if attacker != null:
		riposte_foe = attacker
		riposte_left = RIPOSTE_WINDOW
	return true

## 返回本次命中是否造成伤害。霸体只抵抗硬直和击退。
func take_hit(from_x: float, knock_down := false, on_block := Callable(), blockable := true, melee := false, ground_quake := false) -> bool:
	if Journey.debug_god_mode or action == &"awaken2": return false
	if not ground_quake and action == &"dodge" and elapsed < DODGE_INVULNERABLE: return false
	if not ground_quake and has_grab_protection(): return false
	if action == &"rebound" or rebound_exit_left > 0:
		if not rebound_notified:
			rebound_notified = true
			rebound_evaded.emit()
		return false
	if action in [&"hurt", &"down", &"defeat"]:
		return false
	var incoming := signf(from_x - global_position.x)
	if blockable and is_guarding_from(from_x):
		if knock_down: guard_push = -facing * 175.0
		var contact_at := global_position + Vector2(facing*30,-58)
		FlashFx.spawn(get_parent(),5,contact_at,facing,1.3 if knock_down else 0.8,0.12,Color("#ffe4ad"))
		defended.emit()
		if on_block.is_valid(): on_block.call()
		guard_flash = GUARD_FLASH_TIME  # 成功格挡：闪一次第2帧
		return false
	if _has_armor():
		armored.emit()
		return true
	var can_reverse := melee and not knock_down and elevation == 0 and (from_x-global_position.x)*facing < -8 and cooldown_left(&"reverse_cut") <= 0
	pending = &""
	lift_speed = minf(0.0,lift_speed) if elevation > 0.0 else 0.0
	recoil = -incoming * (185.0 if knock_down else 110.0)
	_start(&"down" if knock_down else &"hurt")
	if can_reverse:
		reverse_side = int(incoming)
		reverse_window = 0.32
		FlashFx.spawn(self,5,global_position+Vector2(reverse_side*28,-65),reverse_side,1.25,0.23,Color("#a3e7ff"))
	_update_art()
	return true

func fall_in_battle(source_x: float, initial_height: float) -> void:
	pending = &""
	pending_side = 0
	pending_turn_side = 0
	buffer_left = 0.0
	awaken_tick_left = 0
	eruption_tick_left = 0
	awaken_auto_pending = false
	awaken_ready_left = 0
	Journey.clear_carried_buffs()
	if is_instance_valid(_awaken_blade):
		_awaken_blade.queue_free()
		_awaken_blade = null
	sprinting = false
	$RunDust.emitting = false
	if not is_equal_approx(source_x,global_position.x):
		facing = 1 if source_x > global_position.x else -1
	velocity = Vector2.ZERO
	recoil = -facing * 126.0
	elevation = initial_height
	lift_speed = 238.0
	defeat_landing_time = -1.0
	_start(&"defeat")
	_update_art()

func _defeat_motion(delta: float) -> void:
	if last_frame == 4:
		var settled_at := defeat_landing_time + 0.54
		if elapsed < settled_at:
			elapsed += delta
			if elapsed >= settled_at: defeat_settled.emit()
		return
	elapsed += delta
	var frame: int
	if defeat_landing_time < 0:
		lift_speed -= gravity * 0.80 * delta
		elevation = maxf(0,elevation+lift_speed*delta)
		frame = 0 if elapsed < 0.10 else (1 if lift_speed>0 else 2)
		if elevation <= 0 and lift_speed < 0:
			defeat_landing_time = elapsed
			lift_speed = 0.0
			frame = 3
	else:
		frame = 4 if elapsed-defeat_landing_time >= 0.24 else 3
	velocity = Vector2(recoil,0)
	move_and_slide()
	if limit_movement: position = position.clamp(floor_bounds.position,floor_bounds.end)
	recoil = move_toward(recoil,0.0,(550.0 if frame>=3 else 145.0)*delta)
	if frame == 3 and last_frame < 3: defeat_landed.emit(global_position)
	last_frame = frame
	_render_pose(frame)
	_update_art()
	if elevation != reported_elevation:
		reported_elevation = elevation
		elevation_changed.emit(elevation)
	if frame == 4:
		velocity = Vector2.ZERO

func rise_after_revive() -> void:
	cooldowns.clear()
	reverse_window = 0.0
	pending = &""
	buffer_left = 0.0
	recoil = 0.0
	velocity = Vector2.ZERO
	_start(&"idle")
	_update_art()

func _draw() -> void:
	if action != &"rebound": return
	var left := clampf(1-elapsed/REBOUND_MAX,0,1)
	draw_set_transform(Vector2(0,-2),0,Vector2(1,0.35))
	draw_circle(Vector2.ZERO,37,Color("#88cfda28"))
	draw_arc(Vector2.ZERO,37,0,TAU,52,Color("#284355"),4,true)
	draw_arc(Vector2.ZERO,37,-PI/2,-PI/2+TAU*left,52,Color("#c5f4ec"),4,true)
