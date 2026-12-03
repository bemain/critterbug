class_name AreaExit extends Area3D
## A place at an area's edge that leads to an entrance of another area.
##
## The band travels when every player is inside it, so nobody is left behind. A soft glow on the
## ground shows where it is, brighter the more of the band is standing in it.

## The scene of the area this exit leads to.
@export_file("*.tscn") var to_area: String
## The name of the entrance in that area where the band arrives.
@export var to_entrance: StringName
## The size of the exit, in units: across, up and in depth. It should reach the edge wall behind
## it, so a player who walks until the wall stops them is still inside it.
@export var size := Vector3(8, 2, 4)

## The glow's opacity with nobody in the exit, and with everyone in it.
const GLOW_EMPTY := 0.2
const GLOW_FULL := 0.7
## The glow's colour by day, and how much it dims at dusk, to about a lantern pool's brightness.
const GLOW_COLOUR := Color(1.0, 0.85, 0.4)
const DUSK_DIM := 0.45

## Fades from full in the middle to nothing at the patch's border, raggedly, so no edge shows.
const _GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color;
// How far in from the border the glow fades, as a share of the half-size.
uniform float feather = 0.7;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 q = abs(UV * 2.0 - 1.0);
	float d = length(max(q - (1.0 - feather), 0.0)) / feather + (vnoise(UV * 9.0) - 0.5) * 0.25;
	ALBEDO = color.rgb;
	ALPHA = color.a * (1.0 - smoothstep(0.0, 1.0, d));
}
"""

## Whether it is dusk ([member PaintedLight.dusk]); the glow dims.
var dusk := false:
	set(value):
		dusk = value
		if _glow:
			_set_glow(_alpha)
var _glow: ShaderMaterial
var _alpha := GLOW_EMPTY


func _ready() -> void:
	add_to_group("area_exits")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y / 2
	add_child(shape)
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x, size.z)
	var shader := Shader.new()
	shader.code = _GLOW_SHADER
	_glow = ShaderMaterial.new()
	_glow.shader = shader
	_set_glow(GLOW_EMPTY)
	plane.material = _glow
	patch.mesh = plane
	patch.position.y = 0.03
	add_child(patch)


## Whether every one of [param characters] is inside this exit, and brighten the glow by how many are.
func holds(characters: Array[BandCharacter]) -> bool:
	var inside := characters.filter(func(c): return overlaps_body(c)).size()
	_set_glow(lerpf(GLOW_EMPTY, GLOW_FULL, float(inside) / maxi(characters.size(), 1)))
	return not characters.is_empty() and inside == characters.size()


func _set_glow(alpha: float) -> void:
	_alpha = alpha
	_glow.set_shader_parameter("color", Color(GLOW_COLOUR * (DUSK_DIM if dusk else 1.0), alpha))
