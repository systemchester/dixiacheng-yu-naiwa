extends Node2D

const Combat := preload("res://actors/combat.gd")
const CombatHitSpark := preload("res://effects/hit_spark.gd")

const BleedTintShader = preload("res://effects/blood_fury_tint.gdshader")
const LAUNCH_SPEED := 430.0
const JUGGLE_SPEED := 250.0
const AIR_GRAVITY := 1400.0
const AIR_BOUNCE_MIN_SPEED := -265.0
const AIR_BOUNCE_RETENTION := 0.34
const ATTACK_INTERVAL := 5.0   # 自动攻击周期（秒）
const TELEGRAPH_TIME := 0.48   # 从预警开始到挥击的时间（秒）
const HIT_GRACE := 1.0         # 受击后多久内视为「正在遭受攻击」，期间不出手
# 出血：所有技能命中均附带（receive_hit 默认 bleed=true）。持续 3 秒，每 1 秒掉一次血。
const BLEED_DURATION := 3.0
const BLEED_TICK := 1.0
const BLEED_JUMPS := 3    # 一轮总跳数（含首次立即跳）；clock 有累积漂移，用计数器硬控
const BLEED_DAMAGE := 3
const BLEED_TINT_STRENGTH := 0.55  # 出血期间红染强度（复用血之狂暴红染 shader）

signal struck(damage: int)
signal driven_landing(at: Vector2)
var driven_down := false
var driven_height := 0.0
signal opening_exploited
const OPENING_BONUS := 35
const PARRY_OPENING := 0.90
var opening_left := 0.0
signal technique_hit(flags: int)
var strike_flags := 0
signal counter_swing(heavy: bool)
signal bleed_tick(damage: int)  # 出血每跳：main 据此飘红字（不发 struck，避免顿帧×5）

@onready var art: Sprite2D = $Body
@onready var shadow: Polygon2D = $Shadow
var wobble := 0.0
var flash := 0.0
var attack_rate := 1.0
var telegraph := 0.0
var next_heavy := false
var sway_dir := 1
var air_elevation := 0.0
var air_speed := 0.0
var airborne := false
var pull_x := 0.0             # 噬魂吸取：相对原位的横向偏移
var pull_target_x := 0.0      # 吸取目标偏移
var pull_active := false
var bleeding_at_grip := false
var pull_lane := INF
const VORTEX_LANE_SPEED := 155.0
var spit_speed := 0.0         # 喷出：横向击飞速度
var attack_clock: float = ATTACK_INTERVAL  # 距下次自动攻击的倒计时
var hit_grace: float = 0.0    # >0 表示刚挨过打，本轮自动攻击跳过
var attack_sway_enabled := true
var training_armor := false
var shake_amp: float = 0.0    # 预警摇晃幅度，由 Tween 平滑驱动（不直接摇 rotation，避免和受击 wobble 打架）
var hit_jolt: float = 0.0     # 受击高频微震位移，霸体单位受击同样有瞬时物理震颤
var _telegraph_tween: Tween = null
var bleed_left: float = 0.0   # 出血剩余时长；>0 期间红染常驻
var bleed_clock: float = 0.0  # 距下次出血跳伤的倒计时
var _bleed_jumps: int = 0     # 剩余跳数（硬上限防 clock 漂移多跳）
var _bleed_mat: ShaderMaterial = null  # 出血红染材质（挂 Body）
var _hit_squash := Vector2.ONE
var _base_art_scale := Vector2.ONE
var _air_bounced := false

func _ready() -> void:
	_base_art_scale = art.scale
	# 出血红染：strength=0 时与原图完全一致，出血结束即无痕还原
	_bleed_mat = ShaderMaterial.new()
	_bleed_mat.shader = BleedTintShader
	_bleed_mat.set_shader_parameter("strength", 0.0)
	art.material = _bleed_mat

func _sync_hit_squash() -> void:
	art.scale = _base_art_scale * _hit_squash

func weapon_technique(_source_x: float) -> int:
	var flags: int = Combat.Technique.COUNTER if telegraph > 0.0 else 0
	if airborne and air_elevation >= 12: flags |= Combat.Technique.AERIAL
	return flags

var _blade_center := Vector2.INF
var _bleed_local := Vector2.INF

func receive_blade_contact(damage: int, direction: int, launch: float, source_x: float, grip: bool, point: Vector2) -> bool:
	var previous := _blade_center
	_blade_center = point
	var landed := receive_weapon_hit(damage, direction, launch, source_x, grip)
	_blade_center = previous
	return landed

func receive_weapon_hit(damage: int, direction: int, launch: float, source_x: float, grip := false) -> bool:
	# receive_hit cancels the wind-up, so read the defender's pose before applying damage.
	var flags := weapon_technique(source_x)
	var bonus := Combat.technique_bonus(flags)
	# 锁定破绽和破招加成后再扣血，首领破绽会在伤害结算时关闭。
	if grip and not has_super_armor():
		bleeding_at_grip = bleed_left > 0.0
		pull_toward(pull_x)
	strike_flags = flags
	receive_hit(roundi(damage * (100 + bonus)/100.0),direction,launch)
	if grip and pull_active and not is_in_group("fighter_targets"):
		release_pull()
	strike_flags = 0
	if flags != 0:
		technique_hit.emit(flags)
	return true

func has_super_armor() -> bool:
	return training_armor and opening_left <= 0 and not airborne and not pull_active

func receive_hit(damage: int, direction: int, launch: float = 0.0, bleed: bool = true) -> void:
	var armored := has_super_armor()
	var critical := opening_left > 0 or strike_flags != 0
	if opening_left > 0 and damage > 0:
		damage = roundi(damage * (100 + OPENING_BONUS) / 100.0)
		opening_left = 0
		opening_exploited.emit()
	sway_dir = direction
	flash = 0.095
	hit_jolt = 0.85 if armored else 1.0
	_hit_squash = Vector2(0.94, 1.07) if armored else (Vector2(0.80, 1.22) if (launch > 0.0 or critical) else Vector2(0.88, 1.13))
	if not armored:
		_stagger(launch)
	var contact := _impact_point(direction)
	if bleed:
		_bleed_local = art.to_local(contact) if _blade_center.is_finite() else Vector2.INF
		apply_bleed()
	_spawn_impact(direction, critical, airborne, contact)
	struck.emit(damage)

func _stagger(launch: float) -> void:
	wobble = 1.0
	hit_grace = HIT_GRACE
	_cancel_telegraph()
	if launch > 0.0:
		# 挑空命中：launch 为强度（1.0=上挑整挑，0.6=普攻第三段小浮空），按比例给初速度
		if not airborne:
			_air_bounced = false
		airborne = true
		air_speed = maxf(air_speed, LAUNCH_SPEED * launch)
		air_elevation = maxf(air_elevation, 1.0)
	elif airborne:
		# 空中受击：刷新滞空，让木桩被继续击打在空中
		air_speed = maxf(air_speed, JUGGLE_SPEED)

func _impact_point(direction: int) -> Vector2:
	var height := float(get_meta("hit_height", 138.0))
	var radius := float(get_meta("hit_radius", 22.0))
	var feet := global_position + Vector2(pull_x, -air_elevation)
	var center := feet + Vector2(-direction * radius * 0.62, -height * 0.48)
	if _blade_center.is_finite():
		center = _blade_center.clamp(feet + Vector2(-radius * 0.82, -height * 0.90),
			feet + Vector2(radius * 0.82, -height * 0.12))
	return center

func _spawn_impact(direction: int, critical: bool, midair: bool, center: Vector2) -> void:
	var fx_parent: Node = get_tree().current_scene
	if fx_parent == null:
		fx_parent = get_parent().get_parent() if get_parent() else get_parent()
	if fx_parent == null:
		return
	# Short core at contact, followed by a smaller spray in the direction of travel.
	var core := FlashFx.spawn(fx_parent, 6 if critical else 5, center, direction,
		1.18 if critical else 0.78, 0.105, Color("#fff0c9"))
	core.rotation = deg_to_rad(-12.0 * direction if midair else 0.0)
	var sparks := FlashFx.spawn(fx_parent, 6, center + Vector2(direction * 4.0, 0.0),
		direction, 0.66 if critical else 0.52, 0.125, Color("#ffbc74"))
	sparks.modulate.a *= 0.68
	var crescent := CombatHitSpark.new()
	crescent.setup(center, CombatHitSpark.Kind.HEAVY if critical else CombatHitSpark.Kind.SLASH, direction,
		Color("#ffc247") if critical else Color("#ff6f38"))
	fx_parent.add_child(crescent)

## 出血：首次施加立即跳一次血，之后每 BLEED_TICK 秒再跳，共 3 跳；
## 活动中再次命中只刷新时长（不立即跳、不叠加第二层，避免跳伤叠加失控）。
func apply_bleed() -> void:
	var was_active := bleed_left > 0.0
	bleed_left = BLEED_DURATION
	bleed_clock = BLEED_TICK
	# 首次施加的立即跳消耗 1 个跳数名额；活动中刷新则满名额续 4 跳
	_bleed_jumps = BLEED_JUMPS if was_active else BLEED_JUMPS - 1
	if not was_active:
		_bleed_hit()

func _bleed_hit() -> void:
	bleed_tick.emit(BLEED_DAMAGE)
	BleedFx.spawn(art, float(get_meta("hit_height", 138.0)), sway_dir, _bleed_local)
	if not has_super_armor(): wobble = maxf(wobble, 0.4)  # 轻微一颤，不抢受击 wobble 的表现

## 噬魂吸取：把木桩美术体平滑拉到相对原位 pull_x 的位置（判定根点不动）。
func pull_toward(offset_x: float) -> void:
	driven_down = false
	pull_active = true
	pull_target_x = offset_x
	pull_lane = INF

func hold_pull_position() -> void:
	pull_target_x = pull_x
	pull_lane = INF

func release_pull() -> void:
	pull_active = false
	pull_lane = INF

func _advance_pull(delta: float) -> void:
	pull_x = move_toward(pull_x, pull_target_x, 260.0 * delta)
	if is_finite(pull_lane):
		global_position.y = move_toward(global_position.y, pull_lane, VORTEX_LANE_SPEED * delta)

func drive_down() -> void:
	if not airborne or air_elevation < 12 or pull_active: return
	driven_down = true
	driven_height = air_elevation
	air_speed = minf(air_speed,-560)

## 噬魂喷出：横向击飞 + 挑飞。
func spit_out(direction: int, downward := false) -> void:
	pull_active = false
	spit_speed = direction * 420.0
	airborne = true
	air_speed = -180.0 if downward else maxf(air_speed, JUGGLE_SPEED)
	air_elevation = maxf(air_elevation, 1.0)

## 进入攻击预警，倒计时结束时发出 counter_swing。
## 预警期间被击中会作废本轮（见 _cancel_telegraph）。
func windup_time() -> float:
	return TELEGRAPH_TIME

func counter() -> void:
	if telegraph > 0.0 or opening_left > 0:
		return
	telegraph = windup_time()
	if attack_sway_enabled:
		_telegraph_tween = create_tween()
		_telegraph_tween.tween_property(self, "shake_amp", 1.0, telegraph * 0.4)
		_telegraph_tween.tween_property(self, "shake_amp", 0.0, telegraph * 0.6)

## 受击打断预警：本轮攻击作废，不发 counter_swing。
func _cancel_telegraph() -> void:
	driven_down = false
	if _telegraph_tween != null and _telegraph_tween.is_valid():
		_telegraph_tween.kill()
	_telegraph_tween = null
	shake_amp = 0.0
	telegraph = 0.0
	queue_redraw()

func _physics_process(delta: float) -> void:
	opening_left = maxf(0,opening_left-delta)
	if telegraph > 0: queue_redraw()
	if airborne:
		if driven_down: queue_redraw()
		air_speed -= AIR_GRAVITY * delta
		air_elevation += air_speed * delta
		if air_elevation <= 0.0:
			if not driven_down and not _air_bounced and not has_super_armor() and air_speed < AIR_BOUNCE_MIN_SPEED:
				_air_bounced = true
				air_elevation = 1.0
				air_speed = -air_speed * AIR_BOUNCE_RETENTION
				_hit_squash = Vector2(1.22, 0.78)
				if is_inside_tree() and get_parent() != null:
					var dust := CombatHitSpark.new()
					dust.setup(global_position + Vector2(pull_x, 0.0), CombatHitSpark.Kind.DUST, sway_dir, Color(0.84, 0.78, 0.68))
					get_parent().add_child(dust)
			else:
				air_elevation = 0.0
				air_speed = 0.0
				airborne = false
				_air_bounced = false
				if driven_down:
					driven_down = false
					driven_landing.emit(global_position+Vector2(pull_x,0))
					# 地面碰撞独立计入连击，沿用坠击造成的硬直和出血计时。
					struck.emit(clampi(roundi(6+driven_height*0.1),6,18))
	# 自动攻击节拍：每 ATTACK_INTERVAL 秒尝试出手一次。
	# 只有「在地面 且 不在受击窗口内」才出手，否则整轮跳过等下个周期。
	hit_grace = maxf(0.0, hit_grace - delta)
	attack_clock -= delta
	if attack_clock <= 0.0:
		attack_clock = ATTACK_INTERVAL
		if not airborne and not pull_active and hit_grace <= 0.0:
			counter()
	if pull_active:
		_advance_pull(delta)
		spit_speed = 0.0
	else:
		if spit_speed != 0.0:
			pull_x += spit_speed * delta
			spit_speed = move_toward(spit_speed, 0.0, 900.0 * delta)
		pull_x = move_toward(pull_x, 0.0, 140.0 * delta)
	var jolt_x := float(sway_dir) * sin(hit_jolt * PI * 3.0) * hit_jolt * (5.5 if has_super_armor() else 7.5) if hit_jolt > 0.0 else 0.0
	art.position.x = pull_x + jolt_x
	art.position.y = -air_elevation
	var shrink := 1.0 - clampf(air_elevation / 260.0, 0.0, 0.45)
	shadow.scale = Vector2(shrink, shrink)
	if telegraph > 0.0:
		telegraph = maxf(0, telegraph - delta * attack_rate)
		if telegraph == 0:
			counter_swing.emit(next_heavy)
			next_heavy = not next_heavy
			if attack_sway_enabled: wobble = 0.9
	wobble = maxf(0.0, wobble - delta * 2.5)
	hit_jolt = maxf(0.0, hit_jolt - delta * 10.0)
	_hit_squash = _hit_squash.lerp(Vector2.ONE, clampf(14.0 * delta, 0.0, 1.0))
	_sync_hit_squash()
	flash = maxf(0.0, flash - delta)
	# 出血节拍：每秒一跳（跳数硬上限）；跳完红染无痕归零
	if bleed_left > 0.0:
		bleed_left = maxf(0.0, bleed_left - delta)
		bleed_clock -= delta
		if bleed_clock <= 0.0 and _bleed_jumps > 0:
			bleed_clock += BLEED_TICK
			_bleed_jumps -= 1
			_bleed_hit()
	_bleed_mat.set_shader_parameter("strength", BLEED_TINT_STRENGTH if bleed_left > 0.0 else 0.0)
	art.rotation = sin((1.0-wobble) * 12.0) * wobble * 0.16 * sway_dir
	if attack_sway_enabled: art.rotation += sin(telegraph * 46.0) * shake_amp * 0.18
	if flash > 0.0:
		art.modulate = Color(2.65, 2.2, 1.8)
	elif telegraph > 0.0:
		art.modulate = Color(1.6, 0.75, 0.58)
	else:
		art.modulate = Color.WHITE

func parried() -> void:
	opening_left = PARRY_OPENING
	wobble = 1.0
	queue_redraw()

func _draw() -> void:
	if not driven_down: return
	for i in 3:
		var at := art.position+Vector2((i-1)*23,-43-9*(i%2))
		draw_line(at+Vector2(3*sway_dir,-24-i*4),at,Color("#ffda9cc9"),2,true)

func draw_parry_glint(hilt: Vector2) -> void:
	var pulse := 1.0 + 0.16 * sin(telegraph * 42.0)
	var outer := PackedVector2Array([
		hilt + Vector2.UP * 15.0 * pulse, hilt + Vector2(3, -3) * pulse,
		hilt + Vector2.RIGHT * 12.0 * pulse, hilt + Vector2(3, 3) * pulse,
		hilt + Vector2.DOWN * 13.0 * pulse, hilt + Vector2(-3, 3) * pulse,
		hilt + Vector2.LEFT * 12.0 * pulse, hilt + Vector2(-3, -3) * pulse,
	])
	draw_arc(hilt, 11.0 * pulse, 0.0, TAU, 20, Color("#73ecff88"), 1.6, true)
	draw_colored_polygon(outer, Color("#e8feff"))
	draw_polyline(outer + PackedVector2Array([outer[0]]), Color("#2e7386"), 1.4, true)
	draw_circle(hilt, 2.8, Color.WHITE)
