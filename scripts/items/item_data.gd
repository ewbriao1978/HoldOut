class_name ItemData
extends Resource
## Dados de um tipo de item. Cada tipo é um arquivo .tres com o nome do id,
## e tem uma cena com o mesmo nome em scenes/items.

const DATA_PATH := "res://resources/items/%s.tres"
const SCENE_PATH := "res://scenes/items/%s.tscn"

## Identificador interno, em inglês. Não aparece na tela.
@export var id: StringName
## Chaves de tradução do nome e do texto que aparece na bolsa.
@export var name_key: String
@export var description_key: String
@export var icon: Texture2D

@export_group("Na bolsa")
## Espaços que ocupa. Zero: item de história, que não pesa nem se larga.
@export_range(0, 2) var spaces := 1
## Quantos iguais cabem juntos.
@export var stack_limit := 1
## Usos de um item que não some ao ser usado, como os goles da garrafa.
@export var charges := 0

@export_group("Alimento")
## Fome e sede que matam. Em um item com usos, o valor é de cada uso.
@export var nutrition := 0.0
@export var hydration := 0.0


@export_group("Curativo")
## Dor que tira. Zero: não serve de curativo.
@export var pain_relief := 0.0
## Parte do veneno restante que corta.
@export_range(0.0, 1.0) var venom_relief := 0.0


@export_group("Acampamento")
## Seco: pega fogo fácil.
@export var is_tinder := false
@export var gives_flame := false


## Verdadeiro para o que some ao ser comido.
func is_food() -> bool:
	return charges == 0 and (nutrition > 0.0 or hydration > 0.0)


func is_remedy() -> bool:
	return pain_relief > 0.0


func is_story() -> bool:
	return spaces == 0


## A cena do item no mundo. Não é uma propriedade porque a cena já usa este
## arquivo: um apontar para o outro faria uma volta sem fim ao carregar.
func scene() -> PackedScene:
	return load(SCENE_PATH % id)


static func exists(item: Variant) -> bool:
	return item is String and item.is_valid_identifier() and ResourceLoader.exists(DATA_PATH % item)


static func by_id(item: String) -> ItemData:
	return load(DATA_PATH % item)
