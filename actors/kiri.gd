extends "res://actors/town_npc.gd"

var greetings: PackedStringArray
var reply := ""

func _ready() -> void:
	super._ready()
	greetings = dialogue.duplicate()

func _conversation() -> PackedStringArray:
	match Journey.forge_quest:
		Journey.ForgeQuest.AVAILABLE:
			return PackedStringArray([greetings[0],"这把枪一连射就发烫，得换枚耐热的炉芯。","去余烬熔炉，从机械牛来身上取一枚，怎么样？"])
		Journey.ForgeQuest.ACTIVE:
			return PackedStringArray(["我要的炉芯，在余烬熔炉深处。","打倒机械牛来，再带炉芯回来找我。"])
		Journey.ForgeQuest.READY:
			return PackedStringArray(["这股焦铁味……你找到炉芯了！","把它给我，报酬已经备好了。"])
	return greetings

func _input(event: InputEvent) -> void:
	if not is_inside_tree() or not _player_near() or Journey.changing: return
	if not talking and event.is_action_pressed("attack"):
		dialogue = _conversation()
		reply = ""
	var enter: bool = event is InputEventKey and event.pressed and not event.echo and (event.keycode in [KEY_ENTER,KEY_KP_ENTER] or event.physical_keycode in [KEY_ENTER,KEY_KP_ENTER])
	if enter and talking and line_index == dialogue.size()-1 and Journey.forge_quest in [Journey.ForgeQuest.AVAILABLE,Journey.ForgeQuest.READY]:
		get_viewport().set_input_as_handled()
		var accepting := Journey.forge_quest == Journey.ForgeQuest.AVAILABLE
		var error := Journey.accept_forge_quest() if accepting else Journey.deliver_forge_core()
		if error != OK:
			reply = "存档失败，按回车重试"
		else:
			reply = ""
			dialogue = PackedStringArray(["成交。拿到炉芯，就回工匠广场找我。"] if accepting else ["炉芯收到了。金币和药剂都给你装好了。"])
			_play_line(0)
		queue_redraw()
		return
	super._input(event)

func _on_voice_finished() -> void:
	if line_index == dialogue.size()-1 and Journey.forge_quest in [Journey.ForgeQuest.AVAILABLE,Journey.ForgeQuest.READY]:
		return
	super._on_voice_finished()

func _draw() -> void:
	super._draw()
	var stage := Journey.forge_quest
	if stage not in [Journey.ForgeQuest.AVAILABLE,Journey.ForgeQuest.READY]: return
	if not talking:
		var at := Vector2(0,TAG_Y-39)
		var tint := GOLD if stage == Journey.ForgeQuest.AVAILABLE else Color("#99e7ae")
		draw_colored_polygon(PackedVector2Array([at+Vector2(0,-14),at+Vector2(12,0),at+Vector2(0,14),at+Vector2(-12,0)]),Color("#302526"))
		draw_string(FONT,at+Vector2(-10,7),"!" if stage == Journey.ForgeQuest.AVAILABLE else "?",HORIZONTAL_ALIGNMENT_CENTER,20,20,tint)
	elif line_index == dialogue.size()-1:
		var text := "回车 接取" if stage == Journey.ForgeQuest.AVAILABLE else "回车 交付"
		text += "   ·   J 稍后"
		var reward := "报酬   %d 金币   /   恢复药剂 ×%d" % [Journey.COMMISSION_GOLD,Journey.COMMISSION_POTIONS]
		draw_style_box(preload("res://art/ui/iron/window.tres"),Rect2(-221,-269,278,60))
		draw_string(FONT,Vector2(-214,-244),reward,HORIZONTAL_ALIGNMENT_CENTER,264,15,GOLD)
		draw_string(FONT,Vector2(-214,-222),text if reply.is_empty() else reply,HORIZONTAL_ALIGNMENT_CENTER,264,14,TEXT)
