class_name BackLayer extends MeshInstance3D
## An area's glowing back layer: a painted picture that stands ahead of the camera wherever it looks, drawn at the far
## plane (back_layer.gdshader), so it fills only what lies past the ground's edge.

const SHADER := preload("res://src/world/props/back_layer.gdshader")
## How far ahead of the camera it stands, how tall it is, and how deep its foot is sunk, in units. Distance only sets
## where it shows on screen, since it's drawn behind everything.
const DISTANCE := 11.0
const HEIGHT := 7.0
const SINK := 1.05

@export var picture: Texture2D = preload("res://assets/painted/back3.webp")
@export var tint := Color(0.9, 0.95, 0.95)


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(HEIGHT * picture.get_width() / picture.get_height(), HEIGHT)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tex", picture)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("foot", SINK / HEIGHT)
	# First among the transparent pieces, so glows in front of it draw over it.
	m.render_priority = -1
	quad.material = m
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# It's moved every frame, so it must never be culled by where it was.
	extra_cull_margin = 16384.0


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var forward := (-camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	var flat := camera.global_position * Vector3(1, 0, 1)
	global_position = flat + forward * DISTANCE + Vector3(0, HEIGHT * 0.5 - SINK, 0)
	look_at(flat + Vector3(0, global_position.y, 0), Vector3.UP, true)
