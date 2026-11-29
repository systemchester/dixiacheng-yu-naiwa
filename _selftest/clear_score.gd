extends "res://_selftest/journey_route.gd"

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_score_%d.cfg" % OS.get_process_id())
	var scene: String = route.DUNGEONS[0].scene
	route.records.set_value("centiseconds",scene,500)
	route.records.set_value("difficulty",scene,1)
	_expect(route.best_clear_score(0,0)==-1,"旧纪录不虚构历史评分")
	route.start(0,1)
	await _scene(scene)
	route.best_combo=12
	route.hits_taken=3
	route.counter_hits=8
	route.back_hits=2
	route.aerial_hits=1
	route.perfect_guards=3
	route.run_seconds=71.23
	_expect(route.technique_points()==12 and route.clear_score()==81 and route.clear_rank()=="S","不同技巧各加三分，重复命中只累加次数")
	route.finish(true)
	await _scene(route.RESULT)
	_expect(route.best_clear_score(0,1)==81 and route.unlocked_difficulty(0)==2,"技巧计入真实通关评级与难度解锁")
	_expect(route.best_clear_score(0,0)==-1 and route.best_clear_score(1,1)==-1,"各难度与副本独立")
	_tap(KEY_ESCAPE)
	await _scene(route.expedition_origin)
	route.start(0,1)
	await _scene(scene)
	_expect(route.technique_points()==0 and route.perfect_guards==0,"再战清零")
	route.hits_taken=30
	route.run_seconds=50.0
	route.finish(true)
	await _scene(route.RESULT)
	_expect(route.clear_score()==0 and route.best_clear_score(0,1)==81 and route.best_clear_time(0,1)==5000,"更快的低分局仅打破时间纪录")
	_tap(KEY_ESCAPE)
	await _scene(route.expedition_origin)
	route.start(0,1)
	await _scene(scene)
	route.best_combo=35
	route.aerial_hits=3
	route.run_seconds=95.0
	route.finish(true)
	await _scene(route.RESULT)
	route.records = ConfigFile.new()
	_expect(route.records.load(route.records_path)==OK and route.best_clear_score(0,1)==100 and route.clear_rank()=="SSS" and route.best_clear_time(0,1)==5000,"较慢的满分局刷新独立纪录，重载仍保留")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[CLEAR SCORE] failures=",failures)
	quit(1 if failures else 0)
