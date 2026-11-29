extends Node2D

func _ready() -> void:
	var packed := load("res://arena/main.tscn") as PackedScene
	var main := packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	for t in get_tree().get_nodes_in_group("fighter_targets"):
		print("[GRP] member: ", t.name, " class=", t.get_class(), " pos=", t.global_position if t is Node2D else Vector2.ZERO)
	var player := main.get_node("Actors/Player")
	print("[GRP] player in group: ", player.is_in_group("fighter_targets"))
	get_tree().quit(0)
