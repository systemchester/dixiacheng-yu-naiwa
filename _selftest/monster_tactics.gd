extends "res://_selftest/journey_route.gd"

const Mark := preload("res://world/marked_attack.gd")
const STEP := 1.0/60
var hero
var fighter
var scout
var mage
var ally

func _encounter() -> void:
	route.hp = route.MAX_HP
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	var party := get_nodes_in_group("fighter_targets")
	hero = current_scene.player
	fighter = current_scene._spawn(Vector2(824,375),8,false)
	scout = party[1]
	mage = party[2]
	ally = party[4]
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		mob.position = Vector2(880,316)
	for obstacle in get_nodes_in_group("dungeon_cover"):
		obstacle.position = Vector2(72,310)
	hero.set_physics_process(false)
	hero.position = Vector2(584,375)
	hero.facing = 1
	current_scene.grace = 0

func _decide(mob, at: Vector2) -> Mark:
	mob.position = at
	mob.pace = 0
	mob.tactic_rest = 0
	mob._physics_process(STEP)
	var mark: Mark = mob.marked_attack
	if is_instance_valid(mark): mark.set_physics_process(false)
	return mark

func _release(mob, mark: Mark) -> void:
	for i in 70:
		mob._physics_process(STEP)
		if mark.launched: break
	_expect(mark.launched and mob.marked_attack == null,"出手后落点独立存在")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_tactics_%d.cfg"%OS.get_process_id())
	for mode in ["interrupt","stone_hit","stone_guard","leave","fence","pillar","frost","fire_guard","dodge","high_jump","cross","bolt"]:
		await _encounter()
		var mob = fighter
		var at := Vector2(824,375)
		var expected := Mark.Kind.STONE
		var cover = get_nodes_in_group("dungeon_cover")[0]
		var boss_spell: Node2D
		if mode == "frost":
			var boss = current_scene._spawn_elemental(Vector2(845,390),route.DUNGEONS[2])
			boss.set_physics_process(false)
			boss.casts = 1
			boss.prepare_cast()
			boss_spell = boss.pending[0]
			boss.release_spell()
		if mode in ["fence","pillar"]:
			cover.position = Vector2(665,375)
			cover.barricade = mode == "fence"
			at.x = 746
		if mode in ["frost","fire_guard","dodge","high_jump","cross","bolt"]:
			mob = mage
			expected = Mark.Kind.FROST if mode == "frost" else Mark.Kind.EMBER
			if mode == "frost": at.x = 638
			elif mode == "cross": hero.velocity = Vector2(0,-160)
			elif mode != "bolt": hero._start(&"guard")
		var mark := _decide(mob,at)
		if mode in ["pillar","bolt"]:
			_expect(mark == null and (mode == "pillar" or mage.telegraph>0),"石柱挡住投掷，空旷射线保留普通飞弹："+mode)
			continue
		if not _expect(is_instance_valid(mark) and mark.kind == expected,"根据战况选招："+mode): continue
		var locked := mark.global_position
		if mode == "interrupt":
			mob.receive_hit(1,1,0,false)
			_expect(mark.is_queued_for_deletion() and not mark.launched,"打断出手会撤销落点")
			continue
		if mode == "leave":
			scout.position = locked+Vector2(10,0)
			var initial: Vector2 = scout.position
			scout._physics_process(STEP)
			_expect(scout.tell_text()=="避开落石" and scout.position.distance_to(initial)>0.1,"斥候躲开友军落石")
		if mode == "frost":
			_expect(locked.is_equal_approx(mage.position),"冰环以咒师为中心")
			scout.position = locked+Vector2(117,-20)
			scout._physics_process(STEP)
			_expect(mark.interceptor==scout and scout.tell_text()=="封住侧路","斥候封住冰环的一侧")
		if mode == "cross":
			_expect(locked.y<hero.position.y and locked.distance_to(hero.position)<=50,"横跑时有限预判")
			mage.tactic_rest = 0
			fighter.pace = 0
			fighter.tactic_rest = 0
			_expect(not fighter._prepare_mark(Mark.Kind.STONE,locked),"不会叠加危险区")
		_release(mob,mark)
		if mode == "leave": hero.position += Vector2(0,50)
		if mode == "stone_guard": hero._start(&"guard")
		if mode == "dodge": _tap(KEY_K)
		if mode == "high_jump": hero.elevation = 80
		if mode == "stone_hit": ally.position = locked
		var hp_before: int = ally.hp
		var health: int = route.hp
		mark._physics_process(Mark.DELAYS[mark.kind]-0.01)
		_expect(route.hp==health and not mark.resolved,"预警阶段没有提前扣血："+mode)
		mark._physics_process(0.02)
		var dodged: bool = mode in ["leave","stone_guard","dodge","high_jump","cross"]
		var expected_health: int = health if dodged else health-route.DUNGEONS[0].damage
		_expect(mark.resolved and mark.global_position==locked and route.hp==expected_health,"落点与玩家应对生效："+mode)
		if mode == "stone_hit": _expect(ally.hp==hp_before-9,"落入石头范围的同伴受到误伤")
		if mode == "stone_guard": _expect(hero.guard_flash>0,"正面格挡落石有反馈")
		if mode == "dodge": _expect(hero.action==&"dodge","K 键闪避地火")
		if mode == "frost": _expect(mage.cast_sidestep_left>0,"冰环后准备侧移")
		current_scene.grace = 0
		hero._start(&"idle")
		mark._physics_process(0.12)
		_expect(route.hp==expected_health,"同一次攻击不会重复结算："+mode)
		if mode == "frost":
			for enemy in get_nodes_in_group("fighter_targets"): enemy.receive_vent_hit(enemy.hp)
			_expect(mark.is_queued_for_deletion() and boss_spell.is_queued_for_deletion(),"混战清场时同时移除普通冰环和首领冰刺")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[TACTICS] failures=",failures)
	quit(1 if failures else 0)
