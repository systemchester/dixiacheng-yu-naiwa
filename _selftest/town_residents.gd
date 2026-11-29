extends "res://_selftest/journey_route.gd"

func _finish_clip(npc) -> void:
	npc.voice.seek(npc.voice.stream.get_length()-0.18)
	var stream = npc.voice.stream
	var until := Time.get_ticks_msec()+1800
	while stream==npc.voice.stream and Time.get_ticks_msec()<until:
		await process_frame
		if not npc.voice.playing:
			await process_frame
			break

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	var towns := {
		route.STREET: ["Courier","Pungjin","Grandis","Kanna","Herald"],
		route.ARTISAN: ["Danjin","Kiri","Sinda","Norton","Leatherworker"],
		route.MARKET: ["Lampmaker","Florist","Draper","Baker","Storyteller"],
		route.PORT: ["Captain","Navigator","Rigger","Diver"],
	}
	var idles := {}
	for town: String in towns:
		change_scene_to_file(town)
		await scene_changed
		var hero = current_scene.player
		for resident_name: String in towns[town]:
			var npc = current_scene.get_node("Actors/"+resident_name)
			var clip: SpriteFrames = npc.idle_frames
			idles[clip.resource_path] = true
			_expect(clip.get_animation_loop(&"idle") and clip.get_frame_count(&"idle") > 2 and npc.sprite.is_playing(),npc.display_name+" 有循环待机")
			hero.position = npc.position
			await process_frame
			_tap(KEY_J)
			_expect(npc.talking and npc.line_index == 0,npc.display_name+" 可交谈")
			for i in npc.dialogue.size():
				_expect(npc.talking and npc.line_index==i and npc.voice.playing and npc.voice.stream==npc.spoken_lines.get(npc.dialogue[i]),npc.display_name+" 播放当前字幕的配音")
				if i+1<npc.dialogue.size():
					if resident_name=="Courier" and i==0: await _finish_clip(npc)
					else: _tap(KEY_J)
			if resident_name=="Kiri":
				await _finish_clip(npc)
				_expect(npc.talking and not npc.voice.playing,"凯莉读完委托后等玩家决定")
			_tap(KEY_J)
			_expect(not npc.talking and not npc.voice.playing,"末句之后关闭并停止声音")
		if town == route.ARTISAN:
			var norton = current_scene.get_node("Actors/Norton")
			var apprentice = current_scene.get_node("Actors/Leatherworker")
			hero.position = Vector2(520,365)
			await process_frame
			_expect(norton.nearby and not apprentice.nearby,"重叠范围只提示最近的居民")
			_tap(KEY_J)
			hero.position = Vector2(548,385)
			await process_frame
			_tap(KEY_J)
			_expect(norton.line_index == 1 and not apprentice.talking,"交谈期间优先当前说话人")
			hero.position = Vector2(200,390)
			await process_frame
			_expect(not norton.talking and not norton.voice.playing,"离开后结束对话并停止声音")
	_expect(idles.size() == 19,"十九名居民各有独立待机序列")
	unload_current_scene()
	await process_frame
	var music = root.get_node("Music")
	if music.fade: music.fade.kill()
	music.stop()
	music.stream = null
	OS.delay_msec(300)
	await process_frame
	print("[TOWN RESIDENTS] failures=",failures)
	quit(1 if failures else 0)
