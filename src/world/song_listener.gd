class_name SongListener extends Node3D
## Notices the songs the band plays near it. Put one in anything that should react to music: a critter, a plant, a rock.
##
## It remembers what it heard as [Story] flags. A [Critter] with one as a child lets its dialogue file ask it directly:
## [codeblock]
## if new_song() == "in_treble" and last_finished()
##     Snail: You played it, all the way to the end!
## elif new_song() == "in_treble"
##     Snail: You stopped! It was just getting good.
## [/codeblock]
## Songs go by [member Song.name]. Anything else can connect to [signal song_heard], or ask the same questions.

## Emitted when the band is done playing [param song] near this, having played [param progress] of it, from 0 to 1.
## [param is_finished] is whether it played to the end rather than stopped.
signal song_heard(song: Song, progress: float, is_finished: bool)

## What this is called in the story flags, such as "snail". Two listeners with the same name share their memory, and
## changing it makes this forget.
@export var memory_name := ""
## How close a player must be for this to hear the band, in units.
@export var hearing_radius := 6.0


func _ready() -> void:
	add_to_group("song_listeners")
	if memory_name.is_empty():
		push_error("%s needs a memory_name to remember songs by" % get_path())


## Whether any of [param characters] is close enough to be heard.
func can_hear(characters: Array[BandCharacter]) -> bool:
	return characters.any(func(character: BandCharacter):
		var offset := character.global_position - global_position
		return Vector2(offset.x, offset.z).length() <= hearing_radius)


## Remember that the band played [param song]; see [signal song_heard].
func hear(song: Song, progress: float, is_finished: bool) -> void:
	if progress <= 0:
		return  # Stopped in the count-in, before there was anything to hear.
	Story.set_flag(memory_name + "_last_song", song.name)
	Story.set_flag(memory_name + "_last_progress", progress)
	Story.set_flag(memory_name + "_last_finished", is_finished)
	Story.set_flag(memory_name + "_answered", false)
	if is_finished:
		Story.set_flag(memory_name + "_heard_" + song.name)
	song_heard.emit(song, progress, is_finished)


## Whether the band has ever played the song named [param song_name] to the end near this.
func heard(song_name: String) -> bool:
	if not Songs.songs.any(func(song: Song): return song.name == song_name):
		push_error("No song is named \"%s\". The names are: %s" % [song_name, ", ".join(Songs.songs.map(func(song: Song): return song.name))])
	return Story.flag(memory_name + "_heard_" + song_name)


## The name of the last song the band played near this, to the end or not, or "" if there is none.
func last_song() -> String:
	var song_name: Variant = Story.flag(memory_name + "_last_song")
	return song_name if song_name is String else ""


## The name of the last song the band played near this, if this hasn't been talked to since, or "" otherwise. A critter
## answers a song once this way, and then says what it usually says.
func new_song() -> String:
	return "" if Story.flag(memory_name + "_answered") else last_song()


## Note that the band has talked to this since its last song, so [method new_song] has nothing new.
func mark_answered() -> void:
	if not last_song().is_empty() and not Story.flag(memory_name + "_answered"):
		Story.set_flag(memory_name + "_answered", true)


## How much of [method last_song] the band played, from 0 to 1.
func last_progress() -> float:
	return float(Story.flag(memory_name + "_last_progress"))


## Whether the band played [method last_song] to the end, rather than stopping it.
func last_finished() -> bool:
	return Story.flag(memory_name + "_last_finished") == true
