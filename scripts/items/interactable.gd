class_name Interactable
extends Area3D
## Algo ao alcance da mão: um item ou um lugar para revistar.
## Não conhece o jogador; só sabe se mostrar destacado.

## Material do destaque. Folhas usam outro, que respeita o recorte delas.
@export var highlight: Material = preload("res://resources/materials/item_highlight.tres")

## Altura, em metros, em que a mão o toca.
@export var grip := 0.0
## Alcance a mais, em metros, para algo comprido: a distância é até o centro.
@export var extra_reach := 0.0


func set_highlighted(enabled: bool) -> void:
	for mesh: MeshInstance3D in _model().find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = highlight if enabled else null


## Texto do comando na tela. Itens não usam: têm textos próprios.
func prompt_key() -> String:
	return ""


## Onde estão as malhas que se destacam.
func _model() -> Node:
	return self
