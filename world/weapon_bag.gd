extends Control

const Weapons := preload("res://world/weapons.gd")
const FONT := preload("res://arena/ui_font.tres")
const FRAME := preload("res://art/ui/iron/window.tres")
const BUTTON := preload("res://art/ui/enter_normal.png")
const HOVER := preload("res://art/ui/enter_hover.png")
const EQUIP := Rect2(582,384,119,35)
const CLOSE := Rect2(678,71,35,27)
const GOLD := Color("#efd198")
const TEXT := Color("#f5ebe0")
const MUTED := Color("#b9adad")
var selected := 0
var failed := false
var shortcut_opens := true

func _ready() -> void:
	name = "WeaponBag"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func _slot(i: int) -> Rect2:
	return Rect2(248+(i%5)*98,120+floori(i/5.0)*98,68,68)

func _move_horizontal(step: int) -> void:
	var first := selected - selected % 5
	selected = wrapi(selected+step,first,mini(first+5,Weapons.ITEMS.size()))
	failed = false

func open_at(index: int) -> void:
	selected = index
	failed = false
	get_tree().paused = true
	show()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if Journey.changing: return
	if not visible:
		if not shortcut_opens or get_tree().paused or not event.is_action_pressed("weapon_bag"): return
		open_at(Journey.equipped_weapon)
	else:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("weapon_bag"):
			hide()
			get_tree().paused = false
		elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
			_move_horizontal(-1)
		elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
			_move_horizontal(1)
		elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			if selected >= 5: selected -= 5
			failed = false
		elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			if selected < 5: selected = mini(selected+5,Weapons.ITEMS.size()-1)
			failed = false
		elif event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
			_equip()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var point: Vector2 = make_input_local(event).position
			if CLOSE.has_point(point):
				hide()
				get_tree().paused = false
			elif EQUIP.has_point(point):
				_equip()
			else:
				for i in Weapons.ITEMS.size():
					if _slot(i).has_point(point):
						selected = i
						failed = false
						break
	get_viewport().set_input_as_handled()
	queue_redraw()

func _equip() -> void:
	if selected == 0 or Journey.weapon_rank(selected) > 0:
		failed = not Journey.equip_weapon(selected)

func _exit_tree() -> void:
	if visible: get_tree().paused = false

func _text(at: Vector2, value: String, px: int, tint: Color) -> void:
	draw_string(FONT,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#120f1b93"))
	draw_style_box(FRAME,Rect2(216,54,527,412))
	_text(Vector2(245,93),"武器背包",23,GOLD)
	_text(Vector2(390,92),"当前装备   "+Weapons.ITEMS[Journey.equipped_weapon].name,16,TEXT)
	_text(Vector2(687,92),"×",22,GOLD)
	for i in Weapons.ITEMS.size():
		var box := _slot(i)
		Weapons.draw_icon(self,box,i)
		if i > 0 and Journey.weapon_rank(i) == 0:
			draw_rect(box,Color("#131523b0"))
		if i == selected: draw_rect(box.grow(3),GOLD,false,2)
		if i == Journey.equipped_weapon:
			draw_rect(Rect2(box.position+Vector2(0,47),Vector2(68,20)),Color("#17251edb"))
			_text(box.position+Vector2(15,62),"装备中",12,Color("#add79e"))
		var title: String = Weapons.ITEMS[i].name
		draw_string(FONT,box.position+Vector2(-11,89),title,HORIZONTAL_ALIGNMENT_CENTER,90,14,TEXT)
	draw_line(Vector2(247,317),Vector2(709,317),Color("#67594d"))
	var rank := Journey.weapon_rank(selected)
	var entry: Dictionary = Weapons.ITEMS[selected]
	var owned := selected == 0 or rank > 0
	var heading: String = entry.name
	if rank > 0: heading += "   %d 阶" % rank
	_text(Vector2(246,345),heading,21,entry.tint)
	var finds := int(Journey.records.get_value("abyss_loot",entry.key,0))
	if finds > 0: _text(Vector2(582,345),"深渊掉落 ×%d" % finds,14,GOLD)
	var detail: String = entry.moves
	if selected > 0:
		detail += "伤害 +%d%%" % Weapons.bonus(maxi(rank,1))
	_text(Vector2(246,374),detail,16,TEXT)
	if selected > 0:
		var source := "深渊派对掉落"
		if selected <= Journey.DUNGEONS.size():
			source += " / %s翻牌" % Journey.DUNGEONS[selected-1].title
		_text(Vector2(246,399),source,14,MUTED)
		if rank > 0:
			var upgrade := "已达最高阶" if rank == Journey.TIERS.size() else "%s难度可提升至 %d 阶" % [Journey.TIERS[rank].name,rank+1]
			_text(Vector2(246,420),upgrade,13,MUTED)
	draw_texture_rect(HOVER if owned and EQUIP.has_point(get_local_mouse_position()) else BUTTON,EQUIP,false,Color.WHITE if owned else MUTED)
	var caption := "装备中" if selected == Journey.equipped_weapon else ("装备" if owned else "未获得")
	draw_string(FONT,EQUIP.position+Vector2(0,24),caption,HORIZONTAL_ALIGNMENT_CENTER,EQUIP.size.x,16,GOLD)
	_text(Vector2(246,447),"存档失败，请重试" if failed else "W A S D 选择     J 装备     B / Esc 关闭",13,MUTED)
