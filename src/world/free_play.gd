class_name FreePlay extends Node
## The band playing freely in the world, without a song: each lane press plays a sound on the player's creature and
## pops the lane's note shape above them. When one player plays a song's [member Song.cue], [signal cue_played] asks
## for that song.
##
## Only the shoulder buttons and Z X C V play here: the D-pad walks and A talks, as in [member LaneInput.ignored_actions].
## The sounds are placeholders made in code, one simple tone per lane on a timbre per creature.

## Emitted when a player in [member band] has played [param song]'s cue.
signal cue_played(song: Song)

## The names of the lane buttons, on a gamepad and on the keyboard.
const PAD_LANES: Array[String] = ["LT", "LB", "RB", "RT"]
const KEY_LANES: Array[String] = ["Z", "X", "C", "V"]

const MIX_RATE := 44100
## How long a lane's sound rings, in seconds.
const SOUND_S := 0.35
const SOUND_LEVEL := 0.3
## The lowest note of each creature, P1 to P4, in Hz, and the steps above it, in semitones, of each lane.
const CREATURE_HZ: Array[float] = [220.0, 110.0, 440.0, 330.0]
const LANE_SEMITONES: Array[int] = [0, 3, 5, 7]
## The strength of the first few harmonics in each creature's timbre, P1 to P4.
const CREATURE_HARMONICS: Array = [[1.0, 0.5, 0.4, 0.3], [1.0, 0.8, 0.2, 0.1], [1.0, 0.0, 0.3, 0.0], [1.0, 0.3, 0.6, 0.2]]

## How high above a character's feet its notes appear, how far they rise, and for how long, in units and seconds.
const NOTE_HEIGHT := 1.0
const NOTE_RISE := 0.25
const NOTE_S := 0.6
const NOTE_PIXEL_SIZE := 0.0016

## The band whose players play.
var band: Band

## Whether the band can play freely now. While it can't, presses do nothing and half-played cues are forgotten.
var is_listening := false:
	set(value):
		if not value:
			_matcher.clear()
		is_listening = value

var _lanes := LaneInput.new()
var _matcher := CueMatcher.new(Songs.songs)
## Each player number's sound player and sounds, by lane.
var _voices: Dictionary[int, AudioStreamPlayer] = {}
var _sounds: Dictionary[int, Array] = {}


## How [param song]'s cue is played, on a gamepad and on the keyboard, or "" if it has none.
static func cue_text(song: Song) -> String:
	if song.cue.is_empty():
		return ""
	var pad := " ".join(song.cue.map(func(lane: int): return "." if lane < 0 else PAD_LANES[lane]))
	var keys := " ".join(song.cue.map(func(lane: int): return "." if lane < 0 else KEY_LANES[lane]))
	return "%s  (%s)" % [pad, keys]


func _ready() -> void:
	_lanes.ignored_actions = [&"move_left", &"move_right", &"move_forward", &"move_back", &"ui_accept", &"ui_cancel"]
	_lanes.lane_pressed.connect(_on_lane_pressed)
	add_child(_lanes)


func _on_lane_pressed(device: int, lane: int) -> void:
	if not is_listening:
		return
	for character in band.characters:
		if character.player.accepts(device):
			# Timed before playing: a player's first press also makes their sounds, which takes a while.
			var time_s := Time.get_ticks_usec() / 1e6
			_play(character, lane)
			var song := _matcher.press(character.player.number, lane, time_s)
			if song != null:
				cue_played.emit(song)
			return


func _play(character: BandCharacter, lane: int) -> void:
	var number := character.player.number
	if not _voices.has(number):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices[number] = voice
		_sounds[number] = range(4).map(func(l: int): return _make_sound((number - 1) % CREATURE_HZ.size(), l))
	_voices[number].stream = _sounds[number][lane]
	_voices[number].play()
	var note := Sprite3D.new()
	note.texture = NoteNode.textures[lane]
	note.modulate = BandCharacter.COLORS[(number - 1) % BandCharacter.COLORS.size()].lightened(0.5)
	note.pixel_size = NOTE_PIXEL_SIZE
	note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	note.no_depth_test = true
	note.position = Vector3((lane - 1.5) * 0.15, NOTE_HEIGHT, 0)
	character.add_child(note)
	var tween := note.create_tween().set_parallel()
	tween.tween_property(note, "position:y", NOTE_HEIGHT + NOTE_RISE, NOTE_S)
	tween.tween_property(note, "modulate:a", 0.0, NOTE_S)
	tween.chain().tween_callback(note.queue_free)


## A placeholder sound for [param lane] on creature [param creature]: a plucked tone with that creature's harmonics.
static func _make_sound(creature: int, lane: int) -> AudioStreamWAV:
	var hz := CREATURE_HZ[creature] * pow(2.0, LANE_SEMITONES[lane] / 12.0)
	var harmonics: Array = CREATURE_HARMONICS[creature]
	var frames := roundi(SOUND_S * MIX_RATE)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / MIX_RATE
		var level := 0.0
		for h in harmonics.size():
			level += harmonics[h] * sin(TAU * hz * (h + 1) * t)
		level *= SOUND_LEVEL / harmonics.reduce(func(a, b): return a + b) * exp(-t * 8.0) * minf(t * 200.0, 1.0)
		data.encode_s16(i * 2, roundi(level * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	return wav
