extends RefCounted

# The atlas cells use one foot pivot for the entire clip. A SpriteFrames resource
# lists only the selected frames, so a loop never visits padding or discarded poses.
var sprite: Sprite2D
var clips: SpriteFrames
var state: StringName
var loop_phase := 0.0
var resting_texture: Texture2D
var resting_offset: Vector2
var strike_action: StringName
var strike_animation: StringName

func _init(body: Sprite2D, species: String) -> void:
	sprite = body
	resting_texture = body.texture
	resting_offset = body.offset
	var path := "res://art/journey/motions/%s/actions.tres" % species
	if ResourceLoader.exists(path):
		clips = load(path) as SpriteFrames

func has_clip(action: StringName) -> bool:
	return clips != null and clips.has_animation(action) and clips.get_frame_count(action) > 0

func contact_phase(action: StringName) -> float:
	strike_action = action
	strike_animation = action
	var alternate := StringName(String(action) + "_alt")
	if has_clip(alternate) and randf() < 0.35:
		strike_animation = alternate
	if has_clip(strike_animation):
		var marks: Dictionary = clips.get_meta("contact_frames",{})
		if marks.has(String(strike_animation)):
			return (float(marks[String(strike_animation)]) + 0.25) / clips.get_frame_count(strike_animation)
	return 0.6

func melee_contact(fallback: Vector2, facing: int, phase: float) -> Vector2:
	var authored := contact_point(Vector2.INF, facing)
	if authored.is_finite(): return authored
	if not has_clip(strike_animation): return fallback
	var count := clips.get_frame_count(strike_animation)
	var index := clampi(floori(phase * count), 0, count - 1)
	var frame := clips.get_frame_texture(strike_animation, index) as AtlasTexture
	if not frame or frame.margin.size == Vector2.ZERO: return fallback
	# Packed poses share a foot pivot. Place the arc just inside the forward
	# edge of the striking pose, including extended weapons and gauntlets.
	var ink := Rect2(frame.margin.position - frame.get_size() * Vector2(0.5, 0.75), frame.region.size)
	var edge := ink.position + ink.size * Vector2(0.18, 0.48)
	edge.x *= -facing
	return sprite.to_global(edge)

# Authored in sprite pixels from the shared foot pivot, on the release pose facing left.
func contact_point(fallback: Vector2, facing: int) -> Vector2:
	if clips == null or not clips.has_meta("contact_points"): return fallback
	var origins: Dictionary = clips.get_meta("contact_points")
	if not origins.has(String(strike_animation)): return fallback
	var at: Vector2 = origins[String(strike_animation)]
	return sprite.to_global(Vector2(-facing * at.x, at.y))

func loop(action: StringName, delta: float) -> void:
	if state != action:
		loop_phase = 0.0
	if has_clip(action):
		loop_phase = fmod(loop_phase + delta * clips.get_animation_speed(action) / clips.get_frame_count(action), 1.0)
	pose(action,loop_phase)

func pose(action: StringName, progress: float) -> void:
	state = action
	var animation := strike_animation if action == strike_action else action
	if not has_clip(animation):
		sprite.texture = resting_texture
		sprite.offset = resting_offset
		return
	var count := clips.get_frame_count(animation)
	var frame := clampi(floori(progress * count),0,count-1)
	var texture := clips.get_frame_texture(animation,frame)
	sprite.texture = texture
	sprite.offset = Vector2(0,-0.25 * texture.get_height())
