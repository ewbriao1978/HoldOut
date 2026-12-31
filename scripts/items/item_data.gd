class_name ItemData
extends Resource
## Dados de um tipo de item. Cada tipo é um arquivo .tres.

## Identificador interno, em inglês. Não aparece na tela.
@export var id: StringName
## Chave de tradução do nome.
@export var name_key: String

@export_group("Alimento")
## Fome e sede que matam. Zero nas duas: não se come.
@export var nutrition := 0.0
@export var hydration := 0.0


func is_food() -> bool:
	return nutrition > 0.0 or hydration > 0.0
