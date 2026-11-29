extends "res://_selftest/journey_route.gd"

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _board() -> void:
	route.go(route.TAVERN)
	await _scene(route.TAVERN)
	current_scene.player.position=Vector2(789,359)
	await _frames(3)
	_tap(KEY_J)
	_expect(paused and current_scene.get_node("Interface/Bounties").opened and not current_scene.get_node("Interface/TavernShop").opened,"酒馆右侧 J 打开悬赏公告")

func _expedition(site: int, tier: int) -> void:
	route.start(site,tier)
	await _scene(route.DUNGEONS[site].scene)
	_expect(not route.bounty_met and not route.complete_bounty(site),"新出征重置悬赏且不能在入口房误触")
	route.room=route.BOUNTIES[site].room
	change_scene_to_file(route.DUNGEONS[site].scene)
	await scene_changed
	var field=current_scene
	var hero=field.player
	var party:=get_nodes_in_group("fighter_targets")
	for mob in party:
		mob.set_physics_process(false)
		mob.position=hero.floor_bounds.end-Vector2(12,12)
	match site:
		0:
			var hunter=party[1]
			hero.position=hero.floor_bounds.position+Vector2(194,81)
			hunter.position=hero.position+Vector2(206,0)
			hunter.pace=0
			hunter.set_physics_process(true)
			await _frames(40)
			if not _expect(is_instance_valid(hunter.wire),"实战猎手布索"): return
			party[3].position=hunter.wire.position
		1:
			hero.position=field.cart.position-Vector2(65,0)
			hero.facing=1
			party[0].position=field.hopper.position
			_tap(KEY_J)
		2:
			var diver=party[1]
			hero.position=field.grate.position+Vector2(106,0)
			diver.position=field.grate.position-Vector2(106,0)
			diver.pace=0
			diver.set_physics_process(true)
		3:
			var screen=get_nodes_in_group("dungeon_cover")[0]
			hero.position=screen.position-Vector2(64,0)
			hero.facing=1
			party[1].position=screen.position+Vector2(40,0)
			for i in 4:
				_tap(KEY_J)
				await _frames(19)
				if route.bounty_met: break
	for i in 150:
		if route.bounty_met: break
		await physics_frame
	_expect(route.bounty_met and not route.complete_bounty(site),"对应房间的实际机关只记一次 "+str(site))

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_board_%d.cfg"%OS.get_process_id())
	await _board()
	_tap(KEY_ESCAPE)
	_expect(not paused,"Esc 关闭悬赏板并恢复城镇输入")
	for site in 4:
		var tier:=site
		route.records.set_value("difficulty",route.DUNGEONS[site].scene,tier)
		await _expedition(site,tier)
		var old_gold: int=route.gold
		var expected:=roundi((100+route.kills*3)*float(route.TIERS[tier].gold))+roundi(80*float(route.TIERS[tier].gold))
		route.finish(true)
		await _scene(route.RESULT)
		await _frames(40)
		_expect(route.clear_cards.min()==expected and route.gold==old_gold and route.bounty_claims(site)==0,"赏金计入所有牌面并在领取前暂存")
		var idx:=current_scene.focus_card as int
		if site==0:
			var path: String=route.records_path
			route.records_path=path.path_join("missing.cfg")
			_tap(KEY_J)
			_expect(current_scene.claim_failed and route.gold==old_gold and route.bounty_claims(site)==0,"存档失败则翻牌与兑付次数一起回滚")
			route.records_path=path
		if site%2==0:
			_tap(KEY_J)
			await _frames(47)
			_expect(current_scene.phase==current_scene.Phase.REVEALED,"普通翻牌显示含赏金奖励")
		else:
			_tap(KEY_ESCAPE)
			await _scene(route.expedition_origin)
		_expect(route.gold==old_gold+route.clear_cards[idx] and route.bounty_claims(site)==1 and not route.claim_card(idx),"翻牌或快捷回城仅入账一次")
	var saved:=ConfigFile.new()
	_expect(saved.load(route.records_path)==OK,"悬赏兑付档案可重新读取")
	route.records=saved
	await _board()
	for site in 4: _expect(route.bounty_claims(site)==1,"各项目兑付次数独立留存 "+str(site))
	_click(current_scene.get_node("Interface/Bounties").CLOSE.get_center())
	_expect(not paused,"公告板可用鼠标关闭")
	await _expedition(2,0)
	var balance: int=route.gold
	route.finish(false)
	await _scene(route.RESULT)
	_expect(not route.won and route.clear_cards.is_empty() and route.gold==balance and route.bounty_claims(2)==1,"达成后失败撤退不会兑付")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[BOUNTIES] failures=",failures)
	quit(1 if failures else 0)
