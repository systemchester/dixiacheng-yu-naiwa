extends "res://_selftest/journey_route.gd"

func _clear_enemies() -> void:
	for mob in get_nodes_in_group("fighter_targets"): mob.receive_vent_hit(mob.hp)

func _travel(field, room: int) -> void:
	var gates: Array = field.exits.filter(func(gate): return gate.room_target == room)
	assert(gates.size() == 1 and not gates[0].locked)
	field.player.position = gates[0].position
	field._physics_process(0)
	assert(route.room == room)

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_abyss_%d.cfg" % OS.get_process_id())
	var combat = load("res://actors/combat.gd")
	for dungeon in route.DUNGEONS.size():
		var data: Dictionary = route.DUNGEONS[dungeon]
		route.dungeon = dungeon
		route.room = 0
		route.hp = route.MAX_HP
		change_scene_to_file(data.scene)
		await scene_changed
		var field = current_scene
		var room: int = field.abyss_room
		_expect(room > 0 and room != data.boss_room and room != data.get("element_room",-1) and data.count[room] > 0,data.title+" 随机选择普通战斗房")
		var prev := 0
		while route.room != room:
			_clear_enemies()
			prev = route.room
			_travel(field,route.next_room_toward(route.room,room))
		var seal = field.abyss_seal
		var spot: Vector2 = seal.position
		var hp: int = seal.hp
		combat.strike(self,spot+Vector2(0,65),1,68,0,5)
		_expect(seal.hp == hp,"跨行挥击不会破柱")
		combat.strike(self,spot,1,68,0,5)
		_expect(seal.hp == hp-5,"普通攻击削减柱体耐久")
		if dungeon % 2 == 0:
			_clear_enemies()
			_travel(field,prev)
			_expect(get_nodes_in_group("abyss_seals").is_empty(),"离开后移除旧柱的受击判定")
			_travel(field,room)
			seal = field.abyss_seal
			_expect(seal.position == spot and seal.hp == hp-5 and not field.exits[0].locked,"返回已清房间保留位置、耐久和开启的门")
		var before: int = field.living
		if dungeon == 0:
			var side := 1 if combat.blocked(get_nodes_in_group("dungeon_cover"),spot-Vector2(46,0),spot) else -1
			field.player.position = spot+Vector2(side*46,0)
			field.player.facing = -side
			for tick in 75: await physics_frame
			var durability: int = seal.hp
			_tap(KEY_J)
			for tick in 42: await physics_frame
			_expect(seal.hp < durability and seal.hp > 0,"按 J 的实际普攻能打到柱体")
		if dungeon == 0 and "--abyss-preview" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("dnf_abyss_seal.png"))
		combat.strike_area(self,spot,1,0,hp)
		var party := get_nodes_in_group("fighter_targets")
		var fiends := party.filter(func(mob): return mob.species == "abyss_fiend")
		var bosses := party.filter(func(mob): return mob.boss)
		if not _expect(fiends.size()==1 and bosses.size()==2 and bosses[0].title != bosses[1].title,"击碎后同时生成深渊裂爪与两名不同首领"):
			continue
		_expect(field.living == before+3 and field.exits.all(func(g):return g.locked),"在战斗中或清场后都正确封门计数")
		for mob in [fiends[0],bosses[0],bosses[1]]:
			_expect(field.player.floor_bounds.has_point(mob.position) and mob.hp == mob.max_hp,"召唤落点有效，破柱攻击未伤及新怪")
		for action: StringName in [&"idle",&"walk",&"attack",&"hurt",&"death"]:
			var clips: SpriteFrames = fiends[0].motion.clips
			_expect(clips.has_animation(action) and clips.get_frame_count(action)>8 and clips.get_animation_loop(action)==(action in [&"idle",&"walk"]),"动作与循环 "+action)
		_expect(get_nodes_in_group("abyss_seals").is_empty(),"破碎后立即取消柱体判定")
		bosses[1].receive_vent_hit(1)
		_expect(field.hud.boss_actor==bosses[1] and field.hud.boss_hp==bosses[1].hp,"血条跟随被击中的首领")
		if dungeon == 0 and "--abyss-preview" in OS.get_cmdline_user_args():
			for i in 12: await physics_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("dnf_abyss_party.png"))
		bosses[1].receive_vent_hit(bosses[1].hp)
		_expect(field.hud.boss_actor==bosses[0] and field.exits[0].locked,"首领倒下后显示另一名，出口继续封锁")
		_expect(not field.abyss_reward_spawned,"深渊战斗中不提前爆装")
		_clear_enemies()
		_expect(field.living == 0 and not field.exits[0].locked and room in field.cleared_rooms,"全灭后开门")
		var loot = field.abyss_drop
		if not _expect(is_instance_valid(loot) and field.player.floor_bounds.has_point(loot.position),"清场生成可拾取的史诗武器"): continue
		var item: int = loot.weapon+1
		var key: String = route.Weapons.ITEMS[item].key
		_expect(loot.NAMES[loot.weapon] == route.Weapons.ITEMS[item].name and not loot.can_pick_up(loot.position),"地面武器与背包一致，抛起时不能提前拾取")
		var copies := int(route.records.get_value("abyss_loot",key,0))
		if dungeon == 0 and "--epic-preview" in OS.get_cmdline_user_args():
			for i in 10: await physics_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("dnf_epic_drop.png"))
		_travel(field,prev)
		_expect(not loot.visible,"离房后隐藏未捡的武器")
		_travel(field,room)
		_expect(field.living == 0 and get_nodes_in_group("abyss_seals").is_empty(),"重访不重复触发")
		_expect(field.abyss_drop == loot and loot.visible,"重访同一房间可捡回原掉落")
		loot._physics_process(loot.LAND_TIME)
		field.player.position = loot.position
		var notice = field.get_node("DisconnectNotice/Dialog")
		field._physics_process(0)
		_expect(field.abyss_drop == loot,"站在已落地武器上不会自动拾取")
		_tap(KEY_J)
		_key(KEY_S,true)
		field.player._physics_process(1.0/60)
		_expect(field.player.action in field.player.X_CUTS and field.abyss_drop == loot,"先按 J 再按 S 仍是普攻")
		_key(KEY_S,false)
		field.player._start(&"idle")
		field.player.position = loot.position+Vector2(65 if loot.position.x<field.player.floor_bounds.get_center().x else -65,0)
		_key(KEY_S,true)
		_tap(KEY_J)
		field.player._physics_process(1.0/60)
		_expect(field.player.action in field.player.X_CUTS and field.abyss_drop == loot,"距离过远时 S+J 正常攻击")
		field.player._start(&"idle")
		field.player.position = loot.position
		field._physics_process(0)
		_expect(field.abyss_drop == loot,"单独按住 S 不拾取")
		if dungeon == 0:
			var path: String = route.records_path
			route.records_path = path.path_join("unwritable.cfg")
			_tap(KEY_J)
			field.player._physics_process(0.16)
			_expect(field.abyss_drop == loot and not notice.visible and int(route.records.get_value("abyss_loot",key,0)) == copies,"写盘失败保留地面武器，恢复后可重试")
			route.records_path = path
			loot._physics_process(1.6)
			field.player._physics_process(0.26)
		var trigger: bool = dungeon % 2 == 0
		var choice := 0
		while true:
			seed(choice)
			if (randf() < field.EPIC_DISCONNECT_CHANCE) == trigger: break
			choice += 1
		seed(choice)
		_tap(KEY_J)
		_key(KEY_S,false)
		_expect(field.player.action == &"pickup" and field.player.sprite.animation == &"crouch" and field.abyss_drop == loot,"近身按住 S 再按 J，先播放下蹲动作")
		field.player._physics_process(0.16)
		_expect(field.abyss_drop == null and route.weapon_rank(item)>0,"史诗拾取后入包")
		var disk := ConfigFile.new()
		_expect(disk.load(route.records_path)==OK and disk.get_value("abyss_loot",key,0)==copies+1 and disk.get_value("weapons",key,0)==route.weapon_rank(item),"装备和深渊拾取次数已落盘")
		_expect(notice.visible == trigger and paused == trigger,"随机彩蛋分支与暂停状态一致")
		if notice.visible:
			_tap(KEY_ENTER)
			_expect(not paused and not notice.visible,"确定后继续原副本")
		_tap(KEY_KP_ADD)
		_expect(notice.visible and paused,"小键盘加号仍打开同一个窗口")
		_tap(KEY_ESCAPE)
	change_scene_to_file(route.HOME)
	await scene_changed
	_tap(KEY_B)
	var bag = current_scene.get_node("Interface/WeaponBag")
	for item in range(1,route.Weapons.ITEMS.size()):
		_expect(route.collect_abyss_weapon(item),"八种深渊武器均可收藏")
		_click(bag._slot(item).get_center())
		_tap(KEY_J)
		_expect(route.equipped_weapon == item and route.weapon_bonus(route.Weapons.ITEMS[item].skills[0]) > 0,"武器可从背包装备并提供技能加成")
	_tap(KEY_ESCAPE)
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[ABYSS] failures=",failures)
	quit(1 if failures else 0)
