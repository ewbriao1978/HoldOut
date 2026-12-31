class_name ItemStack
extends RefCounted
## Itens iguais guardados juntos na bolsa.

var data: ItemData
var amount := 1
## Usos que restam, nos itens que têm usos.
var charge := 0


func _init(item: ItemData, left := -1) -> void:
	data = item
	charge = item.charges if left < 0 else left


func is_full() -> bool:
	return charge >= data.charges
