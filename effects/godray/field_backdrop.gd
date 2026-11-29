@tool
extends Sprite2D

const RAY := preload("res://effects/godray/field_godray.gdshader")
const MASK := preload("res://effects/godray/T_GodRay_Mask01.png")
const NOISE := preload("res://effects/godray/T_TilingNoise02_M.png")

# Source and landing point in the painting's UV space, then light tint/strength.
# Sprite2D mirrors these UVs with the painting when a dungeon room flips.
const LIGHTS := {
	"home": [Vector4(0.89,0.15,0.65,0.96),Color("#ffe4a64d")],
	"street": [Vector4(0.97,-0.14,0.68,0.96),Color("#fff2c94f")],
	"artisan": [Vector4(0.49,-0.10,0.27,0.94),Color("#ffeac455")],
	"market": [Vector4(0.46,0.29,0.37,0.92),Color("#ffcc773b")],
	"port": [Vector4(0.74,-0.15,0.47,0.96),Color("#fff1c952")],
	"tavern": [Vector4(0.86,0.17,0.65,0.97),Color("#a1c7ff52")],
	"forest": [Vector4(0.69,-0.12,0.40,0.96),Color("#fff1b878")],
	"thunder_fir": [Vector4(0.85,-0.08,0.75,0.91),Color("#c8ecff42")],
	"forge": [Vector4(0.59,0.25,0.45,0.93),Color("#ffad5945")],
	"copper_foundry": [Vector4(0.55,0.28,0.59,0.82),Color("#ffb8673b")],
	"drain": [Vector4(0.88,0.10,0.66,0.94),Color("#85e8ff55")],
	"astral": [Vector4(0.76,0.18,0.53,0.96),Color("#dccbff55")],
	"shard_court": [Vector4(0.27,0.11,0.45,0.92),Color("#b3d4ff52")],
	"spiral_hall": [Vector4(0.66,0.08,0.49,0.90),Color("#9effee54")],
	"molten_throne": [Vector4(0.16,0.20,0.35,0.90),Color("#ff9c644a")],
}

var ray_material := ShaderMaterial.new()

func _ready() -> void:
	ray_material.shader = RAY
	ray_material.set_shader_parameter("mask_texture",MASK)
	ray_material.set_shader_parameter("noise_texture",NOISE)
	texture_changed.connect(_place_light)
	_place_light()

func _place_light() -> void:
	var key := texture.resource_path.get_file().get_basename() if texture else ""
	if not LIGHTS.has(key):
		material = null
		return
	var preset: Array = LIGHTS[key]
	ray_material.set_shader_parameter("beam_path",preset[0])
	ray_material.set_shader_parameter("beam_color",preset[1])
	material = ray_material
