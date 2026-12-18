class_name CreatureSprite extends Node3D
## A painted creature standing on a soft contact shadow. It shows one of five painted views (front, three-quarter
## front, profile, three-quarter back, back), picked by where the camera is from the way it faces; views 2 to 4 are
## mirrored for the camera's other side, which makes eight.
##
## A player's creature is made in code with their colour: it is recoloured in it, and where something hides it from the
## camera, a soft silhouette in that colour shows through. A critter's is a node in its scene with its [member kind]
## set: it keeps its painted colours and has no silhouette.

const SHADER := preload("res://src/world/creature.gdshader")
const SILHOUETTE_SHADER := preload("res://src/world/creature_silhouette.gdshader")
const PIECES := "res://assets/painted/%s.webp"
const LUMA := "res://assets/painted/band.json"

## How tall each creature stands in its front view, in units. The other views keep its scale per pixel, so it
## doesn't change size as it turns.
const HEIGHTS := {"drumback": 0.8, "squeezebox": 0.9, "tubabeetle": 1.0, "marimbug": 0.85, "hornmoth": 0.95, "snail": 1.7}
## The way each sheet paints its mirrored views (three-quarter front, profile, three-quarter back) heading: true for
## right. The band's sheets paint the first two heading left, and only Tubabeetle's three-quarter back heads left too.
const HEADS_RIGHT := {
	"drumback": [false, false, true],
	"squeezebox": [false, false, true],
	"tubabeetle": [false, false, false],
	"marimbug": [false, false, true],
	"hornmoth": [false, false, true],
	"snail": [true, true, true],
}
## Multiplies a sheet's colours, for one painted paler than the rest.
const TINTS := {"snail": Color(0.89, 0.87, 0.83)}
## How opaque the silhouette of a hidden creature is.
const SILHOUETTE_ALPHA := 0.5
## The contact shadow's width and length (along the way the creature faces), where it isn't [constant SHADOW_SIZE].
const SHADOW_SIZES := {"snail": Vector2(1.3, 2.2)}
const SHADOW_SIZE := Vector2(0.9, 0.7)
## How far ahead of its middle a long creature's card stands, so what its front half is in front of doesn't cover it.
const CARD_AHEAD := {"snail": 1.35}

static var _luma: Dictionary

## Which creature this is, a key of [constant HEIGHTS].
@export var kind: String

## The way the creature faces, on the ground plane. It starts facing its node's +Z.
var facing := Vector3.BACK

## The player's colour, or transparent for a critter.
var _colour: Color
var _views: Array[Texture2D] = []
var _masks: Array[Texture2D] = []
var _card := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _silhouette := ShaderMaterial.new()
var _view := -1


func _init(kind := "", colour := Color.TRANSPARENT) -> void:
	self.kind = kind
	_colour = colour


func _ready() -> void:
	facing = global_basis.z
	_material.shader = SHADER
	_material.set_shader_parameter("tint", TINTS.get(kind, Color.WHITE))
	for i in 5:
		_views.append(load(PIECES % ("%s%d" % [kind, i + 1])))
	if _is_players():
		_dress_for_player()
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0, 0.5, 0)
	_card.mesh = quad
	_card.position.z = CARD_AHEAD.get(kind, 0.0)
	_card.material_override = _material
	_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_card)
	add_child(_shadow())


func _is_players() -> bool:
	return _colour.a > 0.0


## Recolour the creature in its player's colour and give it its silhouette.
func _dress_for_player() -> void:
	if _luma.is_empty():
		_luma = JSON.parse_string(FileAccess.get_file_as_string(LUMA))
	for i in 5:
		_masks.append(load(PIECES % ("%s%d_m" % [kind, i + 1])))
	_material.set_shader_parameter("is_players", true)
	_material.set_shader_parameter("player", _colour)
	_material.set_shader_parameter("ref_luma", _luma[kind])
	_silhouette.shader = SILHOUETTE_SHADER
	_silhouette.render_priority = 1
	_silhouette.set_shader_parameter("colour", Color(_colour.lightened(0.15), SILHOUETTE_ALPHA))
	_material.next_pass = _silhouette


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_show_view_towards(camera.global_position)


## Show the view of the creature seen from [param eye].
func _show_view_towards(eye: Vector3) -> void:
	var to_eye := (eye - global_position) * Vector3(1, 0, 1)
	var angle := rad_to_deg(facing.signed_angle_to(to_eye, Vector3.UP))
	var view := clampi(roundi(absf(angle) / 45.0), 0, 4)
	if view != _view:
		_view = view
		_material.set_shader_parameter("tex", _views[view])
		if _is_players():
			_material.set_shader_parameter("mask", _masks[view])
			_silhouette.set_shader_parameter("tex", _views[view])
		var per_pixel: float = HEIGHTS[kind] / _views[0].get_height()
		_card.scale = Vector3(_views[view].get_width() * per_pixel, _views[view].get_height() * per_pixel, 1)
	# A negative angle means the camera is on the creature's right, so it sees it heading right.
	var flip: bool = view in [1, 2, 3] and (angle < 0.0) != HEADS_RIGHT[kind][view - 1]
	_material.set_shader_parameter("flip", flip)
	_silhouette.set_shader_parameter("flip", flip)


func _shadow() -> MeshInstance3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.03, 0.1, 0.1, 0.9))
	gradient.set_color(1, Color(0.03, 0.1, 0.1, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = Color(1, 1, 1, 0.5)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = -1
	var plane := PlaneMesh.new()
	plane.size = SHADOW_SIZES.get(kind, SHADOW_SIZE)
	plane.material = material
	var shadow := MeshInstance3D.new()
	shadow.mesh = plane
	shadow.position.y = 0.015
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shadow
