extends "res://_selftest/journey_route.gd"

var hero
var dummy
var guide
var hud

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _wait_step(wanted: int, limit := 50) -> bool:
	for i in limit:
		if guide.step == wanted: return true
		await physics_frame
	return guide.step == wanted

func _approach(gap := 66, lane := 0) -> void:
	hero.position = dummy.position-Vector2(gap,lane)
	hero.facing = 1

func _previous_lesson() -> void:
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F6
		key.keycode = KEY_F6
		key.shift_pressed = true
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()

func _practice_scoop(gap: int) -> void:
	await _frames(95)
	_approach(gap)
	_tap(KEY_J)
	_expect(await _wait_step(1),"普攻真正打中木桩")
	_tap(KEY_2)
	_expect(await _wait_step(2) and dummy.airborne,"捞斩实际挑空才提示收招")

func _run() -> void:
	await process_frame
	route = root.get_node("Journey")
	change_scene_to_file(route.TRAINING)
	await scene_changed
	hero = current_scene.player
	dummy = current_scene.dummy
	guide = current_scene.get_node("ComboPractice")
	hud = current_scene.hud
	_expect(guide.lesson==-1 and hud.objective.is_empty(),"默认可自由练习")
	_tap(KEY_F6)
	_expect(guide.lesson==0 and hud.objective.contains("跑攻") and is_inf(dummy.attack_clock),"F6 开始指导，木桩暂停自动反击")
	_approach(85,60)
	_key(KEY_SHIFT,true)
	_key(KEY_D,true)
	await _frames(3)
	_tap(KEY_J)
	await _frames(2)
	_key(KEY_D,false)
	_key(KEY_SHIFT,false)
	_tap(KEY_J)
	await _frames(80)
	_expect(guide.step==0 and hud.objective.contains("未命中") and hud.objective.contains("疾跑"),"错线挥空不能得分，提示重新疾跑命中木桩")
	_approach(115)
	_key(KEY_SHIFT,true)
	_key(KEY_D,true)
	await _frames(3)
	_tap(KEY_J)
	_expect(await _wait_step(1),"跑攻必须实际命中")
	_key(KEY_D,false)
	_key(KEY_SHIFT,false)
	_tap(KEY_J)
	_expect(await _wait_step(2),"追刺真实命中后进入上挑步骤")
	_tap(KEY_Z)
	_expect(await _wait_step(3) and hud.objective.contains("完成"),"同一套内挑空才完成跑攻练习")
	await _frames(60)
	_tap(KEY_F6)
	_approach()
	_tap(KEY_Z)
	_expect(await _wait_step(1),"第二套从实际挑空开始")
	_tap(KEY_F1)
	await _frames(10)
	_tap(KEY_F6)
	_expect(paused and guide.lesson==1 and guide.step==1,"帮助页冻结练习，不会误换招")
	_tap(KEY_ESCAPE)
	await _frames(60)
	_expect(guide.step==0 and hud.objective.contains("收招前"),"等上挑收势落地后才抓不算连续")
	_key(KEY_F,true)
	await _frames(22)
	_expect(dummy.pull_active and guide.step==0,"直接抓到木桩不能跳过上挑")
	_key(KEY_F,false)
	await _frames(90)
	_approach()
	_tap(KEY_Z)
	_expect(await _wait_step(1),"重新起手可重试")
	_key(KEY_F,true)
	_expect(await _wait_step(2) and dummy.pull_active,"抓稳后才提示松键")
	_key(KEY_F,false)
	_expect(await _wait_step(3) and not dummy.pull_active and not is_zero_approx(dummy.spit_speed),"木桩真正被抛出才标记完成")
	await _frames(85)
	_tap(KEY_F6)
	_approach()
	_tap(KEY_Z)
	_expect(await _wait_step(1),"空中追斩要求先挑空")
	_tap(KEY_SPACE)
	_expect(await _wait_step(2),"追跳成功后提示空斩")
	await _frames(4)
	_tap(KEY_J)
	_expect(await _wait_step(3),"空中首斩已命中木桩")
	_tap(KEY_J)
	_expect(await _wait_step(4),"回斩命中后完成第三套")
	await _frames(65)
	_approach()
	_tap(KEY_Z)
	_expect(await _wait_step(1) and not hud.objective.contains("完成"),"完成后重新起手即可再练同一套")
	_tap(KEY_F6)
	await _frames(90)
	_approach(55)
	_tap(KEY_7)
	_expect(await _wait_step(1),"拔刀横扫实际命中木桩")
	_tap(KEY_Z)
	_expect(await _wait_step(2),"趁收势取消接上挑")
	_key(KEY_H,true)
	_tap(KEY_Z)
	_expect(await _wait_step(3) and dummy.pull_active,"裂波斩接住浮空木桩")
	_key(KEY_H,false)
	_tap(KEY_A)
	_expect(await _wait_step(4) and dummy.spit_speed<0 and hud.objective.contains("完成"),"反向抛投完成第四套")
	_tap(KEY_F6)
	await _frames(100)
	_approach(51)
	for step in [1,2,3]:
		_tap(KEY_J)
		_expect(await _wait_step(step,90),"三刀练习确认第 %d 刀实际命中" % step)
	_tap(KEY_SPACE)
	_expect(await _wait_step(4) and hero.lift_speed < hero.jump_speed*0.8,"普攻最后一刀挑空后可取消收招低跳")
	_tap(KEY_J)
	_expect(await _wait_step(5) and hud.objective.contains("完成"),"低空追斩真正命中才完成第五套")
	_tap(KEY_F6)
	_expect(guide.lesson==5 and hud.objective.contains("满月反抛"),"第六套练习满月反抛")
	var tested_forward := false
	for side in [1,1,-1]:
		await _frames(90)
		_approach(48*side)
		hero.facing = side
		_tap(KEY_6)
		_expect(await _wait_step(1),"月光回挑命中木桩后才进入追加步骤")
		_tap(KEY_6)
		_expect(await _wait_step(2),"满月斩再次将木桩挑空")
		_key(KEY_H,true)
		_tap(KEY_Z)
		_key(KEY_H,false)
		_expect(await _wait_step(3) and dummy.pull_active,"裂波斩抓稳才提示反抛")
		var expected_key := "A" if side==1 else "D"
		_expect(hud.objective.contains("点 "+expected_key),"按抓取朝向给出实际反抛键")
		if side==1 and not tested_forward:
			tested_forward = true
			_expect(await _wait_step(0) and hud.objective.contains("向前抛") and dummy.spit_speed>0,"抛向正面立即提示原因，允许原地重新起手")
		else:
			_tap(KEY_A if side==1 else KEY_D)
			_expect(await _wait_step(4) and signf(dummy.spit_speed)==-side and hud.objective.contains("完成"),"木桩实际反向飞出才完成")
	_tap(KEY_F6)
	_expect(hud.objective.contains("捞斩砸地"),"F6 切到捞斩砸地")
	await _practice_scoop(65)
	_tap(KEY_1)
	await _frames(3)
	_expect(guide.step==2 and not hud.objective.contains("完成"),"下斩起手不会提前判为砸地")
	_expect(await _wait_step(3) and not dummy.airborne and hud.objective.contains("完成"),"木桩真正撞地后完成")
	await _practice_scoop(65)
	hero.position.y += 65
	_tap(KEY_1)
	await _frames(65)
	_expect(guide.step==0 and hud.objective.contains("下斩未砸落"),"木桩自然落地与下斩击落分别判定")
	_tap(KEY_F6)
	_tap(KEY_Q)
	await _practice_scoop(55)
	_expect(hero.buff_left>0,"开启血之狂暴后，双刀普攻也能起手")
	_key(KEY_F,true)
	_expect(await _wait_step(3) and dummy.pull_active,"捞斩后实际抓稳")
	_key(KEY_F,false)
	_expect(await _wait_step(4) and hero.throw_released and hud.objective.contains("完成"),"真正抛出后完成接抓")
	_tap(KEY_Q)
	_tap(KEY_F6)
	await _frames(90)
	_approach(55)
	_tap(KEY_J)
	_expect(await _wait_step(1),"怒气练习先从普攻开始")
	_tap(KEY_U)
	for i in 60:
		await physics_frame
		if hero.eruption_tick_left>0: break
	_expect(dummy.airborne and guide.step==1,"怒气首段挑起仍需等待末段")
	_expect(await _wait_step(2) and hero.eruption_tick_left==0,"喷发末段才开放追跳")
	_tap(KEY_SPACE)
	_expect(await _wait_step(3),"怒气后追跳")
	await _frames(4)
	_tap(KEY_J)
	_expect(await _wait_step(4) and hud.objective.contains("完成"),"怒气后实际空斩命中才完成")
	_tap(KEY_F6)
	await _frames(80)
	_approach(158,28)
	_key(KEY_E,true)
	_expect(await _wait_step(1,100) and dummy.pull_active,"聚敌练习等木桩吸到身前")
	_key(KEY_E,false)
	_expect(await _wait_step(2) and hero.cut_connected,"松 E 后终结斩确实命中")
	_key(KEY_H,true)
	_tap(KEY_Z)
	_key(KEY_H,false)
	_expect(await _wait_step(3) and hero.wave_victim==dummy,"裂波斩在收招前接住木桩")
	_tap(KEY_A)
	_expect(await _wait_step(4) and dummy.spit_speed<0 and hud.objective.contains("完成"),"反向抛出后完成聚敌练习")
	_tap(KEY_F6)
	_expect(guide.lesson==-1 and hud.objective.is_empty() and is_finite(dummy.attack_clock),"循环回自由练习并恢复自动反击")
	_previous_lesson()
	_expect(guide.lesson==guide.LESSONS.size()-1 and hud.objective.contains("聚敌反抛") and guide.step==0,"Shift+F6 从自由练习倒选最后一套")
	_previous_lesson()
	_expect(hud.objective.contains("怒气追斩"),"可连续倒选")
	_tap(KEY_F6)
	_tap(KEY_F6)
	await _frames(85)
	_tap(KEY_F7)
	await _frames(2)
	var rim = dummy.art.get_child(-1)
	_expect(dummy.has_super_armor() and rim.visible and not dummy.attack_sway_enabled,"自由练习按 F7 点亮与副本相同的金边")
	_approach(55)
	_key(KEY_F,true)
	for i in 22:
		await physics_frame
		if hero.grip_resisted: break
	_expect(hero.grip_resisted and not dummy.pull_active,"霸体木桩抵抗抓取")
	_tap(KEY_K)
	_key(KEY_F,false)
	_expect(hero.action==&"dodge","修炼场可实按 K 练习抓取受阻后跳")
	await _frames(78)
	_approach(55)
	dummy.next_heavy = false
	_tap(KEY_P)
	for i in 40:
		await physics_frame
		if dummy.telegraph <= 0.12: break
	_key(KEY_H,true)
	for i in 18:
		await physics_frame
		if hero.can_riposte(): break
	_expect(hero.can_riposte() and not dummy.has_super_armor(),"精准格挡木桩轻击后出现可抓破绽")
	_key(KEY_H,false)
	_key(KEY_F,true)
	await _frames(18)
	_expect(hero.absorb_target==dummy and dummy.pull_active and not hero.grip_resisted,"破绽期间 F 真正抓住木桩")
	_key(KEY_F,false)
	await _frames(80)
	_tap(KEY_F6)
	_tap(KEY_F7)
	_expect(guide.lesson==0 and not dummy.has_super_armor(),"指导练习自动使用普通木桩，F7 不干扰练习")
	for i in guide.LESSONS.size(): _tap(KEY_F6)
	_expect(guide.lesson==-1 and dummy.has_super_armor(),"切回自由练习恢复先前的霸体设置")
	_tap(KEY_F7)
	_expect(not dummy.has_super_armor() and hud.objective.is_empty(),"再次按 F7 恢复普通木桩")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("[COMBO PRACTICE] failures=",failures)
	quit(1 if failures else 0)
