extends Control

const FONT := preload("res://arena/ui_font.tres")
const WINDOW := preload("res://art/ui/iron/window.tres")
const RAIL := preload("res://art/ui/iron/rail.tres")
const ENTRANCES := preload("res://art/journey/selection/entrances.webp")
var covers: Dictionary[int,Texture2D] = {}
const PAPER := Color("#f4e4c8")
const GOLD := Color("#e8bc72")
const MUTED := Color("#bdb4aa")
const BOARD := Vector2(792,286)
const CLOSE := Rect2(712,72,74,32)
@onready var hero = $"../../Actors/Player"
var near := false
var opened := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in range(4,Journey.DUNGEONS.size()):
		covers[index] = load(Journey.DUNGEONS[index].art)

func _process(_delta: float) -> void:
	var reachable: bool = Rect2(724,307,136,102).has_point(hero.position) and hero.elevation<=8
	if near!=reachable:
		near=reachable
		queue_redraw()
	visible = opened or not get_tree().paused

func _input(event: InputEvent) -> void:
	if Journey.changing: return
	if opened:
		var close_click: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and CLOSE.has_point(make_input_local(event).position)
		if close_click or event.is_action_pressed("ui_cancel") or event.is_action_pressed("attack"):
			opened=false
			get_tree().paused=false
	elif not get_tree().paused and near and event.is_action_pressed("attack"):
		opened=true
		get_tree().paused=true
	else: return
	get_viewport().set_input_as_handled()
	queue_redraw()

func _exit_tree() -> void:
	if opened: get_tree().paused=false

func _text(at: Vector2, words: String, px: int, ink: Color) -> void:
	draw_string(FONT,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func _draw() -> void:
	if not opened:
		draw_style_box(RAIL,Rect2(BOARD-Vector2(62,37),Vector2(124,37)))
		var caption := "J  查看悬赏" if near else "酒馆悬赏"
		draw_string(FONT,BOARD+Vector2(-58,-13),caption,HORIZONTAL_ALIGNMENT_CENTER,116,17,GOLD)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#120d16aa"))
	draw_style_box(WINDOW,Rect2(151,20,658,500))
	_text(Vector2(182,98),"月光酒馆悬赏",27,GOLD)
	draw_style_box(RAIL,CLOSE)
	_text(CLOSE.position+Vector2(10,22),"关闭 Esc",14,PAPER)
	_text(Vector2(183,125),"每次出征自动接取，达成后通关翻牌领取。",16,PAPER)
	var tile := ENTRANCES.get_size()/2
	for i in Journey.BOUNTIES.size():
		var bounty: Dictionary=Journey.BOUNTIES[i]
		var dungeon: Dictionary=Journey.DUNGEONS[i]
		var y := 131+i*40
		var row := Rect2(179,y,601,38)
		draw_style_box(RAIL,row)
		var pic := Rect2(186,y+4,77,30)
		var h := tile.x*pic.size.y/pic.size.x
		var crop := Vector2(i%2,floori(i/2.0))*tile+Vector2(0,(tile.y-h)/2)
		if i < 4:
			draw_texture_rect_region(ENTRANCES,pic,Rect2(crop,Vector2(tile.x,h)))
		else:
			draw_texture_rect(covers[i],pic,false)
		draw_rect(pic,GOLD,false,1)
		_text(Vector2(281,y+18),bounty.title,17,PAPER)
		_text(Vector2(389,y+18),"%s · %s" % [dungeon.title,dungeon.rooms[bounty.room]],14,GOLD)
		_text(Vector2(281,y+35),bounty.task,14,MUTED)
		draw_string(FONT,Vector2(632,y+31),"已兑付 %d 次" % Journey.bounty_claims(i),HORIZONTAL_ALIGNMENT_RIGHT,130,15,GOLD)
	_text(Vector2(186,503),"普通难度每项 80 金币，赏金随副本难度提高。",14,MUTED)
