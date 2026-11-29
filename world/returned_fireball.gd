extends "res://world/spell_bolt.gd"

const Spell := preload("res://world/elemental_spell.gd")

var flame: Sprite2D

func _ready() -> void:
	flame = Spell.sequence(self,Spell.Kind.FIREBALL,6,23,Spell.FPS,true)
	flame.position = Vector2(0,-41)
	flame.rotation = direction.angle()

func reflect() -> void:
	super.reflect()
	flame.rotation = direction.angle()

func _draw() -> void:
	draw_set_transform(Vector2(0,-41),direction.angle())
	draw_line(Vector2(-29,-4),Vector2(-8,-2),Color("#ffe9a2"),2)
	draw_line(Vector2(-24,5),Vector2(-11,3),Color("#ffc358"),2)

