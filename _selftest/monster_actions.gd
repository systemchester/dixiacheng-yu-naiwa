extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
	print("[MOTION] ", "PASS " if condition else "FAIL ", label)

func _shown(mob, action: StringName) -> int:
	if action == mob.motion.strike_action:
		action = mob.motion.strike_animation
	if not mob.motion.has_clip(action):
		return -1
	for i in range(mob.motion.clips.get_frame_count(action)):
		if mob.art.texture == mob.motion.clips.get_frame_texture(action,i):
			return i
	return -1

func _run() -> void:
	await process_frame
	seed(112727)
	var journey = root.get_node("Journey")
	journey.records = ConfigFile.new()
	journey.records_path = OS.get_temp_dir().path_join("monster_motion_%d.cfg"%OS.get_process_id())
	for index in range(journey.DUNGEONS.size()):
		journey.dungeon = index
		journey.room = journey.DUNGEONS[index].boss_room
		journey.hp = journey.MAX_HP
		change_scene_to_file(journey.DUNGEONS[index].scene)
		await scene_changed
		var field = current_scene
		field.set_physics_process(false)
		field.player.set_physics_process(false)
		var roles := {}
		for mob in get_nodes_in_group("fighter_targets"):
			mob.set_physics_process(false)
			var role := "melee"
			if mob.boss: role = "boss"
			elif mob.has_signal("bomb_thrown") and mob.role == mob.Role.BOMBER: role = "bomber"
			elif mob.caster: role = "caster"
			elif mob.charger: role = "charger"
			elif mob.flanker: role = "flanker"
			elif mob.has_signal("shield_contact"): role = "shield"
			roles[role] = mob
		var expected_roles := ["boss"] if journey.DUNGEONS[index].get("solo_final",false) else ["melee","caster","charger","flanker","boss"]
		if roles.has("bomber"):
			if not roles.has("melee"): expected_roles.erase("melee")
			expected_roles.append("bomber")
		if roles.has("shield"): expected_roles.append("shield")
		for role in expected_roles:
			var mob = roles[role]
			var player = field.player
			if role == "shield":
				mob.guard_rest = 3.0 # Exercise the attack animation outside the defensive stance.
			var tag := "%s / %s" % [mob.species,role]
			var required := [&"idle",&"walk",&"attack",&"hurt",&"death",&"heavy" if mob.boss or mob.charger else &"cast"]
			for clip in required:
				var present: bool = mob.motion.has_clip(clip)
				_check(present,tag+" "+str(clip))
				if present:
					var count: int = mob.motion.clips.get_frame_count(clip)
					var valid := count > 2
					for j in count:
						var tex: Texture2D = mob.motion.clips.get_frame_texture(clip,j)
						valid = valid and tex != null and tex.get_width() > 0 and tex.get_height() > 0
					_check(valid,tag+" 播放裁剪后的有效帧")
					_check(mob.motion.clips.get_animation_loop(clip) == (clip in [&"idle",&"walk"]),tag+" 循环类型")
					if clip in [&"idle",&"walk"]:
						var wraps := 0
						var previous := -1.0
						for frame in range(3*count+1):
							mob.motion.loop(clip,1.0/mob.motion.clips.get_animation_speed(clip))
							var now: float = mob.motion.loop_phase
							if now < previous: wraps += 1
							previous = now
						_check(wraps == 3,tag+" 循环三轮 "+str(clip))
			mob.position = player.position + Vector2(350,0)
			mob._physics_process(1.0/60.0)
			var first_frame: Texture2D = mob.art.texture
			mob._physics_process(0.1)
			_check(mob.motion.state == &"walk" and mob.art.texture != first_frame and not mob.art.flip_h,tag+" 行走推进帧")
			mob.position = player.position - Vector2(32,0)
			mob.pace = 1.0
			mob._physics_process(1.0/60.0)
			_check(mob.art.flip_h,tag+" 转向玩家")
			mob.hit_grace = 0.03
			mob._physics_process(0.02)
			_check(mob.motion.state == &"idle",tag+" 驻足时使用待机动作")
			mob.hit_grace = 0.0
			mob.next_heavy = mob.boss
			mob.pace = 0
			mob._physics_process(0.12)
			for wait_tick in 150:
				if mob.telegraph > 0: break
				mob._physics_process(1.0/60.0)
			var action: StringName = mob.swing_clip
			var windup := _shown(mob,action)
			_check(mob.motion.state == action and windup >= 0,tag+" 蓄力动作")
			var contact := -1
			for i in ceili(60 * mob.windup_time() / mob.attack_rate) + 3:
				var winding: bool = mob.telegraph > 0.0
				mob._physics_process(1.0/60.0)
				if winding and mob.telegraph == 0.0:
					contact = _shown(mob,action)
					break
			if mob.motion.has_clip(action):
				var marks: Dictionary = mob.motion.clips.get_meta("contact_frames",{})
				_check(contact >= 0 and contact == marks.get(String(mob.motion.strike_animation),-1),tag+" 打击判定与标记帧同步")
			mob._physics_process(1.0/60.0)
			_check((mob.motion.state == action and _shown(mob,action) >= contact) or (mob.rush_left > 0 and mob.motion.state == &"rush"),tag+" 命中后收势或接冲锋")
			if mob.boss: mob.expose_opening()
			mob.receive_hit(1,-1,0.0,false)
			mob._physics_process(0.08)
			_check(mob.motion.state == &"hurt" and _shown(mob,&"hurt") > 0,tag+" 受击打断")
			mob.receive_hit(mob.max_hp+1,-1,0.0,false)
			if mob.species == "apophis" and not mob.dead:
				_check(mob._transitioning(),tag+" 一阶段结束进入解封")
				for tick in 300:
					mob._physics_process(1.0/60.0)
					if not mob._transitioning(): break
				mob.receive_hit(mob.max_hp+1,-1,0.0,false)
			_check(mob.dead and not mob.is_in_group("fighter_targets") and mob.motion.state == &"death",tag+" 死亡立即退出战斗")
			await create_timer(0.38).timeout
			_check(is_instance_valid(mob) and _shown(mob,&"death") > 0,tag+" 倒地动作推进")
			await create_timer(0.85).timeout
			_check(not is_instance_valid(mob),tag+" 倒地播完移除")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(journey.records_path): DirAccess.remove_absolute(journey.records_path)
	print("[MOTION] failures=",failures)
	quit(1 if failures else 0)
