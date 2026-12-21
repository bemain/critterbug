@tool
extends Node2D
## Draws the still parts of a [PartTrack]: its backing, its lanes and its hit marker.

## How wide the lines between the lanes are at the hit marker, in lanes.
const LINE_WIDTH := 0.05
const EDGE_COLOR := Color(1, 1, 1, 0.45)
const DIVIDER_COLOR := Color(1, 1, 1, 0.22)

## How far the hit marker reaches from the middle, in lanes.
const MARKER_REACH := 2.1
const MARKER_COLOR := Color(1, 1, 1, 0.9)
const MARKER_WIDTH := 4.0
## The dark line behind the hit marker, which keeps it readable over a bright picture.
const MARKER_RIM_COLOR := Color(0.03, 0.07, 0.08, 0.3)
const MARKER_RIM_WIDTH := 10.0


func _draw() -> void:
	PartTrack.draw_strip(self, -2, 2, PartTrack.NEAR_END, 1, PartTrack.BACKING_COLOR)
	for lane_edge in range(-2, 3):
		var color := EDGE_COLOR if absi(lane_edge) == 2 else DIVIDER_COLOR
		PartTrack.draw_strip(self, lane_edge - LINE_WIDTH / 2, lane_edge + LINE_WIDTH / 2, PartTrack.NEAR_END, 1, color)
	var left := PartTrack.point_at(0, -MARKER_REACH)
	var right := PartTrack.point_at(0, MARKER_REACH)
	draw_line(left, right, MARKER_RIM_COLOR, MARKER_RIM_WIDTH, true)
	draw_line(left, right, MARKER_COLOR, MARKER_WIDTH, true)
