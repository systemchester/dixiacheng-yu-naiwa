extends Control

const FONT := preload("res://arena/ui_font.tres")
const RAIL := preload("res://art/ui/iron/rail.tres")
const GOLD := Color("#f3cd85")
const Diver := preload("res://world/tide_diver.gd")
const INK := Color("#211c23")
const WARD := Color("#c6c1ff")
const FOCUS_TIME := 2.4
var hero: CharacterBody2D
var hud: Control
var focus: Node2D
var focus_left := 0.0
var hit_frame := -1
var plates: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _range_to(mob: Node2D) -> float:
	var offset := (mob.global_position+Vector2(mob.pull_x,0)-hero.global_position)*Vector2(1,2)
	return offset.length()

func hit(mob: Node2D) -> void:
	if mob.dead or mob.boss: return
	var frame := Engine.get_physics_frames()
	if frame == hit_frame and is_instance_valid(focus) and not focus.dead and _range_to(focus) <= _range_to(mob): return
	hit_frame = frame
	focus = mob
	focus_left = FOCUS_TIME

func _process(delta: float) -> void:
	var enemies := get_tree().get_nodes_in_group("fighter_targets")
	if not is_instance_valid(focus) or focus not in enemies:
		focus = null
		focus_left = 0.0
	if not get_tree().paused: focus_left = maxf(0,focus_left-delta)
	if focus_left <= 0:
		var nearest := 170.0
		var next: Node2D
		for mob in enemies:
			if mob.boss: continue
			var distance := _range_to(mob)
			if mob == focus: distance -= 16  # Keep the panel steady when two fighters trade places.
			if distance < nearest:
				next = mob
				nearest = distance
		focus = next
	plates.clear()
	if not hud.map_open and not hud.help_open:
		for mob in enemies:
			var cue: bool = mob.parry_cue_active()
			if not mob.art.visible: continue
			var caption: String = "H 招架" if cue else mob.tell_text()
			var warded: bool = mob._is_warded()
			var guard_phase: bool = mob.species == "relic_guard"
			if caption.is_empty() and not warded and mob != focus and mob.hp == mob.max_hp and not guard_phase: continue
			var height := float(mob.get_meta("hit_height"))+13.0 if mob.boss or mob.body_size_multiplier != 1.0 or mob.species == "clockwork" else 86.0
			if mob is Diver and mob.dive in [Diver.Dive.SWIM,Diver.Dive.RISE]: height = 32
			var anchor: Vector2 = mob.get_global_transform_with_canvas()*(mob.art.position+Vector2(0,-height))
			plates.append({"mob":mob,"at":anchor,"text":caption,"warded":warded,"parry_cue":cue,
				"guard_phase":guard_phase,"priority":2 if guard_phase or not caption.is_empty() else (1 if mob == focus else 0)})
		plates.sort_custom(func(a,b):
			if a.priority == b.priority: return a.mob.get_instance_id() < b.mob.get_instance_id()
			return a.priority > b.priority)
		var occupied: Array[Rect2] = [Rect2(744,6,211,132)]
		if hud.combo_time > 0 and hud.combo > 1: occupied.append(Rect2(770,140,176,93))
		for plate in plates:
			var width := maxf(38,ceilf(FONT.get_string_size(plate.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+12)
			var extent := Vector2(width+(8 if plate.warded else 0),6 if plate.text.is_empty() else 24)
			if plate.guard_phase:
				extent = Vector2(maxf(width,118),26 if plate.text.is_empty() else 43)
			plate.rect = _place(plate.at,extent,occupied)
			occupied.append(plate.rect.grow(2))
	queue_redraw()

func _place(anchor: Vector2, extent: Vector2, occupied: Array[Rect2]) -> Rect2:
	var natural := anchor-Vector2(extent.x/2,extent.y)
	var rect := Rect2(Vector2.ZERO,extent)
	# Near the top edge, fan down into the playfield once the rows above are full.
	for row in range(plates.size()+3):
		var baseline := clampf(natural.y,108,size.y-extent.y-90)
		for y in ([-row*26,row*26] if row else [0]):
			for shift in [0,-1,1]:
				var point := Vector2(natural.x+float(shift)*(extent.x+4),baseline+float(y))
				rect.position = point.clamp(Vector2(4,108),size-extent-Vector2(4,90)).round()
				if not occupied.any(func(other: Rect2): return rect.intersects(other)):
					return rect
	return rect

func _draw() -> void:
	if hud.map_open or hud.help_open: return
	for plate in plates:
		if not is_instance_valid(plate.mob) or plate.mob.dead: continue
		var rect: Rect2 = plate.rect
		var foot := Vector2(rect.get_center().x,rect.end.y)
		if foot.distance_to(plate.at) > 6:
			draw_line(foot,plate.at,Color("#201b1ada"),3,true)
			draw_line(foot,plate.at,Color("#e5cba699"),1,true)
	for plate in plates:
		if not is_instance_valid(plate.mob) or plate.mob.dead: continue
		var mob: Node2D = plate.mob
		var rect: Rect2 = plate.rect
		if plate.guard_phase:
			_draw_guard_phase(mob,rect,plate.text,plate.parry_cue)
			continue
		var ink: Color = Color("#ddfcff") if plate.parry_cue else mob.tell_color()
		var bar := Rect2(rect.position.x+2,rect.end.y-5,rect.size.x-4,4)
		if not String(plate.text).is_empty():
			draw_rect(rect,Color("#201b20e8"))
			draw_string(FONT,rect.position+Vector2(0,15),plate.text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,14,ink)
		draw_rect(bar.grow(1),GOLD if mob == focus else INK)
		draw_rect(bar,Color("#472928"))
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*mob.hp/float(mob.max_hp),bar.size.y)),Color("#e6886c"))
		if plate.warded:
			var p := bar.position+Vector2(3,1)
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*4,p+Vector2.DOWN*5,p+Vector2.LEFT*4]),WARD)
	if is_instance_valid(focus) and not focus.dead and hud.boss_max_hp == 0:
		_draw_focus()

func _draw_guard_phase(mob: Node2D, rect: Rect2, tell: String, parry: bool) -> void:
	var ink := Color("#ff9d90") if mob.guard_absorbs else Color("#95efad")
	var label := "回血·反伤" if mob.guard_absorbs else "可以攻击"
	draw_rect(rect,Color("#171a20ed"))
	draw_rect(rect,Color("#987c54"),false,1)
	var top := rect.position + Vector2(5,15)
	if not tell.is_empty():
		draw_string(FONT,top,tell,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x-10,13,Color("#ddfcff") if parry else mob.tell_color())
		top.y += 17
	draw_string(FONT,top,label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,ink)
	draw_string(FONT,top,"%.1f s" % (ceilf(mob.guard_remaining*10)/10),HORIZONTAL_ALIGNMENT_RIGHT,rect.size.x-10,13,ink)
	var rail := Rect2(rect.position.x+5,rect.end.y-7,rect.size.x-10,4)
	draw_rect(rail,Color("#514852"))
	draw_rect(Rect2(rail.position,Vector2(roundf(rail.size.x*mob.guard_remaining/mob.guard_duration),rail.size.y)),ink)

func _draw_focus() -> void:
	draw_style_box(RAIL,Rect2(16,46,237,50))
	var portrait := Rect2(23,52,38,37)
	var texture: Texture2D = focus.motion.resting_texture
	var pixels := texture.get_size()
	var crop := minf(pixels.x,pixels.y)*0.72
	draw_rect(portrait,INK)
	draw_texture_rect_region(texture,portrait,Rect2((pixels.x-crop)*0.5,0,crop,crop))
	draw_rect(portrait,GOLD,false,1)
	draw_string(FONT,Vector2(70,68),focus.title,HORIZONTAL_ALIGNMENT_LEFT,113,15,Color("#fff1d2"))
	draw_string(FONT,Vector2(176,68),"%d/%d" % [focus.hp,focus.max_hp],HORIZONTAL_ALIGNMENT_RIGHT,64,13,GOLD)
	var bar := Rect2(71,76,168,7)
	draw_rect(bar.grow(1),Color("#ad895e"))
	draw_rect(bar,Color("#372228"))
	var fill := Rect2(bar.position,Vector2(bar.size.x*focus.hp/float(focus.max_hp),bar.size.y))
	draw_rect(fill,Color("#b43a43"))
	draw_rect(Rect2(fill.position,Vector2(fill.size.x,2)),Color("#ed8668"))
