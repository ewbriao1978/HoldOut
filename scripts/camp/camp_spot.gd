class_name CampSpot
extends Node3D
## Lugar próprio para uma construção, com uma marca de vidro no chão.
##
## A marca só aparece na hora do uso: com o item escolhido na roda e Arthur por
## perto. Quem decide isso e constrói é Building.

const GROUP := &"camp_spot"
## Tudo que Camp constrói entra neste grupo.
const BUILT_GROUP := &"built"
## Uma construção igual a esta distância dispensa o lugar, em metros.
const AROUND := 5.0
## Folga da marca em volta da fogueira, e cantos da placa da cama, em metros.
const MARGIN := 0.16
const CORNER := 0.1
const FADE_SECONDS := 0.5

@export var kind: Buildable

## Building diz se é hora de mostrar o lugar.
var is_offered := false

var _strength := 0.0

@onready var _glass: MeshInstance3D = $Glass


func _ready() -> void:
	add_to_group(GROUP)
	# A da fogueira é redonda; a da cama, retangular e do tamanho dela.
	var size := Vector2(kind.size.x, kind.size.z)
	if kind.needs_fire:
		size += Vector2.ONE * MARGIN * 2.0
	else:
		_glass.set_instance_shader_parameter(&"corner", CORNER)
	_glass.scale = Vector3(size.x, 1.0, size.y)
	_glass.set_instance_shader_parameter(&"radii", size / 2.0)
	_glass.visible = false


func _process(delta: float) -> void:
	_strength = move_toward(_strength, float(is_offered), delta / FADE_SECONDS)
	_glass.visible = _strength > 0.0
	_glass.set_instance_shader_parameter(&"strength", _strength)


func is_taken() -> bool:
	return get_tree().get_nodes_in_group(BUILT_GROUP).any(func(thing: Node3D) -> bool:
		return thing.get_meta("kind") == String(kind.id) and thing.global_position.distance_to(global_position) < AROUND)


## O lugar livre mais próximo para esta construção; nulo se não há.
static func free_near(tree: SceneTree, wanted: StringName, point: Vector3) -> CampSpot:
	var best: CampSpot = null
	for spot: CampSpot in tree.get_nodes_in_group(GROUP):
		var distance := spot.global_position.distance_to(point)
		if spot.kind.id == wanted and distance < AROUND and not spot.is_taken():
			if best == null or distance < best.global_position.distance_to(point):
				best = spot
	return best


## Do ponto até a beira mais próxima do lugar, na horizontal.
func gap_from(from: Vector3) -> Vector3:
	var size := Vector2.ZERO if kind.needs_fire else Vector2(kind.size.x, kind.size.z)
	var gap := Interactable.nearest_on(self, size, from) - from
	return Vector3(gap.x, 0.0, gap.z)
