class_name PickupItem
extends Area3D
## Um item que pode ser pego. Não conhece o jogador: só sabe se mostrar
## destacado e ir para a mão de quem o pegar.

const HIGHLIGHT: Material = preload("res://resources/materials/item_highlight.tres")
## Tempo, em segundos, para o item se ajeitar na mão.
const SETTLE_TIME := 0.12

@export var data: ItemData


func set_highlighted(enabled: bool) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D"):
		mesh.material_overlay = HIGHLIGHT if enabled else null


## Passa a acompanhar a mão e deixa de ser um item do cenário.
func take(hand: Node3D) -> void:
	set_highlighted(false)
	collision_layer = 0
	reparent(hand)
	create_tween().tween_property(self, "position", Vector3.ZERO, SETTLE_TIME)
