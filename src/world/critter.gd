class_name Critter extends Node3D
## A critter the band can talk to. When a player stands within [member talk_radius], a prompt shows above it, inside
## the view, and that player's confirm starts [member dialogue] at [member title].
##
## Its look and its collision are the one [code]Model[/code] child (for now the snail, a painted [CreatureSprite],
## [code]src/world/critters/Snail.tscn[/code]); swap that node to change the critter.

## The least room between the prompt and the edge of the view, in pixels.
const PROMPT_MARGIN := 16.0

## The conversation, as a Dialogue Manager file.
@export var dialogue: DialogueResource
## Where in [member dialogue] the conversation starts.
@export var title := "start"
## How close a player must be to talk, in units, from the middle of the critter.
@export var talk_radius := 2.5
## How high above the ground the prompt's middle is, in units; a little above the critter's head.
@export var prompt_height := 2.2

@onready var _prompt: Label = $Prompt


func _ready() -> void:
	add_to_group("critters")
	_prompt.visible = false


func _process(_delta: float) -> void:
	if _prompt.visible:
		_place_prompt()


## Whether [param character] is close enough to talk.
func can_talk_to(character: BandCharacter) -> bool:
	var offset := character.global_position - global_position
	return Vector2(offset.x, offset.z).length() <= talk_radius


## What [member dialogue] can use besides its own lines: the story's flags and, if this has a [SongListener] as a child,
## the songs it heard.
func dialogue_states() -> Array:
	return [Story] + get_children().filter(func(child: Node): return child is SongListener)


## Show the prompt if [param is_shown].
func show_prompt(is_shown: bool) -> void:
	_prompt.visible = is_shown


func _place_prompt() -> void:
	var above := get_viewport().get_camera_3d().unproject_position(global_position + Vector3(0, prompt_height, 0))
	var margin := Vector2(PROMPT_MARGIN, PROMPT_MARGIN)
	var last := get_viewport().get_visible_rect().size - _prompt.size - margin
	_prompt.position = (above - _prompt.size / 2).clamp(margin, last).round()
