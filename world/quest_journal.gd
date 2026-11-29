extends Control

const FONT := preload("res://arena/ui_font.tres")
const FRAME := preload("res://art/ui/iron/window.tres")
const BUTTON := preload("res://art/ui/enter_normal.png")
const GOLD := Color("#f1cb84")
const INK := Color("#f3ead9")
const MUTED := Color("#c5b7a7")
const LINE := Color("#78624c")
const STATES := ["可交付","进行中","可接取","未解锁","已完成"]
const TINT := {"可交付":Color("#ffd67c"),"进行中":Color("#8fd6db"),"可接取":Color("#cbe3a4"),"未解锁":Color("#a69e99"),"已完成":Color("#b4ac9a")}
const ROWS := 7
const CLOSE := Rect2(813,57,40,31)
const PREV := Rect2(107,413,52,32)
const NEXT := Rect2(308,413,52,32)
const ACTION := Rect2(651,397,170,40)
var giver := ""
var entries: Array[String] = []
var selected := 0
var feedback := ""

func _ready() -> void:
	name = "QuestJournal"
	add_to_group(&"town_quest_journal")
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func open_for(person: String) -> void:
	if visible or Journey.changing or get_tree().paused: return
	giver = person
	entries.clear()
	if giver.is_empty():
		for state: String in STATES:
			for id: String in TownQuests.JOBS:
				if TownQuests.status(id) == state: entries.append(id)
	else:
		for id: String in TownQuests.JOBS:
			if TownQuests.JOBS[id].giver == giver: entries.append(id)
	if entries.is_empty(): return
	selected = 0
	if not giver.is_empty() and TownQuests.status(entries[0]) == "已完成":
		selected = entries.size()-1
	feedback = ""
	get_tree().paused = true
	show()
	queue_redraw()

func _close() -> void:
	hide()
	get_tree().paused = false

func _exit_tree() -> void:
	if visible: get_tree().paused = false

func _choose(index: int) -> void:
	selected = clampi(index,0,entries.size()-1)
	feedback = ""

func _act() -> void:
	if giver.is_empty(): return
	var id := entries[selected]
	var state := TownQuests.status(id)
	if state not in ["可接取","可交付"]: return
	if TownQuests.transact(id,giver) != OK:
		feedback = "未能保存，请重试"
	else:
		feedback = "已领取报酬" if state == "可交付" else "已接取委托"

func _row(slot: int) -> Rect2:
	return Rect2(107,113+42*slot,253,38)

func _input(event: InputEvent) -> void:
	if not visible:
		if get_tree().paused or Journey.changing or not event.is_action_pressed("quest_journal"): return
		open_for("")
	elif event.is_action_pressed("quest_journal") or event.is_action_pressed("ui_cancel"):
		_close()
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_choose(selected-1)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_choose(selected+1)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_choose(selected-ROWS)
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_choose(selected+ROWS)
	elif event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
		_act()
	elif event is InputEventMouseButton and event.pressed:
		var at: Vector2 = make_input_local(event).position
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _choose(selected-1)
			MOUSE_BUTTON_WHEEL_DOWN: _choose(selected+1)
			MOUSE_BUTTON_LEFT:
				if CLOSE.has_point(at): _close()
				elif PREV.has_point(at): _choose(selected-ROWS)
				elif NEXT.has_point(at): _choose(selected+ROWS)
				elif ACTION.has_point(at): _act()
				else:
					for i in ROWS:
						var index := selected-selected%ROWS+i
						if index < entries.size() and _row(i).has_point(at):
							_choose(index)
							break
	get_viewport().set_input_as_handled()
	queue_redraw()

func _text(x: int,y: int,value: String,px: int,color: Color) -> void:
	draw_string(FONT,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if entries.is_empty(): return
	var id := entries[selected]
	var job: Dictionary = TownQuests.JOBS[id]
	var person: Array = TownQuests.PEOPLE[job.giver]
	var state := TownQuests.status(id)
	var first := selected-selected%ROWS
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0c0c17a0"))
	draw_style_box(FRAME,Rect2(78,37,803,443))
	_text(107,84,"冒险委托" if giver.is_empty() else person[0]+"的委托",24,GOLD)
	_text(826,83,"×",23,MUTED)
	draw_line(Vector2(106,99),Vector2(849,99),LINE)
	draw_line(Vector2(381,113),Vector2(381,438),LINE)
	for slot in mini(ROWS,entries.size()-first):
		var index := first+slot
		var box := _row(slot)
		var list_id := entries[index]
		var tag := TownQuests.status(list_id)
		if index == selected:
			draw_rect(box,Color("#574331"))
			draw_rect(box,LINE,false,1)
		_text(int(box.position.x)+10,int(box.position.y)+25,TownQuests.JOBS[list_id].title,16,INK)
		_text(305,int(box.position.y)+25,tag,14,TINT[tag])
	if entries.size() > ROWS:
		_text(122,434,"◀",16,GOLD)
		_text(201,434,"%d / %d" % [floori(float(first)/ROWS)+1,ceili(float(entries.size())/ROWS)],15,MUTED)
		_text(322,434,"▶",16,GOLD)
	_text(404,150,job.title,25,GOLD)
	_text(405,179,"%s   ·   %s" % [person[0],person[1]],16,MUTED)
	draw_multiline_string(FONT,Vector2(405,219),job.brief,HORIZONTAL_ALIGNMENT_LEFT,423,17,3,INK)
	draw_line(Vector2(404,280),Vector2(833,280),LINE)
	_text(405,308,"目标",16,GOLD)
	_text(461,308,job.objective,16,INK)
	_text(405,342,"%s    %d / %d" % [state,clampi(TownQuests.progress(id),0,job.count),job.count],16,TINT[state])
	_text(405,373,"报酬    %d 金币  ·  恢复药水 ×%d" % [job.gold,job.potions],16,GOLD)
	if not feedback.is_empty():
		_text(405,422,feedback,16,GOLD)
	elif state == "未解锁":
		_text(405,422,"前置委托：《%s》" % TownQuests.JOBS[job.previous].title,15,MUTED)
	elif giver.is_empty() and state in ["可交付","可接取"]:
		_text(405,422,"前往%s，向%s%s。" % [person[1],person[0],"交付" if state == "可交付" else "接取"],15,MUTED)
	if not giver.is_empty() and state in ["可交付","可接取"]:
		draw_texture_rect(BUTTON,ACTION,false)
		draw_string(FONT,ACTION.position+Vector2(0,26),"J  领取报酬" if state == "可交付" else "J  接取委托",HORIZONTAL_ALIGNMENT_CENTER,ACTION.size.x,17,GOLD)
	_text(108,460,"W / S 选择    A / D 翻页    Esc 关闭",13,MUTED)
