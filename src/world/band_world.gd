extends Node3D
## The world the band walks in: one area at a time, with exits that lead from one area to the next.
##
## An area is its own scene. Its exits are [AreaExit]s, and its entrances are nodes in the
## [code]area_entrances[/code] group, named so an exit can point at them. When every player stands
## in an exit, the screen fades out, the next area replaces this one, the band appears at the
## matching entrance, and the screen fades back in. The players and their characters stay the same.
##
## [Critter]s in an area can be talked to: a player close to one presses confirm on their own
## device, and the conversation shows in a [DialogueBalloon]. Any player's confirm moves it on and
## any player picks a choice. The band stands still while it lasts, and doesn't travel.
##
## Any player can also start a [WorldPerformance] where the band stands, with the [code]perform[/code] action: the band
## picks a song and parts and plays it, walking with sticks and keys meanwhile. A small hint names the button while
## they can. During a song the [WorldMenu] pauses it and can stop it. Every [SongListener] near the band when the song
## ends hears what it played.
##
## While the band could start a song, its players can also play freely on the shoulder buttons ([FreePlay]), and a
## player who plays a song's cue starts that song for the band, with the parts they had last time.
##
## Any player can open the [WorldMenu], except while the band travels or talks. The band stands still
## while it is open. Devices that no player has are ignored, with one exception: while every player's
## gamepad is disconnected, any device can open the menu and leave, also from a conversation, so
## nobody is stuck. Leaving drops the conversation where it is.
##
## Run on its own, it spawns one keyboard player and one per connected gamepad, and leaving quits.
##
## In a debug build, F9 turns the area's dusk ([member PaintedLight.dusk]) on and off.

## The area the band starts in.
const FIRST_AREA := "res://src/world/World.tscn"
## How long the fade out, and the fade back in, take, in seconds.
const FADE_S := 0.4
## How long after a song the band can't talk or start another, in seconds. Lanes share buttons with confirm, so a last
## press on a lane would otherwise start a conversation.
const REST_S := 0.5

const _BALLOON: PackedScene = preload("res://src/ui/dialogue/DialogueBalloon.tscn")

## Emitted when the band has arrived in a new area and the screen has faded back in.
signal arrived(area: Node3D)

## Emitted when the band leaves the world from the [WorldMenu].
signal left()

## Emitted when the band is done playing [param song], having played [param progress] of it, from 0 to 1.
## [param is_finished] is whether it played to the end rather than stopped.
signal performance_ended(song: Song, progress: float, is_finished: bool)

var area: Node3D
var band: Band

## Names the button that starts a performance.
var _perform_hint: Label

## Covers the screen while the band travels.
var _fade: ColorRect
var _is_travelling := false
## The balloon of the conversation going on, if any.
var _balloon: DialogueBalloon

## Whether the band is in a conversation.
var is_talking: bool:
	get: return _balloon != null

## Picks and plays the band's songs.
var performance: WorldPerformance

## Plays the lanes while no song is going on, and listens for cues.
var _free_play: FreePlay

## When the band can talk and start a song again after the last one, in milliseconds of [method Time.get_ticks_msec].
var _rest_until_ms := 0

## The gamepads that have disconnected and not come back.
var _disconnected: Dictionary[int, bool] = {}

## The open menu, if any.
var _menu: WorldMenu

## Whether the menu is open.
var is_menu_open: bool:
	get: return _menu != null


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	add_child(PaintedFilter.new())
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_perform_hint = Label.new()
	_perform_hint.text = "Play a song: Q / X"
	_perform_hint.modulate.a = 0.7
	_perform_hint.add_theme_constant_override("outline_size", 6)
	_perform_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_perform_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	layer.add_child(_perform_hint)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	band = Band.new()
	add_child(band)
	performance = WorldPerformance.new()
	add_child(performance)
	performance.cancelled.connect(_hold_or_release_band)
	_free_play = FreePlay.new()
	_free_play.band = band
	_free_play.cue_played.connect(_perform)
	add_child(_free_play)
	performance.ended.connect(func(song: Song, progress: float, is_finished: bool):
		_rest_until_ms = Time.get_ticks_msec() + roundi(REST_S * 1000)
		_hold_or_release_band()
		for listener: SongListener in get_tree().get_nodes_in_group("song_listeners"):
			if area.is_ancestor_of(listener) and listener.can_hear(band.characters):
				listener.hear(song, progress, is_finished)
		performance_ended.emit(song, progress, is_finished))
	_load_area(FIRST_AREA)
	if get_tree().current_scene == self:
		band.spawn(Band.local_players())
		left.connect(get_tree().quit)


func _process(_delta: float) -> void:
	_perform_hint.visible = _can_perform()
	_free_play.is_listening = _can_perform()
	# A song starts from the part picker without a signal here, so check every frame.
	band.is_picking = performance.is_picking
	band.is_playing = performance.is_playing


func _physics_process(_delta: float) -> void:
	if _is_travelling or band.characters.is_empty():
		return
	for critter in _critters():
		critter.show_prompt(not is_talking and not is_menu_open and not performance.is_active and not _is_resting() and band.characters.any(critter.can_talk_to))
	# The band may have walked into an exit during the song, so it waits out the rest before travelling.
	if is_talking or is_menu_open or performance.is_active or _is_resting():
		return
	for exit: AreaExit in get_tree().get_nodes_in_group("area_exits"):
		if area.is_ancestor_of(exit) and exit.holds(band.characters):
			_travel(exit.to_area, exit.to_entrance)
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_pressed() and not event.is_echo() and event.keycode == KEY_F9:
		var light: PaintedLight = area.get_node_or_null("PaintedLight")
		if light:
			light.dusk = not light.dusk


func _input(event: InputEvent) -> void:
	var device := LaneInput.device_of(event)
	var is_press := event is InputEventKey or event is InputEventJoypadButton
	if is_press and not is_menu_open and not _is_travelling and event.is_action_pressed("world_menu") \
			and (_is_everyone_gone() or _is_in_band(device) and not is_talking and not performance.is_picking):
		get_viewport().set_input_as_handled()
		_open_menu(device)
		return
	if is_talking:
		# The balloon takes input from every device, so keep those outside the band from reaching it,
		# and every device while the menu is over it.
		if is_menu_open or not _is_in_band(device):
			get_viewport().set_input_as_handled()
		return
	if performance.is_picking:
		# The song list takes input from every device, like the balloon.
		if is_menu_open or not _is_in_band(device):
			get_viewport().set_input_as_handled()
		elif is_press and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			performance.cancel()
		return
	if is_menu_open or _is_travelling or performance.is_active or not is_press or _is_resting():
		return
	if event.is_action_pressed("perform") and _is_in_band(device):
		get_viewport().set_input_as_handled()
		_perform()
		return
	if not event.is_action_pressed("ui_accept"):
		return
	for character in band.characters:
		if not character.player.accepts(device):
			continue
		for critter in _critters():
			if critter.can_talk_to(character):
				get_viewport().set_input_as_handled()
				_talk(critter)
				return


## Whether a player in the band has [param device].
func _is_in_band(device: int) -> bool:
	return band.characters.any(func(c: BandCharacter): return c.player.accepts(device))


## Whether the band can start a performance now.
func _can_perform() -> bool:
	return not (band.characters.is_empty() or is_talking or is_menu_open or _is_travelling or performance.is_active or _is_resting())


## Whether a song has only just ended; see [constant REST_S].
func _is_resting() -> bool:
	return Time.get_ticks_msec() < _rest_until_ms


## Whether every player's device has disconnected. The keyboard never does.
func _is_everyone_gone() -> bool:
	return not band.characters.is_empty() and band.characters.all(func(c: BandCharacter):
		return c.player.devices.all(func(device: int): return _disconnected.has(device)))


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		_disconnected.erase(device)
	else:
		_disconnected[device] = true


## Let the band walk, unless it talks, travels or has the menu open. Whether it picks a song or plays one is passed on
## every frame in [method _process].
func _hold_or_release_band() -> void:
	band.set_physics_process(not (is_talking or is_menu_open or _is_travelling))


## Open the menu for [param device]; the band stands still until it closes. That device keeps it, also
## if a player's gamepad comes back meanwhile.
func _open_menu(device: int) -> void:
	_menu = WorldMenu.new(device, performance.is_playing)
	performance.pause()
	_hold_or_release_band()
	_menu.continued.connect(func():
		_close_menu()
		performance.resume())
	_menu.stop_chosen.connect(func():
		_close_menu()
		performance.stop())
	_menu.leave_chosen.connect(left.emit)
	add_child(_menu)


func _close_menu() -> void:
	_menu.queue_free()
	_menu = null
	_hold_or_release_band()


## Let the band pick a song and play it where it stands, or play [param song] right away.
func _perform(song: Song = null) -> void:
	var players: Array[Player] = []
	players.assign(band.characters.map(func(c: BandCharacter): return c.player))
	if song == null:
		performance.start(players)
	else:
		performance.play_now(song, players)
	_hold_or_release_band()


## The critters in the current area.
func _critters() -> Array[Critter]:
	var found: Array[Critter] = []
	for critter: Critter in get_tree().get_nodes_in_group("critters"):
		if area.is_ancestor_of(critter):
			found.append(critter)
	return found


## Start [param critter]'s conversation; the band stands still until it ends.
func _talk(critter: Critter) -> void:
	_balloon = _BALLOON.instantiate()
	_hold_or_release_band()
	add_child(_balloon)
	_balloon.tree_exited.connect(func():
		for state in critter.dialogue_states():
			if state is SongListener:
				state.mark_answered()
		_balloon = null
		_hold_or_release_band())
	_balloon.start(critter.dialogue, critter.title, critter.dialogue_states())


## Fade out, swap to [param scene]'s area, put the band at [param entrance], and fade back in.
func _travel(scene: String, entrance: StringName) -> void:
	_is_travelling = true
	_hold_or_release_band()
	await create_tween().tween_property(_fade, "color:a", 1.0, FADE_S).finished
	_load_area(scene)
	var marker := _entrance(entrance)
	band.move_to(marker.global_position)
	band.set_physics_process(true)
	await create_tween().tween_property(_fade, "color:a", 0.0, FADE_S).finished
	_is_travelling = false
	arrived.emit(area)


func _load_area(scene: String) -> void:
	if area != null:
		remove_child(area)
		area.queue_free()
	area = load(scene).instantiate()
	add_child(area)
	move_child(area, 0)
	# An area can have a camera of its own, which takes over the view when it enters the tree.
	band.camera.make_current()


func _entrance(entrance_name: StringName) -> Node3D:
	for node: Node3D in get_tree().get_nodes_in_group("area_entrances"):
		if area.is_ancestor_of(node) and node.name == entrance_name:
			return node
	push_error("No entrance named %s in %s" % [entrance_name, area.scene_file_path])
	return area
