@tool
class_name PaintedLight extends Node
## An area's painted light (painted_light.gdshaderinc): warm pools of dappled light in a dark teal world, as in the
## approved prototype's bright day. The painted shaders read it from shader globals, which this sets while the area
## is in the tree, also in the editor.

const POOL_COUNT := 6

## Up to six pools placed by hand: world x, world z, radius, strength. Strong ones (radius 2.3, strength 1) where the
## band gathers, smaller ones (radius 1.2-1.8, strength 0.6-0.8) to light a spot.
@export var pools: Array[Vector4] = []:
	set(value):
		pools = value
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
@export var shade := Color(0.76, 0.84, 0.8):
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


func _enter_tree() -> void:
	_apply()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("painted_light_on", 0.0)


func _apply() -> void:
	if not is_inside_tree():
		return
	if pools.size() > POOL_COUNT:
		push_error("%s: only the first %d light pools are drawn" % [get_path(), POOL_COUNT])
	var rs := RenderingServer
	rs.global_shader_parameter_set("painted_light_on", 1.0)
	rs.global_shader_parameter_set("painted_shade", Vector3(shade.r, shade.g, shade.b))
	rs.global_shader_parameter_set("painted_warm", Vector3(warm.r, warm.g, warm.b))
	rs.global_shader_parameter_set("painted_dapple", dapple)
	rs.global_shader_parameter_set("painted_scatter", scatter)
	rs.global_shader_parameter_set("painted_scatter_cell", scatter_cell)
	for i in POOL_COUNT:
		rs.global_shader_parameter_set("painted_pool_%d" % i, pools[i] if i < pools.size() else Vector4.ZERO)
