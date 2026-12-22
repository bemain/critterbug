class_name BandCharacter extends CharacterBody3D
## A band member walking in the world: their player's painted creature, recoloured in their player's
## colour and turned to face the way they walk, moved by their player's device. The band are
## bug-sized critters in a world of giant grass, so a character is about 1 unit tall.
##
## Where grass or a rock hides a character from the camera, a see-through silhouette in their
## colour is drawn over whatever is in front, so every player can find themselves.

## The colour of each player number, P1 to P4, painted to sit in the scene.
const COLORS: Array[Color] = [
	Color(0.72, 0.26, 0.2), Color(0.25, 0.45, 0.72), Color(0.35, 0.6, 0.3), Color(0.88, 0.8, 0.34),
]
## The creature of each player number, P1 to P4.
const CREATURES: Array[String] = ["squeezebox", "tubabeetle", "marimbug", "hornmoth"]

## How fast a character walks, in units per second.
const SPEED := 2.5

const HEIGHT := 1.0
const RADIUS := 0.25

## The slowest walk that turns a character, in units per second, so a resting stick doesn't.
const FACING_MIN_SPEED := 0.05

## The player this character belongs to.
var player: Player

## Where this character wants to go this physics frame, on the ground plane, before the band holds
## it back.
var wanted_velocity := Vector3.ZERO

## How this character looks.
var creature: CreatureSprite


func _init(player: Player) -> void:
	self.player = player
	name = "P%d" % player.number
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = HEIGHT
	capsule.radius = RADIUS
	shape.shape = capsule
	shape.position.y = HEIGHT / 2
	add_child(shape)
	var index := (player.number - 1) % COLORS.size()
	creature = CreatureSprite.new(CREATURES[index], COLORS[index])
	add_child(creature)


## Read the player's device into [member wanted_velocity]; see [method MoveInput.vector] for [param is_playing].
func read_input(is_playing := false) -> void:
	var push := Vector2.ZERO
	for device: int in player.devices:
		push += MoveInput.vector(device, is_playing)
	push = push.limit_length(1.0)
	wanted_velocity = Vector3(push.x, 0, push.y) * SPEED


## Walk with [param ground_velocity], facing that way, falling with gravity, and slide along
## whatever is in the way.
func walk(ground_velocity: Vector3, delta: float) -> void:
	if ground_velocity.length() > FACING_MIN_SPEED:
		creature.facing = ground_velocity.normalized()
	velocity.x = ground_velocity.x
	velocity.z = ground_velocity.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= ProjectSettings.get_setting("physics/3d/default_gravity") * delta
	move_and_slide()
