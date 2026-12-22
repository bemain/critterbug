class_name MoveInput
## Reads which way a player wants to walk, from their own device only.
##
## The keyboard walks with WASD or the arrow keys; a gamepad with the left stick or the D-pad, but only the stick
## during a song, when the D-pad plays. The bindings are the [code]move_*[/code] actions.

## Below this length a stick's push is ignored, so a resting stick doesn't drift.
const DEADZONE := 0.2


## Which way [param device] is pushed, on the ground plane: x is right, y is towards the camera
## (back). Its length is at most 1. While [param is_playing], gamepad buttons don't count.
static func vector(device: int, is_playing := false) -> Vector2:
	var strength := func(action: StringName) -> float:
		return LaneInput.action_strength(device, action, [], is_playing)
	var push := Vector2(strength.call("move_right") - strength.call("move_left"), strength.call("move_back") - strength.call("move_forward"))
	if push.length() < DEADZONE:
		return Vector2.ZERO
	return push.limit_length(1.0)
