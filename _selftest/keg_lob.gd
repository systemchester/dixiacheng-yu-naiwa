extends "res://_selftest/journey_route.gd"

var hero
var thrower
var bystander
var keg

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _room() -> void:
	for k in held.keys(): _key(k,false)
	route.hp = route.MAX_HP
	route.room = 0
	change_scene_to_file(route.DUNGEONS[0].scene)
	await scene_changed
	hero = current_scene.player
	var party := get_nodes_in_group("fighter_targets")
	thrower = party[0]
	bystander = party[4]
	for mob in party:
		mob.set_physics_process(false)
		mob.position=Vector2(863,323)
	for cover in get_nodes_in_group("dungeon_cover"):
		if cover.has_signal("ignited"): keg=cover
	hero.position=keg.position+Vector2(82,0)
	hero.facing=-1
	thrower.position=keg.position+Vector2(210,0)
	thrower.pace=0

func _start() -> void:
	thrower.set_physics_process(true)
	for i in 12:
		await physics_frame
		if thrower.special_cast: break

func _launched():
	for i in 55:
		var shots := get_nodes_in_group("incoming_oil_bombs")
		if not shots.is_empty(): return shots[0]
		await physics_frame
	return null

func _run() -> void:
	await process_frame
	route=root.get_node("Journey")
	route.records=ConfigFile.new()
	route.records_path=OS.get_temp_dir().path_join("dnf_keg_lob_%d.cfg"%OS.get_process_id())
	for mode in ["stay","bait","bat","blade_hits_keg","friend","self","miss"]:
		await _room()
		if mode=="bat":
			hero.position=keg.position+Vector2(43,21)
			hero.facing=1
		if mode=="friend": bystander.position=keg.position+Vector2(-72,0)
		if mode=="self": thrower.position=keg.position+Vector2(88,10)
		if mode=="miss":
			hero.position=keg.position+Vector2(162,10)
			thrower.position=keg.position+Vector2(-120,10)
		await _start()
		if mode in ["friend","self","miss"]:
			_expect(thrower.special_cast and thrower.target_keg==null and thrower.landing==hero.position,"投手改投玩家脚下："+mode)
			if mode!="miss": continue
			_key(KEY_W,true)
			await _frames(24)
			_key(KEY_W,false)
			await _frames(60)
			_expect(route.hp==route.MAX_HP and thrower.lead_next_throw,"躲开直投后，投手会改变下一次瞄准")
			_key(KEY_D,true)
			await _frames(5)
			thrower.pace=0
			thrower.spell_rest=0
			await _frames(2)
			var predicted: Vector2=thrower.landing
			_expect(thrower.special_cast and predicted.x>hero.position.x+12,"下一次根据实际横移提前量投掷")
			_key(KEY_D,false)
			_key(KEY_A,true)
			await _frames(18)
			_expect(thrower.landing==predicted,"临时反向不会改变已显示的预判落点")
			continue
		_expect(thrower.target_keg==keg and thrower.landing==keg.position and thrower.tell_text()=="引爆火药桶","投手主动锁定未点燃的桶")
		var shot=await _launched()
		if not _expect(is_instance_valid(shot) and shot.target_keg==keg,"飞行阶段也保持桶的范围提示"): continue
		if mode in ["bat","blade_hits_keg"]:
			while shot.elapsed<shot.fuse*(0.50 if mode=="bat" else 0.57): await physics_frame
			_tap(KEY_J)
			await _frames(15)
			_expect(shot.return_direction==hero.facing and shot.target_keg==null,"闪金时 J 能改向并撤销投手的药桶预警")
			await _frames(65)
			if mode=="bat":
				_expect(is_instance_valid(keg) and not keg.burning and thrower.lead_next_throw,"背对桶挑回油弹不会引发连爆")
			else:
				_expect(not is_instance_valid(keg),"贴近并面朝药桶挥刀，刀身仍能点火")
			continue
		if mode=="bait":
			_key(KEY_D,true)
			await _frames(27)
			_key(KEY_D,false)
			bystander.position=keg.position+Vector2(-65,0)
		var old_hp: int=bystander.hp
		while not shot.fired: await physics_frame
		_expect(keg.burning and route.hp==route.MAX_HP,"油弹先点火，桶外沿玩家尚未受到伤害")
		await _frames(64)
		_expect(current_scene.broken_cover.has(Vector2i(0,2)) and not is_instance_valid(keg),"药桶延时爆炸并从房间移除")
		if mode=="bait":
			_expect(route.hp==route.MAX_HP and bystander.hp<old_hp,"引爆后离开，晚进入圈内的怪物会被炸伤")
		else:
			_expect(route.hp==route.MAX_HP-route.DUNGEONS[0].damage,"停在外圈只吃到二次爆炸")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[KEG LOB] failures=",failures)
	quit(1 if failures else 0)
