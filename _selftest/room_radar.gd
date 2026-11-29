extends "res://_selftest/journey_route.gd"

# Run with the normal renderer at the project's logical viewport size.
const COMPACT := Rect2(768,50,153,45)
const EXPANDED := Rect2(554,196,183,62)
const FOE := Color("#ff8978")
const GOLD := Color("#ffcd7e")
const HERO := Color("#e7fff4")

func _near(im: Image, point: Vector2, ink: Color, radius := 2) -> bool:
	var center := Vector2i(point.round())
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var pixel := im.get_pixel(center.x+x,center.y+y)
			if absf(pixel.r-ink.r)+absf(pixel.g-ink.g)+absf(pixel.b-ink.b) < 0.15: return true
	return false

func _screen_image() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	await process_frame
	root.size = Vector2i(960,540)
	route = root.get_node("Journey")
	route.records = ConfigFile.new()
	route.records_path = OS.get_temp_dir().path_join("dnf_radar_%d.cfg" % OS.get_process_id())
	route.room = 1
	change_scene_to_file(route.DUNGEONS[1].scene)
	await scene_changed
	var field = current_scene
	var hero = field.player
	var bounds: Rect2 = hero.floor_bounds
	var mobs := get_nodes_in_group("fighter_targets")
	var last = mobs[2]
	var hero_uv := Vector2(0.13,0.78)
	var last_uv := Vector2(0.72,0.23)
	hero.position = bounds.position+hero_uv*bounds.size
	for i in mobs.size():
		mobs[i].set_physics_process(false)
		mobs[i].position = bounds.position+bounds.size*Vector2(0.23+i*0.08,0.6)
	last.position = bounds.position+last_uv*bounds.size
	var image := await _screen_image()
	_expect(_near(image,COMPACT.position+hero_uv*COMPACT.size,HERO) and _near(image,COMPACT.position+last_uv*COMPACT.size,FOE),"小地图实际像素对应玩家和怪物的房内坐标")
	var charger = mobs[3]
	var pillar = get_nodes_in_group("dungeon_cover")[1]
	charger.position = pillar.position-Vector2(131,0)
	hero.position = pillar.position-Vector2(64,0)
	charger.pace = 0
	charger._physics_process(0.01)
	image = await _screen_image()
	var impact_uv: Vector2 = (pillar.position-Vector2(34,0)-bounds.position)/bounds.size
	var end := COMPACT.position+impact_uv*COMPACT.size
	_expect(charger.telegraph > 0 and _near(image,end,Color("#ffc17a")) and not _near(image,end+Vector2(8,0),Color("#ffc17a")),"冲锋预警线实际绘制到柱前接触点")
	hero.position = bounds.position+hero_uv*bounds.size
	for mob in mobs:
		if mob != last: mob.receive_vent_hit(mob.hp)
	var stale := COMPACT.position+last_uv*COMPACT.size
	last.pull_x = 0.13*bounds.size.x
	last.air_elevation = 82
	last_uv.x += 0.13
	image = await _screen_image()
	var marker := COMPACT.position+last_uv*COMPACT.size
	_expect(_near(image,marker,FOE) and _near(image,marker+Vector2(6,0),GOLD) and not _near(image,stale,FOE),"最后一敌有金圈，吸附和浮空时显示新落脚点")
	_tap(KEY_M)
	image = await _screen_image()
	var big_marker := EXPANDED.position+last_uv*EXPANDED.size
	_expect(paused and _near(image,big_marker,FOE) and _near(image,big_marker+Vector2(6,0),GOLD),"展开的迷宫图同时保留当前房间敌情")
	_tap(KEY_ESCAPE)
	last.pull_x = 0
	last.air_elevation = 0
	last.position = hero.position+Vector2(60,0)
	last.hp = 1
	hero.facing = 1
	_tap(KEY_J)
	for i in 40: await physics_frame
	image = await _screen_image()
	_expect(field.living == 0 and not _near(image,marker+Vector2(6,0),GOLD) and not _near(image,COMPACT.position+hero_uv*COMPACT.size,HERO),"实按 J 清场后自动恢复路线图")
	route.room = route.DUNGEONS[3].boss_room
	change_scene_to_file(route.DUNGEONS[3].scene)
	await scene_changed
	for mob in get_nodes_in_group("fighter_targets"):
		mob.set_physics_process(false)
		if mob.boss:
			mob.position = current_scene.player.floor_bounds.get_center()
	image = await _screen_image()
	_expect(_near(image,COMPACT.get_center(),FOE) and _near(image,COMPACT.get_center()+Vector2(0,-3),GOLD),"首领实际绘制为金色菱形")
	unload_current_scene()
	root.get_node("Music").stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if FileAccess.file_exists(route.records_path): DirAccess.remove_absolute(route.records_path)
	print("[RADAR] failures=",failures)
	quit(1 if failures else 0)
