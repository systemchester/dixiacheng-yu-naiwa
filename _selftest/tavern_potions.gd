extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_potions_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	route.collect_gold(2*route.POTION_PRICE)
	_expect(route.potions == 0,"旧存档默认没有药剂")
	change_scene_to_file(route.TAVERN)
	await scene_changed
	var tavern = current_scene
	var shop = tavern.get_node("Interface/TavernShop")
	await _idle_plays(shop.bartender,"酒馆老板娘索西雅")
	_expect(not shop.near,"从门口不能隔空买药")
	await _walk_right_to(450)
	_key(KEY_W,true)
	for i in 45:
		await physics_frame
		if shop.near: break
	_key(KEY_W,false)
	_tap(KEY_J)
	_expect(shop.opened and paused and route.gold == 70,"靠近吧台按 J 开店且不扣钱")
	_tap(KEY_J)
	_expect(route.potions == 1 and route.gold == 35,"按键购买一瓶仅扣一次")
	_click(shop.BUY.get_center())
	_expect(route.potions == 2 and route.gold == 0,"鼠标购买与按键购买价格相同")
	_tap(KEY_ENTER)
	_expect(route.potions == 2 and shop.note.contains("还差"),"金币不足时不增加药剂")
	_tap(KEY_M)
	_expect(not tavern.hud.map_open and shop.opened,"商店优先接收输入")
	_tap(KEY_ESCAPE)
	_expect(not paused and not shop.opened and not tavern.hud.help_open,"Esc 只关闭商店")
	route.records = ConfigFile.new()
	_expect(route.records.load(route.records_path) == OK and route.gold == 0 and route.potions == 2,"从磁盘重读保留金币和药剂")
	route.start(0)
	await _scene(route.DUNGEONS[0].scene)
	var field = current_scene
	for enemy in get_nodes_in_group("fighter_targets"):
		enemy.set_physics_process(false)
	_tap(KEY_3)
	_expect(route.hp == route.MAX_HP and route.potions == 2,"满血不浪费药剂")
	route.hp -= 60
	_tap(KEY_M)
	_tap(KEY_3)
	_expect(route.potions == 2 and route.hp == route.MAX_HP-60,"查看地图时不能喝药")
	_tap(KEY_M)
	_tap(KEY_3)
	_expect(route.hp == route.MAX_HP-15 and route.potions == 1 and field.hud.hp_value == route.hp,"副本中按 3 恢复生命并同步血球")
	_tap(KEY_3)
	_expect(route.potions == 1 and field.hud.potion_cooldown > 0,"连按处于冷却")
	_tap(KEY_F1)
	var remaining: float = field.hud.potion_cooldown
	for i in 8:
		await physics_frame
	_expect(field.hud.potion_cooldown == remaining,"暂停冻结药剂冷却")
	_tap(KEY_F1)
	for i in 380:
		await physics_frame
	_tap(KEY_3)
	_expect(route.hp == route.MAX_HP and route.potions == 0,"冷却结束可再次使用且回血封顶")
	route.records = ConfigFile.new()
	_expect(route.records.load(route.records_path) == OK and route.potions == 0,"消耗写回存档")
	var valid_path: String = route.records_path
	route.collect_gold(route.POTION_PRICE)
	route.records_path = valid_path.path_join("unwritable.cfg")
	_expect(route.buy_potion() != OK and route.gold == route.POTION_PRICE and route.potions == 0,"写入失败时回滚购买")
	route.records_path = valid_path
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	DirAccess.remove_absolute(valid_path)
	print("[POTIONS] failures=",failures)
	quit(1 if failures else 0)
