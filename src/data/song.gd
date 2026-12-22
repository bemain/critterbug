class_name Song extends Resource

## The unique identifier of this song.
## This is persistent across reboots.
var id: String:
	get: return (title.sha256_text() + artist.sha256_text()).sha256_text()

## What dialogue files and story flags call this song: its file's name without the ending, such as "in_treble". Unlike
## the title it never shows, so the title can change without breaking them.
var name: String:
	get: return resource_path.get_file().get_basename()

## The title of the song.
@export var title: String
## The artist who wrote the song.
@export var artist: String
## Beats per minute.
@export var bpm: int
## Beats per bar.
@export var bpb: int

## The path to the main audio file for this song. 
## Should generally exclude the sound made by any [member parts], as they have their own audio 
## files.
@export var audio_path: String

## The opening the band plays in the world to start this song, one lane or rest per equal step: the lane from 0 to 3,
## or -1 for a rest. Only the order of the lanes and the gaps between them count, not the tempo. Written in the .chrp
## file's header as, for example, [code]cue: 2 2 0 . 2 . 3[/code]. Empty for a song with no cue.
@export var cue: Array[int] = []

## The parts the user can select from when playing this song.
@export var parts: Array[SongPart] = []

func _to_string() -> String:
	return "Song(%s, %s, %d/4 @ %d bpm)" % [title, artist, bpb, bpm] 
