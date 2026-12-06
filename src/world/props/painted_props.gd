@tool
class_name PaintedProps extends Node3D
## An area's painted props: camera-facing cards for grass, tufts, mushrooms, boulders, small stones and giant plants,
## standing on soft contact shadows; wide cliff flats; and the kit's rocks repainted with the rock shader.
##
## The cards come from the PropSpot children, placed by hand, and from small detail strewn along the path from a
## fixed seed: stones and tufts on its edges, and clumps of tufts with now and then a mushroom or a small boulder
## further out. Each image is drawn as one MultiMesh, built when the area loads and, in the editor, whenever a spot
## changes. The built nodes are internal, so they aren't saved into the scene.

const CARD_SHADER := preload("res://src/world/props/painted_card.gdshader")
const FLAT_SHADER := preload("res://src/world/ground/painted_flat.gdshader")
const ROCK := preload("res://src/world/props/painted_rock.tres")
const STONE := preload("res://src/world/props/painted_stone.tres")
## How many painted tops the stone material's atlas holds.
const STONE_TOPS := 3
## A stone's vertices whose normal points up at least this much make its flat top.
const UP_FACING := 0.8
const PIECES := "res://assets/painted/%s.webp"
## A card's painted foot is the lowest row of its painting at least this share as wide as its widest row: lower rows
## are root tips and stray blades. The card sinks until its foot is [constant BURY] of its height into the ground.
const FOOT_ROW_WIDTH := 0.1
const BURY := 0.01
## A solid card's collision width, as a share of its painting's width.
const SOLID_WIDTH := 0.7
## Path-edge detail per unit of path, and how far from the path's middle it lies.
const EDGE_DETAIL_PER_UNIT := 5.0
const EDGE_REACH := Vector2(0.8, 1.15)
## Clumps per unit of path, and how far from its middle they lie.
const CLUMPS_PER_UNIT := 1.6
const CLUMP_REACH := Vector2(1.1, 3.4)
## Small clumps per square unit over the rest of the walkable ground, so the open field isn't bare moss.
const FIELD_CLUMPS_PER_UNIT2 := 0.1
## Mushrooms are darker than their painting, so they don't outshine everything else.
const MUSHROOM_TINT := Color(0.62, 0.66, 0.64)
## Fallen petals are the palest thing on the ground; this sits them in.
const PETAL_TINT := Color(0.55, 0.55, 0.55)
## A giant plant's collision radius, as a share of its painting's width: the trunk or stems, not the roots and leaves.
const PLANT_RADIUS := {"tree": 0.19, "stem1": 0.2, "stem2": 0.2, "stem3": 0.2, "bell": 0.04}
## Where a card's foot stands, as a share of its width from the left, for paintings whose foot isn't in the middle.
## The card turns and mirrors about its foot.
const FOOT := {"bell": 0.32}
## A deep shadow under plants whose painted foot ends in a broad edge, as a share of their width across and deep,
## so the edge reads as resting in shade instead of floating on bright moss.
const PLANT_SHADOW := {"tree": Vector2(1.0, 0.45)}
## Cards whose painted foot ends in a broad edge dither away over this share of their height from the bottom.
const FOOT_FADE := {"tree": 0.12, "cliff1": 0.2, "cliff2": 0.2, "cliff3": 0.2, "cliffend": 0.2}

## The line the cobbled path follows; the strewn detail follows it. None: only the spots.
@export var path: Path3D
## The rectangle (world x and z) the strewn detail stays inside.
@export var walkable := Rect2(-12, -12, 24, 24)
@export var detail_seed := 1
## Kit rocks and cliffs, painted with moss on their tops.
@export var rocks: Array[Node3D] = []
## Kit stones underfoot, painted as bare stone.
@export var stones: Array[Node3D] = []

## Image name -> transforms of its upright cards, and of its flat pieces.
var _upright := {}
var _flat := {}
var _shadows: Array[Transform3D] = []
var _deep_shadows: Array[Transform3D] = []
## Solid cards' cylinders: x, radius, z; and their heights.
var _blocks: Array[Vector3] = []
var _block_heights: Array[float] = []
var _textures := {}
## Image name -> the height of its painted foot above the card's bottom, as a share of the card's height.
var _feet := {}
## The stones' and giant plants' footprints (x, z), kept clear of strewn detail.
var _clear_rects: Array[Rect2] = []
var _rebuild_queued := false
var _built: Array[Node3D] = []
var _building := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		_paint(rocks, ROCK)
		_paint(stones, STONE)
		_pick_stone_tops()
	if Engine.is_editor_hint():
		child_order_changed.connect(queue_rebuild)
	rebuild()


func queue_rebuild() -> void:
	if _rebuild_queued or _building or not is_inside_tree():
		return
	_rebuild_queued = true
	rebuild.call_deferred()


func rebuild() -> void:
	_rebuild_queued = false
	_building = true
	for node in _built:
		node.free()
	_built.clear()
	_upright.clear()
	_flat.clear()
	_shadows.clear()
	_deep_shadows.clear()
	_blocks.clear()
	_block_heights.clear()
	_clear_rects.clear()
	for stone in stones:
		_lay_stone(stone)
	for spot in get_children():
		if spot is PropSpot:
			spot.dress(self)
	if path and path.curve.point_count >= 2:
		_strew()
	for image: String in _upright:
		_add_internal(_multimesh(image, _upright[image], true))
	for image: String in _flat:
		_add_internal(_multimesh(image, _flat[image], false))
	if not _shadows.is_empty():
		_add_internal(_shadow_multimesh(_shadows, 0.0, 0.5))
	if not _deep_shadows.is_empty():
		_add_internal(_shadow_multimesh(_deep_shadows, 0.3, 0.6))
	if not _blocks.is_empty() and not Engine.is_editor_hint():
		_add_internal(_body())
	_building = false


## A card [param height] units tall standing at [param at], on a contact shadow. Mirrored at random. A
## [param solid] card blocks the band with a cylinder a little narrower than its painting.
func stand(image: String, at: Vector3, height: float, rng: RandomNumberGenerator, solid := false) -> void:
	var flip := -1.0 if rng.randf() < 0.5 else 1.0
	var basis := Basis.from_scale(Vector3(height * flip, height, height))
	_upright.get_or_add(image, []).append(Transform3D(basis, at - Vector3(0, height * _sink(image), 0)))
	var width := height * _aspect(image)
	if solid:
		_blocks.append(Vector3(at.x, width * SOLID_WIDTH * 0.5, at.z))
		_block_heights.append(height)
	_shadows.append(Transform3D(Basis.from_scale(Vector3(width * 0.9, 1, width * 0.5)), at + Vector3(0, 0.015, 0)))


## A giant plant [param height] units tall at [param at]: a card that blocks the band only at its trunk or stems.
func plant(image: String, at: Vector3, height: float, rng: RandomNumberGenerator) -> void:
	stand(image, at, height, rng)
	var width := height * _aspect(image)
	_blocks.append(Vector3(at.x, width * PLANT_RADIUS[image], at.z))
	_block_heights.append(height)
	_clear_rects.append(Rect2(at.x - width * 0.3, at.z - width * 0.3, width * 0.6, width * 0.6))
	if PLANT_SHADOW.has(image):
		var size: Vector2 = PLANT_SHADOW[image] * width
		_deep_shadows.append(Transform3D(Basis.from_scale(Vector3(size.x, 1, size.y)), at + Vector3(0, 0.014, 0)))


## A cliff flat [param height] units tall at [param at], [param mirrored] or not. It has no contact shadow and doesn't
## block the band: the cliff's own collision does.
func cliff(image: String, at: Vector3, height: float, mirrored: bool) -> void:
	var basis := Basis.from_scale(Vector3(height * (-1.0 if mirrored else 1.0), height, height))
	_upright.get_or_add(image, []).append(Transform3D(basis, at - Vector3(0, height * _sink(image), 0)))


## A piece [param length] units long lying flat at [param at], turned at random.
func lie(image: String, at: Vector3, length: float, rng: RandomNumberGenerator) -> void:
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(length, length, length))
	_flat.get_or_add(image, []).append(Transform3D(basis, Vector3(at.x, at.y + 0.03, at.z)))


## A stone gets a contact shadow, and its footprint is kept clear of detail.
func _lay_stone(stone: Node3D) -> void:
	for mesh: MeshInstance3D in stone.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		var rect := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		_clear_rects.append(rect.grow(0.1))
		var c := rect.get_center()
		_shadows.append(Transform3D(Basis.from_scale(Vector3(rect.size.x * 1.15, 1, rect.size.y * 1.15)),
				Vector3(c.x, 0.015, c.y)))


func _strew() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = detail_seed
	var length := path.curve.get_baked_length()
	for i in roundi(length * EDGE_DETAIL_PER_UNIT):
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var at := PaintedGround.beside_path(path, rng.randf() * length, side * rng.randf_range(EDGE_REACH.x, EDGE_REACH.y))
		if not _inside(at):
			continue
		if rng.randf() < 0.55:
			stand(PropSpot.pick(rng, PropSpot.Kind.PEBBLE), at, rng.randf_range(0.06, 0.12), rng)
		else:
			stand(PropSpot.pick(rng, PropSpot.Kind.TUFT), at, rng.randf_range(0.12, 0.2), rng)
	for i in roundi(length * CLUMPS_PER_UNIT):
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var c := PaintedGround.beside_path(path, rng.randf() * length, side * rng.randf_range(CLUMP_REACH.x, CLUMP_REACH.y))
		if not _inside(c):
			continue
		for k in rng.randi_range(2, 4):
			stand(PropSpot.pick(rng, PropSpot.Kind.TUFT), c + _scatter(rng, 0.45), rng.randf_range(0.16, 0.28), rng)
		for k in rng.randi_range(1, 3):
			stand(PropSpot.pick(rng, PropSpot.Kind.PEBBLE), c + _scatter(rng, 0.5), rng.randf_range(0.07, 0.14), rng)
		var roll := rng.randf()
		if roll < 0.2:
			stand("mushrooms", c + _scatter(rng, 0.35), rng.randf_range(0.22, 0.32), rng)
		elif roll < 0.6:
			stand(PropSpot.pick(rng, PropSpot.Kind.BOULDER), c + _scatter(rng, 0.3), rng.randf_range(0.35, 0.55), rng)
	_strew_field(rng)


## Clumps of tufts and pebbles over the walkable ground away from the path, now and then with a mushroom.
func _strew_field(rng: RandomNumberGenerator) -> void:
	for i in roundi(walkable.get_area() * FIELD_CLUMPS_PER_UNIT2):
		var c := Vector3(rng.randf_range(walkable.position.x, walkable.end.x), 0.0, rng.randf_range(walkable.position.y, walkable.end.y))
		var local := path.to_local(c)
		if path.curve.get_closest_point(local).distance_to(local) < CLUMP_REACH.y or not _inside(c):
			continue
		for k in rng.randi_range(1, 3):
			stand(PropSpot.pick(rng, PropSpot.Kind.TUFT), c + _scatter(rng, 0.4), rng.randf_range(0.18, 0.3), rng)
		for k in rng.randi_range(1, 2):
			stand(PropSpot.pick(rng, PropSpot.Kind.PEBBLE), c + _scatter(rng, 0.4), rng.randf_range(0.07, 0.12), rng)
		if rng.randf() < 0.1:
			stand("mushrooms", c + _scatter(rng, 0.3), rng.randf_range(0.2, 0.28), rng)


func _inside(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	if not walkable.has_point(p):
		return false
	for rect in _clear_rects:
		if rect.has_point(p):
			return false
	return true


static func _scatter(rng: RandomNumberGenerator, r: float) -> Vector3:
	return Vector3(rng.randf_range(-r, r), 0.0, rng.randf_range(-r, r))


func _add_internal(node: Node3D) -> void:
	add_child(node, false, Node.INTERNAL_MODE_BACK)
	_built.append(node)
	node.top_level = true
	node.global_transform = Transform3D.IDENTITY


static func _paint(nodes: Array[Node3D], material: Material) -> void:
	for node in nodes:
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = material


## Each kit stone mesh holds several separate stones. Every one takes its own painted top from the stone material's
## atlas, in turn, so most neighbours differ.
func _pick_stone_tops() -> void:
	for i in stones.size():
		for mesh: MeshInstance3D in stones[i].find_children("*", "MeshInstance3D", true, false):
			mesh.mesh = _with_pieces(mesh.mesh, i)


## A copy of [param source] where every vertex carries its own stone piece's middle and half size across (x, z, in
## the mesh's space) in CUSTOM0, and which painted top that piece takes in UV2's x. A piece is a set of triangles
## joined through shared vertex positions; its size is its flat top's, not its bevels' or base's, or its whole size
## if it has no flat top.
static func _with_pieces(source: Mesh, first_top: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var parent := range(verts.size())
		var welded := {}
		for v in verts.size():
			var key := Vector3i((verts[v] * 1e4).round())
			if key in welded:
				_join(parent, v, welded[key])
			else:
				welded[key] = v
		for t in range(0, indices.size(), 3):
			_join(parent, indices[t], indices[t + 1])
			_join(parent, indices[t], indices[t + 2])
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var flat := {}
		var whole := {}
		for v in verts.size():
			var root := _root(parent, v)
			var p := Vector2(verts[v].x, verts[v].z)
			_grow(whole, root, p)
			if normals[v].y >= UP_FACING:
				_grow(flat, root, p)
		var tops := {}
		for root: int in flat.keys() + whole.keys():
			if root not in tops:
				tops[root] = (first_top + tops.size()) % STONE_TOPS
		var custom := PackedFloat32Array()
		var uv2 := PackedVector2Array()
		custom.resize(verts.size() * 4)
		uv2.resize(verts.size())
		for v in verts.size():
			var root := _root(parent, v)
			var box: Rect2 = flat.get(root, whole[root])
			var c := box.get_center()
			custom[v * 4] = c.x
			custom[v * 4 + 1] = c.y
			custom[v * 4 + 2] = maxf(box.size.x * 0.5, 1e-4)
			custom[v * 4 + 3] = maxf(box.size.y * 0.5, 1e-4)
			uv2[v] = Vector2(tops[root], 0)
		arrays[Mesh.ARRAY_CUSTOM0] = custom
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


static func _grow(boxes: Dictionary, key: int, p: Vector2) -> void:
	boxes[key] = (boxes[key] as Rect2).expand(p) if key in boxes else Rect2(p, Vector2.ZERO)


static func _root(parent: Array, v: int) -> int:
	while parent[v] != v:
		parent[v] = parent[parent[v]]
		v = parent[v]
	return v


static func _join(parent: Array, a: int, b: int) -> void:
	parent[_root(parent, a)] = _root(parent, b)


func _texture(image: String) -> Texture2D:
	if image not in _textures:
		_textures[image] = load(PIECES % image)
	return _textures[image]


func _aspect(image: String) -> float:
	var tex := _texture(image)
	return float(tex.get_width()) / tex.get_height()


## How far a card sinks, as a share of its height.
func _sink(image: String) -> float:
	if image not in _feet:
		_feet[image] = _foot_height(_texture(image).get_image())
	return _feet[image] + BURY


## The height of [param painting]'s foot above its bottom, as a share of its height. Shrinks [param painting].
static func _foot_height(painting: Image) -> float:
	painting.resize(maxi(8, roundi(128.0 * painting.get_width() / painting.get_height())), 128, Image.INTERPOLATE_BILINEAR)
	var widths: Array[int] = []
	for y in painting.get_height():
		var solid := 0
		for x in painting.get_width():
			if painting.get_pixel(x, y).a >= 0.5:
				solid += 1
		widths.append(solid)
	var least: float = widths.max() * FOOT_ROW_WIDTH
	for y in range(painting.get_height() - 1, -1, -1):
		if widths[y] >= least:
			return float(painting.get_height() - 1 - y) / painting.get_height()
	return 0.0


func _multimesh(image: String, transforms: Array, upright: bool) -> MultiMeshInstance3D:
	var aspect := _aspect(image)
	var mesh: PrimitiveMesh
	var material := ShaderMaterial.new()
	material.set_shader_parameter("tex", _texture(image))
	if upright:
		var quad := QuadMesh.new()
		quad.size = Vector2(aspect, 1.0)
		var foot: float = FOOT.get(image, 0.5)
		quad.center_offset = Vector3((0.5 - foot) * aspect, 0.5, 0)
		# The card turns to the camera, so its bounds must hold it at any turn.
		var reach := aspect * (0.5 + absf(0.5 - foot))
		quad.custom_aabb = AABB(Vector3(-reach, 0, -reach), Vector3(reach * 2, 1, reach * 2))
		material.shader = CARD_SHADER
		if image == "mushrooms":
			material.set_shader_parameter("tint", MUSHROOM_TINT)
		if image == "mushrooms" or image.begins_with("glowcap"):
			material.set_shader_parameter("glows", 1.0)
		material.set_shader_parameter("foot_fade", FOOT_FADE.get(image, 0.0))
		mesh = quad
	else:
		var plane := PlaneMesh.new()
		plane.size = Vector2(aspect, 1.0)
		material.shader = FLAT_SHADER
		material.set_shader_parameter("feather", 0.1)
		material.render_priority = -1
		if image.begins_with("petal"):
			material.set_shader_parameter("tint", PETAL_TINT)
		mesh = plane
	mesh.material = material
	return _instances(mesh, transforms)


## Soft dark ovals under the cards; they lie over the ground's moss patches, among its leaves. Each is at its darkest
## (0.9 of [param strength]) out to [param core] of its radius, then fades to nothing at its rim.
func _shadow_multimesh(transforms: Array[Transform3D], core: float, strength: float) -> MultiMeshInstance3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.03, 0.1, 0.1, 0.9))
	gradient.set_color(1, Color(0.03, 0.1, 0.1, 0.0))
	if core > 0.0:
		gradient.add_point(core, Color(0.03, 0.1, 0.1, 0.9))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = Color(1, 1, 1, strength)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = -1
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = material
	return _instances(plane, transforms)


func _body() -> StaticBody3D:
	var body := StaticBody3D.new()
	for i in _blocks.size():
		var cylinder := CylinderShape3D.new()
		cylinder.radius = _blocks[i].y
		cylinder.height = _block_heights[i]
		var shape := CollisionShape3D.new()
		shape.shape = cylinder
		shape.position = Vector3(_blocks[i].x, _block_heights[i] * 0.5, _blocks[i].z)
		body.add_child(shape)
	return body


static func _instances(mesh: Mesh, transforms: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
