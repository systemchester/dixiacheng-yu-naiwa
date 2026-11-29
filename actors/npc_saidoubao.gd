extends "res://actors/town_npc.gd"

const NPC_NAME := "赛包豆"
const LINES: Array[String] = ["我是" + NPC_NAME, "你能救救我嘛", "十分感谢"]
const VOICES: Array[AudioStream] = [
	preload("res://art/saidoubao_voice/doubao1.mp3"),
	preload("res://art/saidoubao_voice/doubao2.mp3"),
	preload("res://art/saidoubao_voice/doubao3.mp3"),
]

func _ready() -> void:
	display_name = NPC_NAME
	dialogue = PackedStringArray(LINES)
	voices = VOICES.duplicate()
	super._ready()
