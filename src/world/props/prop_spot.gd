@tool
class_name PropSpot extends Marker3D
## A hand-placed spot of painted props under an area's PaintedProps: one card, or a cluster of them. Which images it
## picks follows from its name, so a spot looks the same every visit and moving it doesn't reshuffle it.

enum Kind { CLUSTER, BOULDER, GRASS, TUFT, MUSHROOM, PEBBLE, LANTERN, GLOWCAP, TREE, STEM, BELL }

## Giant plants: a card that blocks the band at its trunk or stems. The flowers drop petals around them.
const PLANTS := [Kind.TREE, Kind.STEM, Kind.BELL]
const PETALS_PER_FLOWER := 3

## Image choices per kind of single card.
const IMAGES := {
	Kind.BOULDER: ["boulder1", "boulder2", "boulder3", "boulder4"],
	Kind.GRASS: ["tall1", "tall2", "tall3"],
	Kind.TUFT: ["tuft1", "tuft2", "tuft3"],
	Kind.MUSHROOM: ["mushrooms"],
	Kind.PEBBLE: ["bit1", "bit2", "bit3", "bit4", "bit5"],
	Kind.LANTERN: ["lantern1", "lantern2"],
	Kind.GLOWCAP: ["glowcap1", "glowcap2", "glowcap3"],
	Kind.TREE: ["tree"],
	Kind.STEM: ["stem1", "stem2", "stem3"],
	Kind.BELL: ["bell"],
}

@export var kind := Kind.CLUSTER:
	set(value):
		kind = value
		_changed()
## A single card's height in units. A cluster's scale: 1 is a boulder about 1.1 units tall with grass around it.
@export var size := 1.0:
	set(value):
		size = value
		_changed()
## Whether a cluster's or a boulder's boulder blocks the band.
@export var solid := true


func _ready() -> void:
	set_notify_transform(Engine.is_editor_hint())


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_changed()


## Adds this spot's cards to [param props]. A cluster is a boulder with tall grass on its outer side and tufts,
## twigs and, in half of them, a mushroom clump on its inner side; outer is the spot's +x, so turn the spot to face the path with -x.
func dress(props: PaintedProps) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(name))
	var at := global_position
	if kind in PLANTS:
		props.plant(pick(rng, kind), at, size, rng)
		if kind != Kind.TREE:
			for i in PETALS_PER_FLOWER:
				var spread := Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
				props.lie("petal%d" % rng.randi_range(1, 8), at + spread, rng.randf_range(0.26, 0.45), rng)
		return
	if kind != Kind.CLUSTER:
		props.stand(pick(rng, kind), at, size, rng, solid and kind == Kind.BOULDER)
		return
	var k := size
	var out := (global_basis.x * Vector3(1, 0, 1)).normalized()
	var along := Vector3(-out.z, 0, out.x)
	for i in 2:
		props.lie("twig%d" % rng.randi_range(1, 6), at - out * rng.randf_range(0.4, 1.0) + along * rng.randf_range(-0.8, 0.8),
				rng.randf_range(0.25, 0.4) * k, rng)
	props.stand(pick(rng, Kind.BOULDER), at + out * 0.25 * k, 1.1 * k, rng, solid)
	for i in 3:
		props.stand(pick(rng, Kind.GRASS), at + (out * rng.randf_range(0.0, 0.6) + along * rng.randf_range(-0.7, 0.7)) * k,
				rng.randf_range(0.8, 1.3) * k, rng)
	for i in 3:
		props.stand(pick(rng, Kind.TUFT), at - out * rng.randf_range(0.3, 0.8) * k + along * rng.randf_range(-0.8, 0.8) * k,
				rng.randf_range(0.18, 0.26), rng)
	if rng.randf() < 0.5:
		props.stand(pick(rng, Kind.MUSHROOM), at - out * 0.55 * k + along * rng.randf_range(-0.4, 0.4) * k, 0.3 * k, rng)


static func pick(rng: RandomNumberGenerator, from: Kind) -> String:
	var images: Array = IMAGES[from]
	return images[rng.randi() % images.size()]


func _changed() -> void:
	if Engine.is_editor_hint() and get_parent() is PaintedProps:
		get_parent().queue_rebuild()
