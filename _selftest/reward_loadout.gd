extends "res://_selftest/boss_weapons.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records_path = OS.get_temp_dir().path_join("dnf_reward_loadout_%d.cfg" % OS.get_process_id())
	route.records = ConfigFile.new()
	await _win(0)
	var result = current_scene
	_tap(KEY_B)
	_expect(not paused and not result.bag.visible,"选牌期间 B 不会遮住卡牌")
	_tap(KEY_J)
	_expect(result.reward_audio.stream==result.PAPER_FLIP and route.equipped_weapon==0,"翻动时只有纸牌声，新武器保留在背包")
	await _frames(24)
	_expect(result.phase==result.Phase.FLIP and result.reward_audio.stream==result.WEAPON_REVEAL,"卡面翻正时响起武器开出音")
	_click(result.BAG_BUTTON.get_center())
	_expect(not paused,"翻牌动画期间不能提前打开背包")
	await _frames(26)
	var gold_after: int = route.gold
	_click(result.BAG_BUTTON.get_center())
	_expect(paused and result.bag.visible and result.bag.selected==1,"点击结算背包直接查看本次古木牙刃")
	_tap(KEY_E)
	_tap(KEY_J)
	_expect(current_scene==result and not route.changing and route.equipped_weapon==1,"背包内 J 装备武器并留在结算界面")
	_tap(KEY_ESCAPE)
	_expect(not paused and current_scene==result and not route.changing,"Esc 仅关闭背包")
	_tap(KEY_J)
	if not _expect(await _scene(route.SELECT),"结算 J 返回街区副本选择"): quit(1); return
	_expect(current_scene.selected==0 and current_scene.selected_tier==0 and route.gold==gold_after,"选图保留刚通关的副本和难度，翻牌金币只领一次")
	_tap(KEY_E)
	_tap(KEY_J)
	await _scene(route.DUNGEONS[0].scene)
	_expect(route.difficulty==1 and current_scene.player._damage(20,&"basic")==23,"回到选图后可以改选冒险难度，装备生效")
	var save := ConfigFile.new()
	_expect(save.load(route.records_path)==OK and save.get_value("equipment","weapon","")=="briar","装备切换已写入存档")
	await _win(0)
	result = current_scene
	_tap(KEY_ENTER)
	await _frames(47)
	_expect(route.weapon_reward_rank==0 and result.reward_audio.stream==result.GOLD_REVEAL,"重复通关的金币牌播放金币音")
	_tap(KEY_B)
	_expect(result.bag.visible and result.bag.selected==route.equipped_weapon,"金币牌 B 定位到当前武器")
	_tap(KEY_B)
	_tap(KEY_ENTER)
	if not _expect(await _scene(route.SELECT),"结算回车返回副本选择"): quit(1); return
	route.voice_enabled=false
	await _win(1)
	result=current_scene
	_tap(KEY_J)
	await _frames(48)
	_expect(result.reward_audio.stream==null and not result.reward_audio.playing,"关闭音效后翻牌和揭晓均静音")
	_tap(KEY_ESCAPE)
	await _scene(route.expedition_origin)
	_expect(not paused and current_scene.scene_file_path==route.expedition_origin,"结算 Esc 正常回城")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[LOADOUT] failures=",failures)
	quit(1 if failures else 0)
