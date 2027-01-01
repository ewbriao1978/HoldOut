class_name CampSpot
extends Interactable
## Lugar próprio para uma construção. A marca no chão só aparece na hora do uso:
## com todo o material na bolsa, por perto, e sem uma construção igual ali.
## Quem oferece e constrói é Building.

const GROUP := &"camp_spot"
## Tudo que Camp constrói entra neste grupo.
const BUILT_GROUP := &"built"
## Uma construção igual a esta distância dispensa o lugar, em metros.
const AROUND := 5.0

@export var kind: Buildable

## Building diz se o jogador já pode construir aqui.
var is_offered := false

@onready var _layer := collision_layer


func _ready() -> void:
	add_to_group(GROUP)
	_show_mark(false)


func _physics_process(_delta: float) -> void:
	_show_mark(is_offered and not is_taken())


func _show_mark(is_shown: bool) -> void:
	visible = is_shown
	collision_layer = _layer if is_shown else 0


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


func needs_approach() -> bool:
	return false


func prompt_key() -> String:
	return "PROMPT_SPOT_FIRE" if kind.needs_fire else "PROMPT_SPOT_BED"


## O ponto do lugar mais perto de quem chega: vale para a cama, comprida.
func reach_point(from: Vector3) -> Vector3:
	return nearest_on(self, Vector2(kind.size.x, kind.size.z), from)


func set_highlighted(_enabled: bool) -> void:
	pass
