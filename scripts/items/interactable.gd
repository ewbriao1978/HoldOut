class_name Interactable
extends Area3D
## Algo ao alcance da mão: um item ou um lugar para revistar.
## Não conhece o jogador; só sabe se mostrar destacado.

const HIGHLIGHT: Material = preload("res://resources/materials/item_highlight.tres")


func set_highlighted(enabled: bool) -> void:
	for mesh: MeshInstance3D in _model().find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = HIGHLIGHT if enabled else null


## Onde estão as malhas que se destacam.
func _model() -> Node:
	return self
