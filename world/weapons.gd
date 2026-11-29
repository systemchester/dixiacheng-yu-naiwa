extends RefCounted

# The array follows dungeon order after the starter. Save files use the stable item keys.
const ITEMS := [
	{"key":"starter","name":"修炼短剑","moves":"基础武器","skills":[],"tint":Color("#b8b2ac")},
	{"key":"briar","name":"古木牙刃","moves":"J 普攻","skills":[&"basic"],"tint":Color("#a6da85")},
	{"key":"cinder","name":"熔心重剑","moves":"上挑、崩山击、后跳斩震波、破军下劈","skills":[&"rise",&"slam",&"backstep_cut",&"charge_finish"],"tint":Color("#ffb05e")},
	{"key":"tide","name":"沉钟钩刃","moves":"F 噬魂之手、E 噬魂封魔斩","skills":[&"soul_hand",&"soul_grasp"],"tint":Color("#83dedc")},
	{"key":"star","name":"陨星长锋","moves":"L 十字斩、R 崩山裂地斩","skills":[&"cross",&"earth_crush"],"tint":Color("#cba9f6")},
	{"key":"frost_raven","name":"霜鸦太刀","moves":"J 普攻、Z 上挑","skills":[&"basic",&"rise"],"tint":Color("#a6d9ff")},
	{"key":"red_lotus","name":"赤莲焰剑","moves":"L 十字斩、I 崩山击","skills":[&"cross",&"slam"],"tint":Color("#ff9a79")},
	{"key":"sun_crown","name":"日冕圣剑","moves":"Z 上挑、R 崩山裂地斩","skills":[&"rise",&"earth_crush"],"tint":Color("#ffdc80")},
	{"key":"dusk_moth","name":"幽蝶短刃","moves":"J 普攻、F 噬魂之手","skills":[&"basic",&"soul_hand"],"tint":Color("#e4a6ef")},
]
const STARTER_BLADE := [Vector2(11,20),Vector2(12,17),Vector2(24,6),Vector2(22,12),Vector2(14,20)]
const EPIC_ICONS := {
	"briar":preload("res://art/equipment/epic/icon/briar.png"),
	"cinder":preload("res://art/equipment/epic/icon/cinder.png"),
	"tide":preload("res://art/equipment/epic/icon/tide.png"),
	"star":preload("res://art/equipment/epic/icon/star.png"),
	"frost_raven":preload("res://art/equipment/epic/icon/frost_raven.png"),
	"red_lotus":preload("res://art/equipment/epic/icon/red_lotus.png"),
	"sun_crown":preload("res://art/equipment/epic/icon/sun_crown.png"),
	"dusk_moth":preload("res://art/equipment/epic/icon/dusk_moth.png"),
}

static func bonus(rank: int) -> int:
	return 15 + (rank-1)*5 if rank > 0 else 0

static func draw_icon(canvas: CanvasItem, rect: Rect2, index: int) -> void:
	var unit := rect.size.x / 32.0
	var tint: Color = ITEMS[index].tint
	canvas.draw_rect(rect,Color("#171921"))
	canvas.draw_rect(rect,tint.darkened(0.45),false,maxf(1,unit))
	if EPIC_ICONS.has(ITEMS[index].key):
		canvas.draw_texture_rect(EPIC_ICONS[ITEMS[index].key],rect,false)
		return
	var blade := PackedVector2Array()
	for p: Vector2 in STARTER_BLADE:
		blade.append(rect.position+p*unit)
	canvas.draw_colored_polygon(blade,tint.darkened(0.16))
	canvas.draw_line(rect.position+Vector2(12,19)*unit,rect.position+Vector2(23,8)*unit,tint.lightened(0.50),unit*1.5)
	canvas.draw_line(rect.position+Vector2(5,27)*unit,rect.position+Vector2(12,20)*unit,Color("#935b38"),3*unit)
	canvas.draw_line(rect.position+Vector2(8,17)*unit,rect.position+Vector2(16,24)*unit,Color("#ddbd84"),2*unit)
	canvas.draw_circle(rect.position+Vector2(5,27)*unit,1.7*unit,tint)
