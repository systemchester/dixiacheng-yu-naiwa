@tool
extends Node2D

const FONT := preload("res://arena/ui_font.tres")
const NAMES := ["古木牙刃","熔心重剑","沉钟钩刃","陨星长锋","霜鸦太刀","赤莲焰剑","日冕圣剑","幽蝶短刃"]
const SPRITES: Array[Texture2D] = [
	preload("res://art/equipment/epic/drop/briar.png"),
	preload("res://art/equipment/epic/drop/cinder.png"),
	preload("res://art/equipment/epic/drop/tide.png"),
	preload("res://art/equipment/epic/drop/star.png"),
	preload("res://art/equipment/epic/drop/frost_raven.png"),
	preload("res://art/equipment/epic/drop/red_lotus.png"),
	preload("res://art/equipment/epic/drop/sun_crown.png"),
	preload("res://art/equipment/epic/drop/dusk_moth.png"),
]

@export_enum("古木牙刃","熔心重剑","沉钟钩刃","陨星长锋","霜鸦太刀","赤莲焰剑","日冕圣剑","幽蝶短刃") var weapon: int = 0:
	set(value):
		weapon = clampi(value,0,SPRITES.size()-1)
		queue_redraw()
@export var show_name := true:
	set(value):
		show_name = value
		queue_redraw()

func _draw() -> void:
	var sprite := SPRITES[weapon]
	var extent := sprite.get_size()
	draw_texture(sprite,Vector2(-extent.x*0.5,-extent.y+2).round())
	if not show_name: return
	var caption: String = NAMES[weapon]
	var width := ceilf(FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)+12
	var plate := Rect2(Vector2(-width*0.5,-extent.y-18).round(),Vector2(width,18))
	draw_rect(plate,Color("#171318ed"))
	draw_rect(plate,Color("#bdad92"),false,1)
	draw_string(FONT,plate.position+Vector2(0,13),caption,HORIZONTAL_ALIGNMENT_CENTER,width,12,Color("#ffbf64"))
