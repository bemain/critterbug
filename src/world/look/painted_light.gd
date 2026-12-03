@tool
class_name PaintedLight extends Node
## An area's painted light (painted_light.gdshaderinc), as in the approved prototype. By day: warm pools of dappled
## light in a dark teal world. At dusk: a deeper blue world lit by the area's lanterns and glowing mushrooms (its
## LANTERN and GLOWCAP [PropSpot]s), whose flames and caps glow. The painted shaders read it from shader globals,
## which this sets while the area is in the tree, also in the editor.

const POOL_COUNT := 16
## Over this many units a dusk pool fades out before a nearer one takes its slot, so no light pops on or off.
const POOL_FADE := 4.0

## Dusk, from the prototype's round 14 dusk.
const DUSK_SHADE := Vector3(0.08, 0.2, 0.37)
const DUSK_WARM := Vector3(1.9, 0.8, 0.4)
const DUSK_DAPPLE := 0.3
const DUSK_GLOW := 0.7
const DUSK_AIR := Color(0.16, 0.22, 0.26)
## A lantern's pool per unit of its height: radius, strength (the prototype's 1.9 and 1.35 for a lantern 0.75 tall).
const LANTERN_POOL := Vector2(2.5, 1.8)
## Where its flame burns, as a share of its height.
const FLAME_HEIGHT := 0.46
const GLOWCAP_POOL := Vector2(0.8, 0.55)

## Whether it is dusk. The scene's value is the area's default; the game can set it at any time.
@export var dusk := false:
	set(value):
		dusk = value
		_apply()
## Pools placed by hand: world x, world z, radius, strength. Strong ones (radius 2.3, strength 1) where the
## band gathers, smaller ones (radius 1.2-1.8, strength 0.6-0.8) to light a spot.
@export var pools: Array[Vector4] = []:
	set(value):
		pools = value
		_apply()
## Weak pools that light the way at dusk, between the lanterns (radius about 1.4-2.2, strength 0.4-0.45).
@export var dusk_pools: Array[Vector4] = []:
	set(value):
		dusk_pools = value
		_apply()
## The share of grid cells that hold a strewn pool, so the whole area has pools, not only the hand-placed ones.
@export_range(0.0, 1.0) var scatter := 0.45:
	set(value):
		scatter = value
		_apply()
## The grid cell size for the strewn pools, in units.
@export var scatter_cell := 5.0:
	set(value):
		scatter_cell = value
		_apply()
## Multiplies colour outside the light.
@export var shade := Color(0.82, 0.72, 0.8):
	set(value):
		shade = value
		_apply()
## Multiplies colour in the middle of a pool.
@export var warm := Color(1.65, 1.3, 0.9):
	set(value):
		warm = value
		_apply()
## How much moving leaf shadows break up the light, 0 for none.
@export_range(0.0, 1.0) var dapple := 0.5:
	set(value):
		dapple = value
		_apply()

## The dusk pools: the lights' and dusk_pools; the nearest to the view are drawn.
var _lit: Array[Vector4] = []
var _flames: Array[MeshInstance3D] = []


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("painted_light_on", 0.0)
	RenderingServer.global_shader_parameter_set("painted_dusk", 0.0)
	RenderingServer.global_shader_parameter_set("painted_glow", 0.0)


func _ready() -> void:
	_apply()


func _process(_delta: float) -> void:
	if dusk and _lit.size() > POOL_COUNT:
		_set_pools(_nearest(_lit))


func _apply() -> void:
	if not is_node_ready():
		return
	if pools.size() > POOL_COUNT:
		push_error("%s: only the first %d light pools are drawn" % [get_path(), POOL_COUNT])
	var rs := RenderingServer
	rs.global_shader_parameter_set("painted_light_on", 1.0)
	rs.global_shader_parameter_set("painted_dusk", 1.0 if dusk else 0.0)
	rs.global_shader_parameter_set("painted_glow", DUSK_GLOW if dusk else 0.0)
	rs.global_shader_parameter_set("painted_shade", DUSK_SHADE if dusk else Vector3(shade.r, shade.g, shade.b))
	rs.global_shader_parameter_set("painted_warm", DUSK_WARM if dusk else Vector3(warm.r, warm.g, warm.b))
	rs.global_shader_parameter_set("painted_dapple", DUSK_DAPPLE if dusk else dapple)
	rs.global_shader_parameter_set("painted_scatter", 0.0 if dusk else scatter)
	rs.global_shader_parameter_set("painted_scatter_cell", scatter_cell)
	_light_up()
	_set_pools(_nearest(_lit) if dusk else pools)
	# Not in the editor: AreaExit isn't a tool script there, and the scene's saved Environment keeps its day values.
	if Engine.is_editor_hint():
		return
	for exit: Node in get_parent().find_children("*", "Area3D", true, false):
		if exit is AreaExit:
			exit.dusk = dusk
	for env: WorldEnvironment in get_parent().find_children("*", "WorldEnvironment", false, false):
		env.environment.glow_enabled = dusk
		env.environment.glow_intensity = 0.7
		env.environment.glow_bloom = 0.08
		env.environment.glow_hdr_threshold = 0.9
		# The prototype's dusk air: the distance sinks into dark blue from 7 units out.
		env.environment.fog_enabled = dusk
		env.environment.fog_mode = Environment.FOG_MODE_DEPTH
		env.environment.fog_light_color = DUSK_AIR
		env.environment.fog_depth_begin = 7.0
		env.environment.fog_depth_end = 30.0
		env.environment.fog_depth_curve = 1.2
		env.environment.fog_density = 1.0


## Gathers the dusk pools from the area's lanterns and glowing mushrooms, and lights the lanterns' flames.
func _light_up() -> void:
	for flame in _flames:
		flame.free()
	_flames.clear()
	_lit.clear()
	if not dusk:
		return
	for spot: Node in get_parent().find_children("*", "Marker3D", true, false):
		if not spot is PropSpot:
			continue
		var at: Vector3 = spot.global_position
		if spot.kind == PropSpot.Kind.LANTERN:
			var pool: Vector2 = LANTERN_POOL * spot.size
			_lit.append(Vector4(at.x, at.z, pool.x, pool.y))
			_flames.append(_flame(at + Vector3(0, spot.size * FLAME_HEIGHT, 0)))
		elif spot.kind == PropSpot.Kind.GLOWCAP:
			_lit.append(Vector4(at.x, at.z, GLOWCAP_POOL.x, GLOWCAP_POOL.y))
	_lit.append_array(dusk_pools)


## The [constant POOL_COUNT] pools nearest where the camera looks at the ground, the farthest fading out.
func _nearest(from: Array[Vector4]) -> Array[Vector4]:
	var camera := get_viewport().get_camera_3d()
	if camera == null or from.size() <= POOL_COUNT:
		return from.slice(0, POOL_COUNT)
	var ray := -camera.global_basis.z
	var focus := camera.global_position
	if ray.y < -0.01:
		focus += ray * (-focus.y / ray.y)
	var spot := Vector2(focus.x, focus.z)
	var sorted := from.duplicate()
	sorted.sort_custom(func(a: Vector4, b: Vector4): return spot.distance_to(Vector2(a.x, a.y)) < spot.distance_to(Vector2(b.x, b.y)))
	# Each pool dims as it nears the first one left out, so a pool is at zero when the two swap.
	var edge := spot.distance_to(Vector2(sorted[POOL_COUNT].x, sorted[POOL_COUNT].y))
	var near: Array[Vector4] = []
	for p: Vector4 in sorted.slice(0, POOL_COUNT):
		var fade := clampf((edge - spot.distance_to(Vector2(p.x, p.y))) / POOL_FADE, 0.0, 1.0)
		near.append(Vector4(p.x, p.y, p.z, p.w * fade))
	return near


func _set_pools(list: Array[Vector4]) -> void:
	for i in POOL_COUNT:
		RenderingServer.global_shader_parameter_set("painted_pool_%d" % i, list[i] if i < list.size() else Vector4.ZERO)


## A lantern's flame: a small warm glow over the card's painted light, as in the prototype.
func _flame(at: Vector3) -> MeshInstance3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.85, 0.55, 1.0))
	gradient.add_point(0.12, Color(1.0, 0.7, 0.35, 0.8))
	gradient.set_color(gradient.get_point_count() - 1, Color(1.0, 0.55, 0.2, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = Color(1.3, 1.05, 0.75)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	quad.material = material
	var flame := MeshInstance3D.new()
	flame.mesh = quad
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.position = at
	add_child(flame, false, INTERNAL_MODE_BACK)
	return flame
