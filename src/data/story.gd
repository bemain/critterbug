extends Node
## What has happened in the story, as named flags that dialogue reads and sets. A dialogue file can use any flag name
## without code: [code]if flag("met_snail")[/code] and [code]do set_flag("met_snail")[/code]. Later, songs will set
## flags too.
##
## There is one saved story. It is written every time a flag is set, so closing the game loses nothing. A save that
## can't be used is never written over: see [member problem].

## The version of the save's layout. Raise it when a change means older games can't read new saves.
const VERSION := 1

const _SECTION := "story"

## Why the saved story can't be used.
enum Problem {
	NONE,
	UNREADABLE,  ## The file is damaged, or can't be opened.
	NEWER,  ## A newer version of the game wrote it.
}

## Where the story is saved. Setting it loads the story there, so tests can stay away from the player's own.
var save_path := "user://story.cfg":
	set(value):
		save_path = value
		_load()

## What is wrong with the saved story, if anything. While there is a problem the flags last only until the game closes,
## until [method start_new] moves the file aside.
var problem := Problem.NONE

var _flags: Dictionary[String, Variant] = {}


func _ready() -> void:
	_load()


## Whether anything has happened in the story yet.
func has_begun() -> bool:
	return not _flags.is_empty()


## The value of flag [param flag_name], or [code]false[/code] if it was never set.
func flag(flag_name: String) -> Variant:
	return _flags.get(flag_name, false)


## Set flag [param flag_name] to [param value], and save the story.
func set_flag(flag_name: String, value: Variant = true) -> void:
	_flags[flag_name] = value
	if problem == Problem.NONE:
		_save()


## Forget everything and start a new story. The old save is erased, but one that can't be used is kept under another
## name, since a newer version of the game or a person may still be able to read it.
func start_new() -> void:
	_flags.clear()
	if not FileAccess.file_exists(save_path):
		problem = Problem.NONE
		return
	var error: Error
	if problem == Problem.NONE:
		error = DirAccess.remove_absolute(save_path)
	else:
		var time := Time.get_datetime_string_from_system().replace(":", "-")
		error = DirAccess.rename_absolute(save_path, "%s-unused-%s.%s" % [save_path.get_basename(), time, save_path.get_extension()])
		if error == OK:
			problem = Problem.NONE
	if error != OK:
		push_error("Couldn't clear the old story at %s: %s" % [save_path, error_string(error)])


func _load() -> void:
	_flags.clear()
	problem = Problem.NONE
	if not FileAccess.file_exists(save_path):
		return
	var file := ConfigFile.new()
	var error := file.load(save_path)
	var version: Variant = file.get_value(_SECTION, "version", 0)
	var flags: Variant = file.get_value(_SECTION, "flags", "")
	if error == OK and version is int and version > VERSION:
		problem = Problem.NEWER
	elif error != OK or not version is int or version < 1 or not _are_flags(flags):
		problem = Problem.UNREADABLE
	else:
		_flags.assign(flags)


func _are_flags(value: Variant) -> bool:
	return value is Dictionary and value.keys().all(func(key): return key is String)


## Write the story to a new file and then put it in the old one's place, so a crash halfway leaves the old one whole.
func _save() -> void:
	var file := ConfigFile.new()
	file.set_value(_SECTION, "version", VERSION)
	# One value rather than one per flag, so a file that is cut short can't pass for a story with fewer flags.
	file.set_value(_SECTION, "flags", _flags)
	var text := file.encode_to_text()
	var new_path := save_path + ".new"
	var error := _write(new_path, text)
	if error == OK:
		error = DirAccess.rename_absolute(new_path, save_path)
	if error != OK:
		push_error("Couldn't save the story to %s: %s" % [save_path, error_string(error)])


## Write [param text] to a file at [param path], and read it back: on a full disk, writing can fail without an error.
func _write(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK if FileAccess.get_file_as_string(path) == text else ERR_FILE_CANT_WRITE
