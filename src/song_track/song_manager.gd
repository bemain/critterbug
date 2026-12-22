@tool
class_name SongManager extends Node2D
## A node responsible for playing a song.
##
## It plays a song for a band of [Player]s: it shows each player's notes on their own [PartTrack],
## routes each player's presses to their [Judge], makes sure the audio is in sync with the visuals,
## and fades a part's audio while its players miss.
## TODO: This script should also handle syncing between players when implementing multiplayer

## Emitted when a [param song] has played to its end, but not when it is stopped with [method stop].
signal song_finished(song: Song)

## How long a part's audio takes to fade out after a miss, or back in after a hit, in seconds.
const MUTE_FADE_S := 0.05

const _PART_TRACK: PackedScene = preload("res://src/song_track/PartTrack.tscn")

## How wide a track is drawn at full size, including its hit marker, in pixels.
const TRACK_WIDTH := 340.0
## Where a track's origin sits: across, relative to its middle at full size; down, from the top of
## the layout. Its top starts above the screen, so notes come in from off screen.
const TRACK_ORIGIN := Vector2(-28, -27)

## Whether the tracks show each player's score and combo. Story hides them.
var shows_score := true

## The tracks of the current song, one per player, in the order of [member players].
var tracks: Array[PartTrack] = []

## Audio player for the [member current_song]'s backing track. The song's time follows it.
@onready var backing_player: AudioStreamPlayer = $AudioStreamPlayer

## One audio player per part of the [member current_song], so each part can be faded on its own.
## An audio player's volume is ramped per sample within each mix step, which keeps the fades free of clicks.
var part_players: Dictionary[SongPart, AudioStreamPlayer] = {}

## The linear gain each part's audio is at or fading towards: 1 when playing, 0 when muted because
## all of its players are missing.
var _part_gains: Dictionary[SongPart, float] = {}
## The running fade for each part, if any.
var _part_fades: Dictionary[SongPart, Tween] = {}


## The song currently played, if any
var current_song: Song

## The players of the current or last song.
var players: Array[Player] = []

## Whether each player's last note was missed, or let go of before its end.
var _is_missing: Dictionary[Player, bool] = {}

## How the [member players] did together in the current or last song.
var band: BandStats

## The statistics of the first player's current playthough of the [member current_song].
var current_stats: PerformanceStats:
	get: return players[0].stats if not players.is_empty() else null

## Reports when the players' lanes go down and up.
var lane_input: LaneInput

## Whether a song is currently being played
var playing: bool:
	get: return current_song != null

## Whether the song being played stands still: its audio, notes and judging. It does from [method pause] until the
## count-in after [method resume] is over. Letting go of a hold meanwhile is forgiven, as a player needs their hands for
## the menu: the hold then lasts to its end.
var paused := false

## The clicks that count a paused song in again.
var _resume_clicks: AudioStreamPlayer
## How long those clicks last before the song goes on, in seconds.
var _resume_after_s: float = 0.0
## Whether a paused song is counting in.
var _is_resuming := false

## How much of the [member current_song] has been played, from 0 to 1.
var progress: float:
	get: return clampf(song_position / _song_length_s, 0.0, 1.0) if playing else 0.0

## The current position in the [member current_song], in seconds. It is negative during the count-in.
## It never decreases within a song, although the audio clock it follows can briefly read backwards.
var song_position: float:
	get:
		if paused:
			return _max_song_position
		var audio_position := backing_player.get_playback_position() + AudioServer.get_time_since_last_mix() - _count_in_s
		_max_song_position = maxf(_max_song_position, audio_position)
		return _max_song_position

## The highest [member song_position] handed out during the current song.
var _max_song_position: float = -INF

## How long the [member current_song]'s count-in lasts, in seconds.
var _count_in_s: float = 0.0

## How long the [member current_song] lasts after its count-in, in seconds.
var _song_length_s: float = 0.0

## The beat of the count-in that the player is hearing, from 1 to the song's beats per bar, or 0
## outside the count-in. A paused song counts in again before it goes on.
var count_in_beat: int:
	get:
		if paused:
			var clicked_s := _resume_after_s - _resume_in_s() - Songs.audio_latency_ms / 1000
			return int(clicked_s / (60.0 / current_song.bpm)) + 1 if _is_resuming and clicked_s >= 0 else 0
		if not playing or track_position >= 0 or track_position < -_count_in_s:
			return 0
		return int((track_position + _count_in_s) / (60.0 / current_song.bpm)) + 1

## The [member song_position] compensated for audio latency, which is what the [member tracks] show.
var track_position: float:
	get: return song_position - Songs.audio_latency_ms / 1000

## Begin playing the song that the [param players]' parts belong to.
func play(players: Array[Player]):
	var song := players[0].part.song
	current_song = song
	self.players = players
	_is_missing.clear()
	_remove_tracks()
	for i in players.size():
		var p := players[i]
		var track: PartTrack = _PART_TRACK.instantiate()
		add_child(track)
		_place(track, i, players.size())
		track.load_song(p.part)
		if p.number == 0:
			p.number = i + 1
		track.shows_score = shows_score
		track.show_player(p, p.number)
		tracks.append(track)
		p.start(track.beats * track.beat_duration)
		p.judge.note_entered.connect(track.add_note)
		p.judge.note_hit.connect(func(note, judgement):
			track.show_hit(note)
			_on_player_judged(p, judgement == Scoring.Judgement.MISS))
		p.judge.note_missed.connect(func(note):
			track.show_miss(note)
			_on_player_judged(p, true))
		p.judge.hold_finished.connect(track.show_hold_finished)
		p.judge.hold_released.connect(func(note):
			track.show_hold_released(note)
			_on_player_judged(p, true))
		p.judge.wrong_note.connect(_on_judge_wrong_note)
	var player_stats: Array[PerformanceStats] = []
	player_stats.assign(players.map(func(p: Player): return p.stats))
	band = BandStats.new(player_stats)
	_max_song_position = -INF
	
	# Prepare audio
	for fade: Tween in _part_fades.values():
		fade.kill()
	_part_fades.clear()
	_part_gains.clear()
	for part_player: AudioStreamPlayer in part_players.values():
		part_player.queue_free()
	part_players.clear()
	
	# Every stream starts with one bar: the count-in clicks on the backing track, silence on the parts.
	# They play as one playlist each, so the song itself starts on the same sample in all of them.
	var clicks := CountIn.make_clicks(song)
	var silence := CountIn.make_silence(song)
	_count_in_s = clicks.get_length()
	var backing: AudioStream = load(song.audio_path)
	_song_length_s = backing.get_length()
	backing_player.stream = _after_count_in(clicks, backing)
	for song_part: SongPart in song.parts:
		var part_player := AudioStreamPlayer.new()
		part_player.playback_type = backing_player.playback_type
		part_player.stream = _after_count_in(silence, load(song_part.audio_path))
		part_player.finished.connect(_on_player_finished)
		add_child(part_player)
		part_players[song_part] = part_player
	
	_start_streams()


## Start every stream from its beginning within the same mix step, so they play sample-aligned.
func _start_streams() -> void:
	AudioServer.lock()
	backing_player.play()
	for part_player: AudioStreamPlayer in part_players.values():
		part_player.play()
	AudioServer.unlock()


## Pause every stream, or let them go on, within the same mix step.
func _pause_streams(is_paused: bool) -> void:
	AudioServer.lock()
	backing_player.stream_paused = is_paused
	for part_player: AudioStreamPlayer in part_players.values():
		part_player.stream_paused = is_paused
	AudioServer.unlock()


## Make the song being played stand still until [method resume].
func pause() -> void:
	if not playing:
		return
	_is_resuming = false
	_resume_clicks.stop()
	paused = true
	_pause_streams(true)


## Let a paused song go on after one bar of clicks that fall on its beats. A song paused during its first count-in
## starts that over instead.
func resume() -> void:
	if not paused:
		return
	if song_position < 0:
		paused = false
		_max_song_position = -INF
		_pause_streams(false)
		_start_streams()
		return
	var beat := song_position / (60.0 / current_song.bpm)
	_resume_after_s = (beat - ceilf(beat) + current_song.bpb) * 60.0 / current_song.bpm
	_resume_clicks.stream = CountIn.make_clicks(current_song)
	_resume_clicks.play()
	_is_resuming = true


## How long until the paused song goes on, in seconds, while it counts in.
func _resume_in_s() -> float:
	return _resume_after_s - _resume_clicks.get_playback_position() - AudioServer.get_time_since_last_mix()


## Stop the song where it is. Nothing is left playing or on screen, and [signal song_finished] isn't emitted.
func stop() -> void:
	current_song = null
	backing_player.stop()
	for part_player: AudioStreamPlayer in part_players.values():
		part_player.stop()
	paused = false
	_pause_streams(false)
	_remove_tracks()
	_is_resuming = false
	_resume_clicks.stop()


## Move the tracks of the current song into [param slots], one each, in player order.
func place_tracks(slots: Array[Rect2]) -> void:
	for i in tracks.size():
		tracks[i].fit_into(slots[i])


## [param stream] preceded by [param count_in], with no crossfade between them.
func _after_count_in(count_in: AudioStream, stream: AudioStream) -> AudioStreamPlaylist:
	var playlist := AudioStreamPlaylist.new()
	playlist.loop = false
	playlist.fade_time = 0.0
	playlist.stream_count = 2
	playlist.set_list_stream(0, count_in)
	playlist.set_list_stream(1, stream)
	return playlist


## Place [param track] as track [param index] of [param count], side by side across the layout, and
## shrink it if they wouldn't fit at full size.
func _place(track: PartTrack, index: int, count: int) -> void:
	var slot_width: float = ProjectSettings.get_setting("display/window/size/viewport_width") / float(count)
	var scale := minf(1.0, slot_width / TRACK_WIDTH)
	track.scale = Vector2(scale, scale)
	track.position = Vector2(slot_width * (index + 0.5) + TRACK_ORIGIN.x * scale, TRACK_ORIGIN.y)


func _remove_tracks() -> void:
	for track: PartTrack in tracks:
		track.queue_free()
	tracks.clear()


func _ready() -> void:
	if Engine.is_editor_hint(): return
	
	lane_input = LaneInput.new()
	add_child(lane_input)
	_resume_clicks = AudioStreamPlayer.new()
	add_child(_resume_clicks)
	# Presses are timed with the live position rather than the one from the last frame.
	lane_input.lane_pressed.connect(func(device, lane):
		for p: Player in _players_of(device): _press(p, lane))
	lane_input.lane_released.connect(func(device, lane):
		if not paused:
			for p: Player in _players_of(device): p.judge.release(lane, track_position))


func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	
	if _is_resuming and (_resume_in_s() <= 0 or not _resume_clicks.playing):
		_is_resuming = false
		paused = false
		_pause_streams(false)
		_on_player_finished()  # The song can have ended just as it was paused.
	if playing and not paused and backing_player.playing:
		var position := track_position
		for i in players.size():
			players[i].judge.advance(position)
			tracks[i].update(position)



## [param player] pressed [param lane]. While the song stands still a press is ignored, unless it is early for a note
## right after the count-in.
func _press(player: Player, lane: int) -> void:
	if not paused:
		player.judge.press(lane, track_position)
	elif _is_resuming and player.judge.can_hit(lane, track_position - _resume_in_s()):
		player.judge.press(lane, track_position - _resume_in_s())


## A note of [param player]'s was judged: hit, or missed if [param is_missing], which also counts
## letting go of a hold early. Count it for the band, and mute the player's part while all of its
## players are missing.
func _on_player_judged(player: Player, is_missing: bool) -> void:
	if is_missing:
		band.record_miss()
	else:
		band.record_hit()
	_is_missing[player] = is_missing
	var is_part_missing := players.all(func(p: Player): return p.part != player.part or _is_missing.get(p, false))
	_fade_part(player.part, 0.0 if is_part_missing else 1.0)


## Fade the audio of [param part] to [param gain] (linear, 0 to 1) over [constant MUTE_FADE_S].
func _fade_part(part: SongPart, gain: float) -> void:
	if _part_gains.get(part, 1.0) == gain:
		return
	_part_gains[part] = gain
	if _part_fades.has(part):
		_part_fades[part].kill()
	var fade := create_tween()
	fade.tween_property(part_players[part], "volume_linear", gain, MUTE_FADE_S)
	_part_fades[part] = fade


## The players of the current song that play with [param device].
func _players_of(device: int) -> Array[Player]:
	if not playing:
		return []
	return players.filter(func(p: Player): return p.accepts(device))


func _on_judge_wrong_note(_lane: int, _time_s: float) -> void:
	# A sound for pressing when no note is there would play here.
	pass


## Called when any of the song's audio players finishes; the song ends when all of them have.
func _on_player_finished() -> void:
	# Players that end in the same mix step each get here; only the first of them ends the song.
	if current_song == null or paused:
		return
	if backing_player.playing or part_players.values().any(func(p: AudioStreamPlayer): return p.playing):
		return
	song_finished.emit(current_song)
	current_song = null
	_remove_tracks()
	# TODO: Save stats
