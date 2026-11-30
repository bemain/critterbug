class_name PaintedGround extends MeshInstance3D
## An area's painted floor: the ground shader (moss tiles, a cobbled path, a fade into mist past the walkable edge)
## and painted pieces laid flat over it: moss patches, leaves, twigs, and strips of cobble edge that break up the line
## where the path meets the moss.
##
## The flat pieces write no depth, so they can't z-fight; they're drawn in a fixed order instead (moss, then edge
## strips, then leaves and twigs), and before any other transparent thing on the ground, such as an exit's glow.
## They're laid out from a fixed seed, so an area looks the same every visit.

const FLAT_SHADER := preload("res://src/world/ground/painted_flat.gdshader")
const PIECES := "res://assets/painted/%s.webp"
const MAX_PATH_POINTS := 64
## Path points sent to the shader are about this far apart.
const PATH_STEP := 1.0
const EDGE_IMAGES: Array[String] = ["edge1", "edge2", "edge3", "edge5"]
const EDGE_LENGTH := 4.5
## Moss patches and leaves along the path, per unit of its length, and their distance from its middle.
const PATH_MOSS_PER_UNIT := 1.9
const PATH_MOSS_REACH := Vector2(1.1, 3.0)
const PATH_LEAVES_PER_UNIT := 4.0
const PATH_LEAVES_REACH := 2.2
## Clusters (a moss patch with leaves and now and then a twig) per square unit of walkable ground, near the path and
## anywhere else.
const CLUSTERS_NEAR_PATH := 0.7
const NEAR_PATH_REACH := Vector2(1.1, 3.4)
const CLUSTERS_ELSEWHERE := 0.06

## The line the cobbled path follows, in world space.
@export var path: Path3D
## The rectangle the band can walk in, in world x and z. The ground fades into mist just past it.
@export var walkable := Rect2(-12, -12, 24, 24)
@export var layout_seed := 1

var _rng := RandomNumberGenerator.new()
## Image name -> the transforms of its pieces.
var _pieces := {}
var _textures := {}


func _ready() -> void:
	var m := get_active_material(0) as ShaderMaterial
	m.set_shader_parameter("walkable", Vector4(walkable.position.x, walkable.position.y, walkable.end.x, walkable.end.y))
	var points := _path_points()
	var padded := points.duplicate()
	padded.resize(MAX_PATH_POINTS)
	m.set_shader_parameter("path_points", padded)
	m.set_shader_parameter("path_count", points.size())
	_rng.seed = layout_seed
	if path:
		_along_path()
	_clusters_elsewhere()
	for image: String in _pieces:
		add_child(_multimesh(image, _pieces[image]))


## The path's middle line as points about PATH_STEP apart, at most MAX_PATH_POINTS of them.
func _path_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	if not path or path.curve.point_count < 2:
		return points
	var length := path.curve.get_baked_length()
	var count := clampi(ceili(length / PATH_STEP) + 1, 2, MAX_PATH_POINTS)
	for i in count:
		var at := path.global_transform * path.curve.sample_baked(length * i / (count - 1))
		points.append(Vector2(at.x, at.z))
	return points


func _along_path() -> void:
	var curve := path.curve
	var length := curve.get_baked_length()
	for i in roundi(length * PATH_MOSS_PER_UNIT):
		var at := _beside_path(_rng.randf() * length, _rng.randf_range(PATH_MOSS_REACH.x, PATH_MOSS_REACH.y) * _side())
		_add("moss%d" % _rng.randi_range(1, 7), at, _rng.randf_range(0.6, 1.2), _rng.randf() * TAU)
	for i in roundi(length * PATH_LEAVES_PER_UNIT):
		var at := _beside_path(_rng.randf() * length, _rng.randf_range(-PATH_LEAVES_REACH, PATH_LEAVES_REACH))
		_add("leaf%d" % _rng.randi_range(1, 15), at, _rng.randf_range(0.1, 0.18), _rng.randf() * TAU)
	for i in roundi(length * CLUSTERS_NEAR_PATH * 2.0 * (NEAR_PATH_REACH.y - NEAR_PATH_REACH.x)):
		var at := _beside_path(_rng.randf() * length, _rng.randf_range(NEAR_PATH_REACH.x, NEAR_PATH_REACH.y) * _side())
		_cluster(at)
	# Edge strips, cobbles on the image's top half, so the top faces the path's middle.
	var along := 0.0
	while along < length:
		for side: float in [-1.0, 1.0]:
			var image: String = EDGE_IMAGES[_rng.randi() % EDGE_IMAGES.size()]
			var away := _across(along) * side
			_add(image, _beside_path(along, side), EDGE_LENGTH / _aspect(image), atan2(away.x, away.z))
		along += EDGE_LENGTH * 0.9


func _clusters_elsewhere() -> void:
	for i in roundi(walkable.get_area() * CLUSTERS_ELSEWHERE):
		var at := Vector3(_rng.randf_range(walkable.position.x, walkable.end.x), 0.0,
				_rng.randf_range(walkable.position.y, walkable.end.y))
		_cluster(at)


func _cluster(at: Vector3) -> void:
	_add("moss%d" % _rng.randi_range(1, 7), at, _rng.randf_range(0.7, 1.1), _rng.randf() * TAU)
	for k in _rng.randi_range(3, 6):
		_add("leaf%d" % _rng.randi_range(1, 15), at + _scatter(0.7), _rng.randf_range(0.1, 0.17), _rng.randf() * TAU)
	if _rng.randf() < 0.3:
		_add("twig%d" % _rng.randi_range(1, 6), at + _scatter(0.5), _rng.randf_range(0.25, 0.4), _rng.randf() * TAU)


## The point [param offset] units across the path from its middle, [param along] units along it.
func _beside_path(along: float, offset: float) -> Vector3:
	var middle := path.global_transform * path.curve.sample_baked(along)
	return middle + _across(along) * offset


## The level unit vector across the path at [param along], to its right going forward.
func _across(along: float) -> Vector3:
	var curve := path.curve
	var ahead := curve.sample_baked(minf(along + 0.1, curve.get_baked_length()))
	var behind := curve.sample_baked(maxf(along - 0.1, 0.0))
	var forward := path.global_basis * (ahead - behind)
	return Vector3(forward.z, 0.0, -forward.x).normalized()


func _side() -> float:
	return -1.0 if _rng.randf() < 0.5 else 1.0


func _scatter(r: float) -> Vector3:
	return Vector3(_rng.randf_range(-r, r), 0.0, _rng.randf_range(-r, r))


## Pieces stay inside the walkable rectangle: past it the ground fades into mist, and they would show on it.
func _add(image: String, at: Vector3, size: float, yaw: float) -> void:
	if not walkable.grow(-size * maxf(_aspect(image), 1.0) * 0.5).has_point(Vector2(at.x, at.z)):
		return
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(size * _side(), size, size))
	_pieces.get_or_add(image, []).append(Transform3D(basis, Vector3(at.x, global_position.y + 0.02, at.z)))


func _texture(image: String) -> Texture2D:
	if image not in _textures:
		_textures[image] = load(PIECES % image)
	return _textures[image]


func _aspect(image: String) -> float:
	var tex := _texture(image)
	return float(tex.get_width()) / tex.get_height()


func _multimesh(image: String, transforms: Array) -> MultiMeshInstance3D:
	var tex := _texture(image)
	var plane := PlaneMesh.new()
	plane.size = Vector2(_aspect(image), 1.0)
	plane.material = _flat_material(tex, image)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = plane
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = "Flat_" + image
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	node.transform = Transform3D.IDENTITY
	return node


## Moss lies lowest with a wide soft edge; edge strips fade on their moss side; leaves and twigs lie on top.
func _flat_material(tex: Texture2D, image: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLAT_SHADER
	m.set_shader_parameter("tex", tex)
	if image.begins_with("edge"):
		m.set_shader_parameter("fade_low", 0.55)
		m.set_shader_parameter("feather", 0.12)
		m.render_priority = -2
	elif image.begins_with("moss"):
		m.set_shader_parameter("round_shape", true)
		m.set_shader_parameter("feather", 0.45)
		m.render_priority = -3
	else:
		m.set_shader_parameter("feather", 0.1)
		m.render_priority = -1
	return m
