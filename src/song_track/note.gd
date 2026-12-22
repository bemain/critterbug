class_name NoteNode extends Node2D
## A visual representation of a [NoteData] on an [PartTrack].

# TODO: Rename


## Create a node showing [param note] on [param track], from the track's [member PartTrack.note_scene].
static func instantiate(note: NoteData, track: PartTrack):
	var node = track.note_scene.instantiate()
	node.note = note
	node.track = track
	return node


## The data for this note.
var note: NoteData
## The track that this belongs to.
var track: PartTrack

## How many beats a note stays after its end, so its miss can be seen.
const BEATS_SHOWN_AFTER := 1.0
## Where a note that wasn't hit stops, as in [method PartTrack.point_at], so it fades out above the track's label.
const HEAD_END := -0.06

## The textures used for the note, depending on which track it is on.
const textures: Array = [
	preload("res://src/song_track/assets/square.png"),
	preload("res://src/song_track/assets/triangle.png"),
	preload("res://src/song_track/assets/circle.png"),
	preload("res://src/song_track/assets/pentagon.png"),
]


## The note itself, which moves along the track and grows as it comes closer.
@onready var head: Node2D = $Head
## Draws how long a sustained note lasts, in the track's own space.
@onready var sustain_line: Node2D = $SustainLine

## After how many seconds in the song that this note occurs.
var seconds: float: 
	get: return (note.beat + note.subbeat) * track.beat_duration

## The middle of this note's lane, in lanes to the right of the track's middle.
var lane: float:
	get: return note.track - 1.5

## How wide the sustain line is, in lanes.
const SUSTAIN_WIDTH := 0.2

## Whether this note is shown as being held down.
## This is always [code]false[/code] if this note isn't a sustained note.
var is_held_down: bool = false

## At how many seconds in the song the sustain the sustain line should start.
## This is used to "cut off" the sustain line at the hit marker when this note is being held down.
@onready var sustain_start: float = seconds

## Where the sustain line starts and ends, as in [method PartTrack.point_at].
var _sustain_near: float = 0.0
var _sustain_far: float = 0.0


func _ready() -> void:
	$Head/Sprite2D.texture = textures[note.track]
	$Head/Sprite2D/Rim.texture = textures[note.track]
	sustain_line.draw.connect(func():
		if _sustain_far > _sustain_near:
			PartTrack.draw_strip(sustain_line, lane - SUSTAIN_WIDTH / 2, lane + SUSTAIN_WIDTH / 2, _sustain_near, _sustain_far, Color.WHITE))


## Move this note to the correct position along the [member track], and remove it if it has reached 
## the end.
func update(song_position: float) -> void:
	## How many beats it is between the current beat and when this note is played.
	## This is negative before the note is played, close to 0 when the note can be hit, and positive
	## when the note has passed the hit marker.
	var beats_from_hit = (song_position - seconds) / track.beat_duration
	var ahead: float = -beats_from_hit / track.beats
	var head_ahead := maxf(ahead, HEAD_END)
	head.position = PartTrack.point_at(head_ahead, lane)
	head.scale = Vector2.ONE * PartTrack.size_at(head_ahead)
	head.modulate.a = smoothstep(1.0, 0.8, ahead)
	
	if note.duration > 0:
		if is_held_down:
			# Cut off the sustain line at the current position
			sustain_start = song_position
		_sustain_near = maxf((sustain_start - song_position) / (track.beat_duration * track.beats), PartTrack.NEAR_END)
		_sustain_far = minf(ahead + note.duration / track.beats, 1)
		sustain_line.queue_redraw()
	
	if beats_from_hit >= note.duration + BEATS_SHOWN_AFTER:
		# Neither the notehead nor the sustain line is visible any longer
		queue_free()


## Show that this note was hit, and is being held if it is a sustained note.
func show_hit() -> void:
	is_held_down = note.duration > 0
	$Head/Sprite2D/AnimationPlayer.play("hit")


## Show that this note was missed.
func show_miss() -> void:
	$Head/Sprite2D/AnimationPlayer.play("missed")
	$SustainLine/AnimationPlayer.play("missed")


## Show that this sustained note was held to its end.
func show_hold_finished() -> void:
	is_held_down = false
	sustain_start = seconds + note.duration * track.beat_duration # Make the sustain line 0 in length


## Show that this sustained note was let go of before its end.
func show_hold_released() -> void:
	is_held_down = false
	$SustainLine/AnimationPlayer.play("missed")
