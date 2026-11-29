extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")
var knight
var field_size: Vector2
var wake := ColorRect.new()
var wake_material := ShaderMaterial.new()

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4319
	var mesh_builder := SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := maxi(16,ceili(field_size.x/51.0))
	for i in count:
		var near := i%3==0
		var curl := i%5==0
		var at := Vector2((i+rng.randf())*(field_size.x+300)/count,
			rng.randf_range(-45,field_size.y-12) if near else rng.randf_range(-180,45))
		var speed := rng.randf_range(265,350) if near else rng.randf_range(150,240)
		var length_px := rng.randf_range(78,138) if near else rng.randf_range(52,96)
		var motion := Color(speed/400.0,length_px/150.0,rng.randf_range(4,13)/15.0,rng.randf())
		for layer in 3:
			if layer==1 and not near: continue
			if layer==2 and not (near or curl): continue
			var steps := 1 if layer==2 else 12
			for j in range(5 if layer==1 else 0,steps):
				for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
					mesh_builder.set_color(motion)
					mesh_builder.set_uv(Vector2((j+corner.x)/steps,(layer*2+int(curl))*4+corner.y))
					mesh_builder.add_vertex(Vector3(at.x,at.y,0))
	var wind := MeshInstance2D.new()
	wind.mesh = mesh_builder.commit()
	wind.mesh.custom_aabb = AABB(Vector3(-170,-215,-1),Vector3(field_size.x+340,field_size.y+270,2))
	wind.texture = preload("res://art/pixelfx/relic_gust.webp")
	var stream := ShaderMaterial.new()
	stream.shader = preload("res://effects/wind_stream.gdshader")
	stream.set_shader_parameter("span",field_size.x+300)
	stream.set_shader_parameter("started",PixelFX.seconds)
	wind.material = stream
	add_child(wind)
	wake.size = Vector2(160,110)
	wake.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wake_material.shader = preload("res://effects/wind_wake.gdshader")
	wake.material = wake_material
	add_child(wake)
	wake.hide()

func _physics_process(_delta: float) -> void:
	wake.visible = knight.rush_left > 0.0
	if not wake.visible: return
	wake.position = to_local(knight.global_position)-Vector2(158 if knight.aim.x>0 else 2,104)
	wake_material.set_shader_parameter("travel",knight.WIND_RUSH_REACH-knight.rush_left*knight.rush_speed)
	wake_material.set_shader_parameter("facing",knight.aim.x)
