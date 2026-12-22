class_name StoryMenu extends CenterContainer
## Lets the players continue the saved story or start a new one. A new one asks first if it would erase the old one.

signal continue_chosen()
signal new_chosen()
signal back_pressed()

var _message: Label
var _buttons: VBoxContainer


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	add_child(column)
	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_message)
	_buttons = VBoxContainer.new()
	_buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_buttons)


## Show the menu for the story as it is now.
func open() -> void:
	show()
	match Story.problem:
		Story.Problem.NONE:
			_offer("Story", {"Continue": continue_chosen.emit, "New story": _ask, "Back": back_pressed.emit})
		Story.Problem.UNREADABLE:
			_offer("The saved story can't be read.\nA new story keeps the old file under another name.",
					{"New story": new_chosen.emit, "Back": back_pressed.emit})
		Story.Problem.NEWER:
			_offer("The saved story is from a newer version of the game.\nA new story keeps the old file under another name.",
					{"New story": new_chosen.emit, "Back": back_pressed.emit})


func _ask() -> void:
	_offer("Start a new story?\nThis erases the saved one.", {"Keep the saved story": open, "Start a new story": new_chosen.emit})


## Show [param message] over a button for each of [param choices], from its text to what it does. The first is focused.
func _offer(message: String, choices: Dictionary[String, Callable]) -> void:
	_message.text = message
	for button in _buttons.get_children():
		_buttons.remove_child(button)
		button.queue_free()
	for text in choices:
		var button := Button.new()
		button.text = text
		button.pressed.connect(choices[text])
		_buttons.add_child(button)
	_buttons.get_child(0).grab_focus()
