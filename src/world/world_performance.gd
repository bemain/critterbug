class_name WorldPerformance extends CanvasLayer
## The band playing a song where it stands in the world: it picks one of the songs it knows, each player picks a part,
## and the song plays with everyone's notes over the world.
##
## It has its own [SongManager], so songs in the world and in Free play don't affect each other, and freeing the world
## stops the music. Story's rules apply: the difficulty adapts and no score shows.

## Emitted when the band goes back without playing.
signal cancelled()

## Emitted when the band is done playing [param song], having played [param progress] of it, from 0 to 1.
## [param is_finished] is whether it played to the end rather than stopped.
signal ended(song: Song, progress: float, is_finished: bool)

const _SONG_MANAGER: PackedScene = preload("res://src/song_track/SongManager.tscn")
const _SONG_LIST: PackedScene = preload("res://src/ui/SongSelectionMenu.tscn")

## How dark the world gets behind the pickers.
const PICKING_SHADE := Color(0.03, 0.07, 0.08, 0.6)

## The most of the screen's height the tracks cover, and the room under and between them, in pixels.
const TRACKS_HEIGHT := 0.6
const TRACKS_MARGIN := 12.0

## Where the count-in shows, between the band and the tracks, as a fraction of the screen's height from the top.
const COUNT_IN_HEIGHT := 0.34

## Whether the band is picking or playing.
var is_active: bool:
	get: return is_picking or is_playing

## Whether the band is choosing its song and parts.
var is_picking: bool:
	get: return _shade.visible

## Whether a song is going on, also while it is paused.
var is_playing: bool:
	get: return _song_manager.playing

## Whether the song going on stands still.
var paused: bool:
	get: return _song_manager.paused
	set(value): _song_manager.paused = value

var _players: Array[Player] = []

var _song_manager: SongManager = _SONG_MANAGER.instantiate()
var _shade := ColorRect.new()
var _song_list: Control = _SONG_LIST.instantiate()
var _parts := JoinScreen.new()
var _count_in := Label.new()


func _ready() -> void:
	layer = 20
	_song_manager.shows_score = false
	add_child(_song_manager)
	_count_in.add_theme_font_size_override("font_size", 64)
	_count_in.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_count_in.anchor_top = COUNT_IN_HEIGHT
	_count_in.anchor_bottom = COUNT_IN_HEIGHT
	_count_in.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count_in.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_count_in)
	_shade.color = PICKING_SHADE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	add_child(_shade)
	_song_list.hide()
	_shade.add_child(_song_list)
	_song_list.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_parts.hide()
	_shade.add_child(_parts)
	_song_list.song_selected.connect(_on_song_selected)
	_song_list.back_pressed.connect(cancel)
	_parts.back_pressed.connect(_show_songs)
	_parts.started.connect(_play)
	_song_manager.song_finished.connect(func(song: Song): ended.emit.call_deferred(song, 1.0, true))
	get_viewport().size_changed.connect(_place_tracks)


func _process(_delta: float) -> void:
	var beat := _song_manager.count_in_beat
	_count_in.visible = beat > 0
	_count_in.text = str(beat)


## Let [param players] pick a song and their parts, and then play it.
func start(players: Array[Player]) -> void:
	_players = players
	_shade.show()
	_show_songs()


## Stop picking, without playing.
func cancel() -> void:
	_shade.hide()
	cancelled.emit()


## Stop the song where it is.
func stop() -> void:
	var song := _song_manager.current_song
	var progress := _song_manager.progress
	_song_manager.stop()
	ended.emit(song, progress, false)


func _show_songs() -> void:
	_parts.hide()
	_song_list.show()


func _on_song_selected(song: Song) -> void:
	_song_list.hide()
	_parts.open_for_band(song, _players)


func _play(players: Array[Player]) -> void:
	_parts.hide()
	_shade.hide()
	_song_manager.play(players)
	_place_tracks()


## Stand the tracks side by side along the bottom of the screen, below the band.
func _place_tracks() -> void:
	var count := _song_manager.tracks.size()
	var screen := get_viewport().get_visible_rect().size
	var height := screen.y * TRACKS_HEIGHT
	var width := minf(height * PartTrack.BOUNDS.size.aspect(), screen.x / maxi(count, 1) - TRACKS_MARGIN)
	var left := (screen.x - count * width - (count - 1) * TRACKS_MARGIN) / 2
	var slots: Array[Rect2] = []
	for i in count:
		slots.append(Rect2(left + i * (width + TRACKS_MARGIN), screen.y - height, width, height))
	_song_manager.place_tracks(slots)
