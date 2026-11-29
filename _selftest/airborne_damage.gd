extends "res://_selftest/earth_wave.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("air_hits_%d.cfg" % OS.get_process_id())
	for attack in ["blade","bolt","air_cut","off_lane","blast_early","blast_apex","blast_ground"]:
		route.dungeon = 0
		route.hp = route.MAX_HP
		await _room()
		var field = current_scene
		hero.position = hero.floor_bounds.get_center()
		var mob = field._spawn(hero.position-Vector2(64,0),8,false)
		mob.set_physics_process(false)
		mob.face = 1
		for cover in get_nodes_in_group("dungeon_cover"):
			cover.position = hero.floor_bounds.position + Vector2(8,8)
		if attack != "blast_ground":
			_tap(KEY_SPACE)
			for frame in 60:
				await physics_frame
				if hero.elevation > (0.0 if attack=="blast_early" else 78.0): break
			_expect(hero.action==&"jump" and hero.elevation>0,"实按空格升空 "+attack)
		if attack=="air_cut":
			_tap(KEY_J)
			await physics_frame
			_expect(hero.action==&"air_cut","空中出刀")
		var height: float = hero.elevation
		match attack:
			"blade","off_lane","air_cut":
				if attack=="off_lane": mob.position.y+=65
				field._swing(false,mob)
			"bolt":
				var bolt = field.BOLT.new()
				bolt.position = hero.position - Vector2(35,0)
				bolt.direction = Vector2.RIGHT
				bolt.target = hero
				bolt.source_x = mob.position.x
				field.get_node("Actors").add_child(bolt)
				bolt.touched.connect(field._bolt_contact.bind(bolt))
				bolt._physics_process(0.3)
			_:
				var blast = field.Blast.new()
				blast.position = hero.position
				field.get_node("Actors").add_child(blast)
				field._blast_damage(blast)
				blast.queue_free()
		var should_hit: bool = attack in ["blade","bolt","air_cut","blast_ground"]
		_expect((route.hp<route.MAX_HP)==should_hit,"命中与扣血 "+attack)
		if should_hit and height>0:
			_expect(hero.action==&"hurt" and is_equal_approx(hero.elevation,height),"在命中高度受击")
			await physics_frame
			await physics_frame
			_expect(hero.elevation>0 and hero.elevation<height,"受击后从空中落下")
			await _frames(65)
			_expect(hero.action==&"idle" and hero.elevation==0,"落地恢复操作")
	print("[AIR HITS] failures=",failures)
	quit(int(failures>0))
