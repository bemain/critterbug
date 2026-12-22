class_name CueMatcher extends RefCounted
## Recognises a song's [member Song.cue] in the lanes a player presses.
##
## It compares the gaps between presses, not their times, so the cue can be played at any tempo between
## [constant MIN_STEP_S] and [constant MAX_STEP_S] a step, and audio latency doesn't matter. Each gap must be within
## [constant TOLERANCE] of the cue's, measured at the tempo of the whole cue as played. A wrong lane or gap just means
## the cue starts over from a later press.

## How far each gap may be off, as a fraction of what it should be.
const TOLERANCE := 0.25
## The fastest and slowest a cue can be played, in seconds per step.
const MIN_STEP_S := 0.1
const MAX_STEP_S := 1.0

var _songs: Array[Song] = []
## The presses each player has made lately, oldest first, as [time in seconds, lane].
var _presses: Dictionary[int, Array] = {}
## The most notes in any cue, which is all the presses worth keeping.
var _longest := 0


func _init(songs: Array) -> void:
	_songs.assign(songs.filter(func(song: Song): return _notes(song.cue).size() >= 2))
	for song in _songs:
		_longest = maxi(_longest, _notes(song.cue).size())


## Note that [param player] pressed [param lane] at [param time_s], and return the song whose cue that finishes, if any.
func press(player: int, lane: int, time_s: float) -> Song:
	var presses: Array = _presses.get_or_add(player, [])
	presses.append([time_s, lane])
	if presses.size() > _longest:
		presses.pop_front()
	for song in _songs:
		if matches(song.cue, presses):
			presses.clear()
			return song
	return null


## Forget every press, so a cue must be played whole again.
func clear() -> void:
	_presses.clear()


## Whether the last of [param presses], each [time in seconds, lane], play [param cue].
static func matches(cue: Array[int], presses: Array) -> bool:
	var notes := _notes(cue)
	if notes.size() < 2 or presses.size() < notes.size():
		return false
	var played := presses.slice(-notes.size())
	for i in notes.size():
		if played[i][1] != notes[i].y:
			return false
	var step_s: float = (played[-1][0] - played[0][0]) / (notes[-1].x - notes[0].x)
	if step_s < MIN_STEP_S or step_s > MAX_STEP_S:
		return false
	for i in range(1, notes.size()):
		var expected := (notes[i].x - notes[i - 1].x) * step_s
		if absf(played[i][0] - played[i - 1][0] - expected) > TOLERANCE * expected:
			return false
	return true


## The notes of [param cue], each as (step, lane).
static func _notes(cue: Array[int]) -> Array[Vector2i]:
	var notes: Array[Vector2i] = []
	for step in cue.size():
		if cue[step] >= 0:
			notes.append(Vector2i(step, cue[step]))
	return notes
