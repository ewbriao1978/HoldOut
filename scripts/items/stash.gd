class_name Stash
extends Interactable
## Um lugar que guarda itens, como a mala. É filho do modelo que se destaca.
##
## Quem revista leva o que couber; o resto continua ali.

const GROUP := &"stash"

## Identificador no ponto salvo.
@export var id: StringName
@export var name_key: String
## Frase ao revistar pela primeira vez. Vazia: só a lista do que foi pego.
@export var notice_key: String
## O que há dentro, na ordem em que sai. Repetido, vale por vários.
@export var contents: Array[ItemData]

## Verdadeiro se a última revista rendeu uma trouxa.
var gave_bundle := false

## O que ainda está dentro.
var remaining: Array[ItemData] = []


func _ready() -> void:
	add_to_group(GROUP)
	_set_remaining(contents)


## Passa para a bolsa o que couber e devolve o que saiu. Havendo tecido, quem
## só tem os bolsos amarra antes uma trouxa: senão, bolsos cheios deixariam
## para trás justo o que dá mais espaço.
func search(bag: Inventory) -> Array[ItemData]:
	gave_bundle = bag.tie_bundle(remaining)
	var taken: Array[ItemData] = []
	var left: Array[ItemData] = []
	for item in remaining:
		if bag.add(item):
			taken.append(item)
		else:
			left.append(item)
	_set_remaining(left)
	return taken


func save_state() -> Array:
	return remaining.map(func(item: ItemData) -> String: return String(item.id))


func load_state(items: Array) -> void:
	var left: Array[ItemData] = []
	for item: String in items:
		left.append(ItemData.by_id(item))
	_set_remaining(left)


## Volta ao que tinha no começo do jogo.
func reset() -> void:
	_set_remaining(contents)


func prompt_key() -> String:
	return "PROMPT_SEARCH"


static func is_state(state: Variant) -> bool:
	return state is Array and state.all(ItemData.exists)


## Vazio, deixa de se oferecer.
func _set_remaining(items: Array[ItemData]) -> void:
	remaining = items.duplicate()
	collision_layer = 0 if remaining.is_empty() else Interactor.ITEM_MASK


func _model() -> Node:
	return get_parent()
