extends Control

const FONT = preload("res://arena/ui_font.tres")
const WINDOW = preload("res://art/ui/iron/window.tres")
const GOLD := Color("#ffcd7e")
const PAPER := Color("#ece6da")
const CLEAR := Color("#6db8a3")
const UNSEEN := Color("#8493a1")
const FOE := Color("#ff8978")
const RUSH := Color("#ffc17a")
const INK := Color("#17222b")
const PLAYER := Color("#e7fff4")
const Diver := preload("res://world/tide_diver.gd")
const Evasion := preload("res://world/trap_evasion.gd")
var cells: Array[Vector2i] = []
var labels: Array[String] = []
var edges: Array[Vector2i] = []
var exits: Array[Node2D] = []
var town_id := -1
var boss_id := -1
var secondary_title := "元素首领"
var element_id := -1
var aid_id := -1
var low := Vector2i.ZERO
var high := Vector2i.ZERO
@onready var hud = get_parent()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure(site: String, room_exits: Array[Node2D]) -> void:
	exits = room_exits
	if site == Journey.TOWER:
		queue_redraw()
		return
	if Journey.TOWNS.has(site):
		var sites := Journey.TOWNS.keys()
		town_id = sites.find(site)
		for i in range(sites.size()):
			var info: Dictionary = Journey.TOWNS[sites[i]]
			cells.append(info.cell)
			labels.append(info.short)
			for gate in info.gates:
				_link(i,sites.find(gate[1]))
	else:
		var info: Dictionary = Journey.DUNGEONS[Journey.dungeon]
		cells.assign(info.cells)
		labels.assign(info.rooms)
		boss_id = info.boss_room
		element_id = info.get("element_room",info.get("guardian_room",-1))
		secondary_title = info.guardian.boss if info.has("guardian") else "元素首领"
		aid_id = info.count.find(0)
		for i in range(cells.size()):
			for target in Journey.neighbors(i).values():
				_link(i,target)
	low = cells[0]
	high = cells[0]
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	queue_redraw()

func _link(a: int,b: int) -> void:
	var edge := Vector2i(mini(a,b),maxi(a,b))
	if edge not in edges:
		edges.append(edge)

func _text(at: Vector2, message: String, px: int, color: Color, width := -1.0) -> void:
	draw_string(FONT,at,message,HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func _map_feet(feet: Vector2, area: Rect2) -> Vector2:
	var bounds: Rect2 = hud.player.floor_bounds
	var uv := ((feet-bounds.position)/bounds.size).clamp(Vector2.ZERO,Vector2.ONE)
	return area.position+uv*area.size

func _room_view(area: Rect2, enemies: Array[Node]) -> void:
	var floor_box := area.grow(-5)
	draw_rect(area,Color("#14242b"))
	draw_rect(area,Color("#646165"),false,1)
	for i in range(1,4):
		var x := floor_box.position.x+floor_box.size.x*i/4
		draw_line(Vector2(x,area.position.y+1),Vector2(x,area.end.y-1),Color("#253339"),1)
	for hazard in get_tree().get_nodes_in_group(Evasion.WARNING_GROUP):
		var ring := PackedVector2Array()
		for i in 24:
			var edge: Vector2 = hazard.global_position+hazard.radius*Vector2.from_angle(i*TAU/24)
			ring.append(_map_feet(edge,floor_box))
		ring.append(ring[0])
		draw_polyline(ring,Color("#ffac6ed9"),1.5,true)
	for gate in exits:
		var door := _map_feet(gate.global_position,floor_box)
		var edge := Vector2(gate.way).orthogonal()*3
		if gate.way.x: door.x = area.position.x if gate.way.x < 0 else area.end.x
		else: door.y = area.position.y if gate.way.y < 0 else area.end.y
		draw_line(door-edge,door+edge,GOLD if gate.guided else UNSEEN,2.5)
	for cover in get_tree().get_nodes_in_group("dungeon_cover"):
		var corner := _map_feet(cover.global_position-cover.HALF,floor_box)
		var end := _map_feet(cover.global_position+cover.HALF,floor_box)
		var footprint := Rect2(corner,end-corner)
		draw_rect(footprint,Color("#697175"))
		draw_line(corner,Vector2(end.x,corner.y),Color("#a1a198"),1)
	for cart in get_tree().get_nodes_in_group("rolling_mine_carts"):
		if cart.is_queued_for_deletion(): continue
		var front: Vector2 = cart.global_position+Vector2(signf(cart.speed)*cart.HALF.x,0)
		var stop := _map_feet(front+Vector2(cart.projected_travel(cart.speed),0),floor_box)
		draw_line(_map_feet(front,floor_box),stop,cart.RAIL_INK,1.5,true)
		draw_line(stop-Vector2(0,2),stop+Vector2(0,2),cart.RAIL_INK,1.5,true)
	for supply in get_tree().get_nodes_in_group("dungeon_supplies"):
		if supply.is_queued_for_deletion(): continue
		var point := _map_feet(supply.global_position,floor_box)
		draw_line(point-Vector2(3,0),point+Vector2(3,0),supply.JADE,2)
		draw_line(point-Vector2(0,3),point+Vector2(0,3),supply.JADE,2)
	for wire in get_tree().get_nodes_in_group("hunting_wires"):
		var span := Vector2(0,wire.HALF.y)
		draw_line(_map_feet(wire.global_position-span,floor_box),_map_feet(wire.global_position+span,floor_box),wire.TWINE,2,true)
	for keeper in get_tree().get_nodes_in_group("active_briar_buds"):
		var bud := _map_feet(keeper.patch.global_position,floor_box)
		draw_line(bud,_map_feet(keeper.tip,floor_box),keeper.LEAF,1.5,true)
		draw_circle(bud,2.5,keeper.GOLD)
	for loom in get_tree().get_nodes_in_group("star_looms"):
		var front: Vector2 = loom.global_position+Vector2(0,lerpf(loom.from_y,loom.to_y,loom.progress))
		var side := Vector2(loom.SPAN,0)
		draw_line(_map_feet(front-side,floor_box),_map_feet(front+side,floor_box),loom.VIOLET,2,true)
	for mob in enemies:
		if mob is Diver and is_instance_valid(mob.grate):
			var grid := _map_feet(mob.grate.global_position,floor_box)
			for x in [-3,0,3]:
				draw_line(grid+Vector2(x-1,2),grid+Vector2(x+1,-2),Diver.FOAM,1,true)
			if mob.dive!=Diver.Dive.READY:
				var target := _map_feet(mob.landing,floor_box)
				draw_arc(target,4,0,TAU,16,Diver.FOAM,1.5,true)
		if mob.charger and mob.telegraph > 0:
			var start := _map_feet(mob.global_position,floor_box)
			var end := _map_feet(mob.global_position+mob.rush_warning_vector(),floor_box)
			if start.distance_to(end) > 2:
				draw_line(start,end,RUSH,1.6,true)
				var tick := start.direction_to(end).orthogonal()*2.5
				draw_line(end-tick,end+tick,RUSH,1.5,true)
	for mob in enemies:
		var dot := _map_feet(mob.global_position+Vector2(mob.pull_x,0),floor_box)
		if mob.boss:
			var diamond := PackedVector2Array([dot+Vector2.UP*5,dot+Vector2.RIGHT*5,dot+Vector2.DOWN*5,dot+Vector2.LEFT*5])
			draw_colored_polygon(diamond,GOLD)
			draw_circle(dot,2,FOE)
		else:
			draw_circle(dot,3.4,INK)
			draw_circle(dot,2.5,FOE)
		if enemies.size() == 1: draw_arc(dot,6.5,0,TAU,24,GOLD,1.3,true)
	var at := _map_feet(hud.player.global_position,floor_box)
	var arrow := PackedVector2Array([at+Vector2(hud.player.facing*5,0),at+Vector2(-hud.player.facing*3,-3),at+Vector2(-hud.player.facing*3,3)])
	draw_colored_polygon(arrow,PLAYER)
	draw_polyline(arrow+PackedVector2Array([arrow[0]]),Color("#28685d"),1,true)

func _draw_tower() -> void:
	var enemies := get_tree().get_nodes_in_group("fighter_targets")
	var big: bool = hud.map_open
	var panel := Rect2(210,122,540,240) if big else Rect2(745,12,199,125)
	draw_style_box(WINDOW,panel)
	var at := panel.position
	_text(at+Vector2(18,25),"无尽之塔 · 第 %d 层" % Journey.tower_floor,16,GOLD)
	var radar := Rect2(at+Vector2(18,37),Vector2(panel.size.x-36,128 if big else 50))
	_room_view(radar,enemies)
	var status := "东门登塔  /  西门结算" if enemies.is_empty() else "守敌 %d" % enemies.size()
	_text(at+Vector2(19,195 if big else 108),status,14,PAPER)
	if big:
		_text(at+Vector2(19,221),"个人最高 %d 层       第 2 层起，每 3 层迎战守门人" % Journey.tower_best,14,GOLD)
	else:
		_text(at+Vector2(152,24),"M",13,PAPER)

func _draw() -> void:
	if hud.map_place == Journey.TOWER and not hud.help_open:
		_draw_tower()
		return
	if cells.is_empty() or hud.help_open:
		return
	var big: bool = hud.map_open
	var town := town_id >= 0
	var current: int = town_id if town else Journey.room
	var quest_node := -1
	var quest_text := ""
	var quest_symbol := "!"
	var stage := Journey.forge_quest
	if stage == Journey.ForgeQuest.AVAILABLE and town:
		quest_node = Journey.TOWNS.keys().find(Journey.ARTISAN)
		quest_text = "可接委托   ·   到工匠广场找凯莉"
	elif stage == Journey.ForgeQuest.ACTIVE:
		quest_text = "凯莉的委托   ·   前往余烬熔炉，取得机械牛来的炉芯"
		if town: quest_node = Journey.TOWNS.keys().find(Journey.SELECT)
		elif hud.map_place == Journey.FORGE_SCENE: quest_node = boss_id
	elif stage == Journey.ForgeQuest.READY:
		quest_symbol = "?"
		quest_text = "炉芯已取得   ·   返回工匠广场，交给凯莉"
		if town: quest_node = Journey.TOWNS.keys().find(Journey.ARTISAN)
	var panel := Rect2(188,94,584,290) if big else Rect2(745,12,199,125)
	draw_style_box(WINDOW,panel)
	var header: String = ("赫顿街区导览" if town else "副本地图") if big else hud.stage_name
	if big and not town:
		header = "%s   ·   已探索 %d / %d" % [Journey.DUNGEONS[Journey.dungeon].title,hud.visited_rooms.size(),cells.size()]
	_text(panel.position+Vector2(20,21),header,14,GOLD)
	_text(panel.position+Vector2(panel.size.x-61,21),"M  继续" if big else "M  展开",12,PAPER)
	var bounty: Dictionary = Journey.BOUNTIES[Journey.dungeon]
	if big and not town:
		var notice := "悬赏达成 · 翻牌加领 %d 金币" % Journey.bounty_value(Journey.difficulty) if Journey.bounty_met else "悬赏 · %s  /  %s" % [labels[bounty.room],bounty.task]
		_text(panel.position+Vector2(20,43),notice,14,GOLD)
	var enemies: Array[Node] = []
	if not town: enemies = get_tree().get_nodes_in_group("fighter_targets")
	var fighting := not enemies.is_empty()
	if fighting and not big:
		_room_view(Rect2(panel.position+Vector2(18,33),Vector2(163,55)),enemies)
		var caption: String = enemies[0].title if enemies.size() == 1 else "敌人  %d" % enemies.size()
		_text(panel.position+Vector2(20,109),caption,12,GOLD if enemies.size() == 1 else FOE)
		draw_string(FONT,panel.position+Vector2(106,109),"金币  %d" % Journey.gold,HORIZONTAL_ALIGNMENT_RIGHT,74,11,PAPER)
		return
	var area := Rect2(panel.position+Vector2(68,56),panel.size-Vector2(136,121)) if big else Rect2(panel.position+Vector2(25,49),panel.size-Vector2(50,77))
	if fighting:
		area = Rect2(panel.position+Vector2(53,58),Vector2(255,150))
		var inset := Rect2(panel.position+Vector2(361,97),Vector2(193,72))
		_text(inset.position-Vector2(0,12),hud.stage_name,14,GOLD)
		_room_view(inset,enemies)
		_text(Vector2(inset.position.x,inset.end.y+20),"白箭玩家　红点敌人　线冲锋　圈险区",12,PAPER,inset.size.x)
		if enemies.size() == 1:
			_text(Vector2(inset.position.x,inset.end.y+40),"剩余  "+enemies[0].title,12,GOLD,inset.size.x)
	var steps := Vector2(high-low)
	var spacing := Vector2(minf(area.size.x/maxf(steps.x,1),140 if big else 42),minf(area.size.y/maxf(steps.y,1),68 if big else 20))
	var base := area.get_center() - steps*spacing*0.5
	var points: Array[Vector2] = []
	var box_size := Vector2(64,25) if big else Vector2(17,9)
	var known: Dictionary = {}
	if big and not town: known[bounty.room] = true
	for i in range(cells.size()):
		points.append(base+Vector2(cells[i]-low)*spacing)
		if town or i in hud.visited_rooms:
			known[i] = true
	for edge in edges:
		if not town and edge.x not in hud.visited_rooms and edge.y not in hud.visited_rooms:
			continue
		known[edge.x] = true
		known[edge.y] = true
		draw_line(points[edge.x],points[edge.y],Color("#75857f"),2)
	for i in known:
		var center: Vector2 = points[i]
		var tile := Rect2(center-box_size*0.5,box_size)
		var reached: bool = town or i in hud.visited_rooms
		var ink := CLEAR if i in hud.cleared_rooms else UNSEEN
		draw_rect(tile,Color("#294a46") if reached else Color("#1a2630"))
		draw_rect(tile,GOLD if i == current else ink,false,2 if i == current else 1)
		if i in [aid_id,boss_id,element_id]:
			var badge := tile.position+Vector2(3,2) if big else center
			if i in [boss_id,element_id]:
				draw_colored_polygon(PackedVector2Array([badge+Vector2.UP*4,badge+Vector2.RIGHT*4,badge+Vector2.DOWN*4,badge+Vector2.LEFT*4]),Color("#fe8d82"))
			else:
				draw_line(badge-Vector2(3,0),badge+Vector2(3,0),CLEAR,2)
				draw_line(badge-Vector2(0,3),badge+Vector2(0,3),CLEAR,2)
		if big:
			var label: String = labels[i] if reached else (secondary_title if i == element_id else "首领房" if i == boss_id else "补给房" if i == aid_id else "未探索")
			if not town and i==bounty.room: label = labels[i]
			_text(Vector2(center.x-48,center.y+5),label,13,PAPER,96)
			if not town and i==bounty.room:
				var flag := tile.position+Vector2(0,-6)
				draw_rect(Rect2(flag-Vector2(5,6),Vector2(15,15)),Color("#302329"))
				_text(flag+Vector2(-4,6),"赏",13,CLEAR if Journey.bounty_met else GOLD)
		if i == current:
			var bounds: Rect2 = hud.player.floor_bounds
			var uv: Vector2 = ((hud.player.position-bounds.position)/bounds.size).clamp(Vector2.ZERO,Vector2.ONE)
			var marker := tile.position+Vector2(2,2)+uv*(box_size-Vector2(4,4))
			if big: marker.y = tile.end.y-3
			draw_circle(marker,2.5 if big else 1.8,Color.WHITE)
		if i == quest_node:
			var badge := tile.position+Vector2(tile.size.x+2,-2)
			var tint := Color("#99e7ae") if stage == Journey.ForgeQuest.READY else GOLD
			draw_circle(badge,8 if big else 5,Color("#282027"))
			draw_string(FONT,badge+Vector2(-7,5 if big else 3),quest_symbol,HORIZONTAL_ALIGNMENT_CENTER,14,15 if big else 10,tint)
	if not big:
		_text(panel.position+Vector2(20,panel.size.y-14),"城镇导览" if town else "探索  %d / %d" % [hud.visited_rooms.size(),cells.size()],11,PAPER)
		draw_string(FONT,panel.position+Vector2(77,panel.size.y-14),"金币  %d" % Journey.gold,HORIZONTAL_ALIGNMENT_RIGHT,panel.size.x-96,11,GOLD)
	if big:
		if not quest_text.is_empty():
			_text(panel.position+Vector2(0,panel.size.y-42),quest_text,15,GOLD,panel.size.x)
		var legend := "金框  当前位置       白点  角色位置" if town else "金框  当前房间     青框  已清场     ◆  首领     +  补给"
		_text(panel.position+Vector2(0,panel.size.y-19),legend,14,PAPER,panel.size.x)
