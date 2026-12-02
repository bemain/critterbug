class_name Framing extends Node3D
## Dark grass blades at the left and right edges of the frame and blurred dark leaves at its bottom corners, fixed to
## the camera like the framing of the W1-W3 references. Add it as a child of the camera. They are laid out again
## whenever the camera's view changes shape, so they stay at the frame's edges whatever the window's shape.

const PIECES := "res://assets/painted/%s.webp"
const BLADE_COLOUR := Color(0.13, 0.2, 0.2)
## Per piece: image, side (-1 left, 1 right), height as a share of the frame's, how far it reaches past the frame's
## edge as a share of its width, its middle's height above the frame's bottom as a share of its height, whether it
## is a blade (tinted dark) or a leaf (drawn as painted, over the blades).
const LAYOUT := [
	["tall2", -1.0, 0.62, 0.22, 0.45, true],
	["tall3", -1.0, 0.48, 0.4, 0.45, true],
	["tall1", 1.0, 0.56, 0.24, 0.45, true],
	["front", -1.0, 0.42, 0.38, 0.42, false],
	["front", 1.0, 0.3, 0.38, 0.42, false],
]
## How far in front of the camera they hang; any distance inside the near plane's reach works.
const DEPTH := 1.0

var _pieces: Array[MeshInstance3D] = []
var _aspects: Array[float] = []
## The frame's size at DEPTH that the pieces were last laid out for.
var _frame := Vector2.ZERO


func _ready() -> void:
	for spec in LAYOUT:
		var tex: Texture2D = load(PIECES % spec[0])
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_fog = true
		m.no_depth_test = true
		m.render_priority = 9 if spec[5] else 10
		if spec[5]:
			m.albedo_color = BLADE_COLOUR
		var q := QuadMesh.new()
		q.material = m
		var node := MeshInstance3D.new()
		node.mesh = q
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aspects.append(float(tex.get_width()) / tex.get_height())
		add_child(node)
		_pieces.append(node)


func _process(_delta: float) -> void:
	var camera := get_parent() as Camera3D
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / size.y
	var span := 2.0 * DEPTH * tan(deg_to_rad(camera.fov) / 2.0)
	var frame := Vector2(span * aspect, span) if camera.keep_aspect == Camera3D.KEEP_HEIGHT else Vector2(span, span / aspect)
	if frame.is_equal_approx(_frame):
		return
	_frame = frame
	for i in LAYOUT.size():
		var spec: Array = LAYOUT[i]
		var node := _pieces[i]
		var height: float = frame.y * spec[2]
		var piece := Vector2(height * _aspects[i], height)
		(node.mesh as QuadMesh).size = piece
		var side: float = spec[1]
		node.position = Vector3(side * (frame.x / 2.0 - piece.x * spec[3]), -frame.y / 2.0 + height * spec[4], -DEPTH)
		node.scale.x = side
