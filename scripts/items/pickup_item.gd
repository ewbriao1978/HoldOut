class_name PickupItem
extends Interactable
## Um item que pode ser pego e vai para a mão de quem o pegar.

## Tempo, em segundos, para o item se ajeitar na mão.
const SETTLE_TIME := 0.12

@export var data: ItemData
## Usos que restam. Menos um: todos.
@export var charge := -1


## Passa a acompanhar a mão e deixa de ser um item do cenário.
func take(hand: Node3D) -> void:
	set_highlighted(false)
	collision_layer = 0
	reparent(hand)
	create_tween().tween_property(self, "position", Vector3.ZERO, SETTLE_TIME)
