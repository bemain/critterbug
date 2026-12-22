class_name PartTrack extends Node2D
## A track that displays the notes of a [member part] as they come towards the hit marker.
##
## It only draws: which notes appear, and whether they are hit, missed or held, is decided by a
## [Judge], which tells the track through [method add_note] and the [code]show_*[/code] methods.


## The part that is playing on this track.
var part: SongPart

var song: Song:
	get: return part.song

## The scene of a [NoteNode]. PartTrack.tscn sets it, so it is loaded with the track and stays
## loaded. A script can't preload it: the scene uses note.gd, which refers to this script.
@export var note_scene: PackedScene

## The number of beats shown on the track, above the hit marker.
@export var beats: int = 4
## The duration of each beat, in seconds.
var beat_duration: float:
	get: return 60.0/song.bpm

## How wide a lane is at the hit marker, in pixels.
const LANE_WIDTH := 48.0
## How far down the hit marker is from the far end of the track, in pixels.
const MARKER_Y := 380.0
## How large things are at the far end of the track, where notes come in, compared to at the hit marker.
const FAR_SIZE := 0.5
## How far past the hit marker the track goes, counted as in [method point_at].
const NEAR_END := -0.1

## Where the label under the track goes, and how wide it is, in pixels.
const LABEL_POSITION := Vector2(-100, 466)
const LABEL_WIDTH := 200.0

## What the track covers around its origin, the middle of its far end, down to its one-line label, in pixels.
const BOUNDS := Rect2(-110, 0, 220, 492)

## The colour behind the track, which keeps the notes readable over a picture.
const BACKING_COLOR := Color(0.03, 0.07, 0.08, 0.35)
const BEAT_COLOR := Color(1, 1, 1, 0.3)

## How many pieces a strip along the track is drawn in, so it can fade.
const STRIP_PIECES := 16

## The most recent position in the song reported.
var last_position: float = -INF

## The player whose notes this track shows, if any.
var player: Player

## The player's number, from 1, shown with their part, score and combo.
var player_number: int

## Whether the label shows the player's score and combo, or only who plays which part.
var shows_score := true

## Shows who plays this track, with their score and combo.
var _label: Label

## The node showing each note on the track.
var _nodes: Dictionary[NoteData, NoteNode] = {}


func _ready() -> void:
	# Create beat lines
	for i in range(beats):
		var line := Line2D.new()
		line.width = 1.0
		$Beats.add_child(line)
	
	_label = Label.new()
	_label.position = LABEL_POSITION
	_label.size = Vector2(LABEL_WIDTH, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


func _process(_delta: float) -> void:
	if player == null or player.stats == null:
		_label.text = ""
		return
	if not shows_score:
		_label.text = "P%d  %s" % [player_number, part.name.capitalize()]
		return
	var stats := player.stats
	_label.text = "P%d  %s\nScore: %d\nCombo: %d  x%d" % [player_number, part.name.capitalize(), stats.score, stats.combo, Scoring.multiplier(stats.combo)]


## How large things are [param ahead] of the hit marker, compared to at it. The track lies in perspective: [param ahead]
## is 0 at the hit marker and 1 where notes come in, and it goes evenly with time.
static func size_at(ahead: float) -> float:
	return 1 / (1 + (1 / FAR_SIZE - 1) * ahead)


## The point [param ahead] of the hit marker, as in [method size_at], and [param lanes] to the right of the middle.
static func point_at(ahead: float, lanes: float) -> Vector2:
	var size := size_at(ahead)
	return Vector2(lanes * LANE_WIDTH * size, MARKER_Y * (size - FAR_SIZE) / (1 - FAR_SIZE))


## How visible the track is [param ahead] of the hit marker, from 0 to 1. It fades out towards its far end.
static func fade_at(ahead: float) -> float:
	return smoothstep(1.0, 0.6, ahead)


## Draw a strip along the track on [param canvas], between two places across it, in lanes to the right of the middle,
## and between two places along it, as in [method point_at].
static func draw_strip(canvas: CanvasItem, left: float, right: float, near: float, far: float, color: Color) -> void:
	for i in STRIP_PIECES:
		var from := lerpf(near, far, float(i) / STRIP_PIECES)
		var to := lerpf(near, far, float(i + 1) / STRIP_PIECES)
		var from_color := Color(color, color.a * fade_at(from))
		var to_color := Color(color, color.a * fade_at(to))
		canvas.draw_primitive(
				[point_at(from, left), point_at(from, right), point_at(to, right), point_at(to, left)],
				[from_color, from_color, to_color, to_color], [])


## Reset the track to show [param part].
func load_song(part: SongPart):
	last_position = -INF
	self.part = part
	for node: NoteNode in $Notes.get_children():
		node.queue_free()
	_nodes.clear()


## Show that [param player], number [param number], plays this track.
func show_player(player: Player, number: int) -> void:
	self.player = player
	player_number = number


## Size and move the whole track, with its label, to fill [param slot], in the parent's pixels.
func fit_into(slot: Rect2) -> void:
	scale = Vector2.ONE * minf(slot.size.x / BOUNDS.size.x, slot.size.y / BOUNDS.size.y)
	position = slot.position + (slot.size - BOUNDS.size * scale) / 2 - BOUNDS.position * scale


## Show [param note], which has just come into play.
func add_note(note: NoteData) -> void:
	var node: NoteNode = NoteNode.instantiate(note, self)
	_nodes[note] = node
	node.tree_exiting.connect(func(): if _nodes.get(note) == node: _nodes.erase(note))
	$Notes.add_child(node)


## Show that [param note] was hit, and is being held if it is a sustained note.
func show_hit(note: NoteData) -> void:
	_nodes[note].show_hit()


## Show that [param note] was missed.
func show_miss(note: NoteData) -> void:
	_nodes[note].show_miss()


## Show that the sustained [param note] was held to its end.
func show_hold_finished(note: NoteData) -> void:
	_nodes[note].show_hold_finished()


## Show that the sustained [param note] was let go of before its end.
func show_hold_released(note: NoteData) -> void:
	_nodes[note].show_hold_released()


## Move the notes along the track.
## Should be called every frame with [param song_position] as the current position in the [member song]. 
func update(song_position: float) -> void:
	if song_position <= last_position: return  # Can't go backwards
	
	last_position = song_position
	
	# Update beat lines
	for i: int in range(beats):
		var line: Line2D = $Beats.get_child(i)
		var ahead := 1 - fposmod((song_position / beat_duration + i) / beats, 1)
		line.points = [point_at(ahead, -2), point_at(ahead, 2)]
		line.default_color = Color(BEAT_COLOR, BEAT_COLOR.a * fade_at(ahead))
	
	# Update notes
	for note: NoteNode in $Notes.get_children():
		note.update(song_position)
