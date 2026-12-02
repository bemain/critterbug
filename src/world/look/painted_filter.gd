class_name PaintedFilter extends CanvasLayer
## The painterly filter (painterly.gdshader) over the 3D view, under every menu and the song tracks. Its strength is
## the player's setting ([member Songs.painted_filter]); it is the biggest cost of the painted look, so weak machines
## can lower it or turn it off.

enum Level { OFF, LIGHT, STRONG }

## Per level: dab radius in pixels at 1080 lines, stroke grain, stride. Stride 2 reads every second pixel, about a
## quarter of the cost at nearly the same look. STRONG is benjamin's approved look.
const LOOKS := {
	Level.LIGHT: [6.0, 0.07, 2],
	Level.STRONG: [9.0, 0.14, 2],
}
const NAMES := {Level.OFF: "Off", Level.LIGHT: "Light", Level.STRONG: "Strong"}

var _material := ShaderMaterial.new()


func _init() -> void:
	layer = -1
	add_to_group("painted_filters")
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = preload("res://src/world/look/painterly.gdshader")
	rect.material = _material
	add_child(rect)
	apply()


## Show the filter at the level in the settings.
func apply() -> void:
	var level: int = Songs.painted_filter
	visible = LOOKS.has(level)
	if not visible:
		return
	_material.set_shader_parameter("radius", LOOKS[level][0])
	_material.set_shader_parameter("brush", LOOKS[level][1])
	_material.set_shader_parameter("stride", LOOKS[level][2])
