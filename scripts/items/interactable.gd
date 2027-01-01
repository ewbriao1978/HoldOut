class_name Interactable
extends Area3D
## Algo ao alcance da mão: um item ou um lugar para revistar.
## Não conhece o jogador; só sabe se mostrar destacado.

## Material do destaque. Folhas usam outro, que respeita o recorte delas.
@export var highlight: Material = preload("res://resources/materials/item_highlight.tres")

## Altura, em metros, em que a mão o toca.
@export var grip := 0.0


func set_highlighted(enabled: bool) -> void:
	for mesh: MeshInstance3D in _model().find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = highlight if enabled else null


## Texto do comando na tela. Itens não usam: têm textos próprios.
func prompt_key() -> String:
	return ""


## O ponto que interessa a quem está em "from": para medir, mirar e tocar.
func reach_point(_from: Vector3) -> Vector3:
	return global_position


## Falso para o que se usa de onde se estiver, sem chegar a uma distância exata.
func needs_approach() -> bool:
	return true


## O ponto mais próximo de um retângulo deitado, um pouco acima do chão.
static func nearest_on(place: Node3D, size: Vector2, from: Vector3) -> Vector3:
	var local := place.global_transform.affine_inverse() * from
	return place.global_transform * Vector3(clampf(local.x, -size.x / 2.0, size.x / 2.0), 0.25, clampf(local.z, -size.y / 2.0, size.y / 2.0))


## Onde estão as malhas que se destacam.
func _model() -> Node:
	return self
