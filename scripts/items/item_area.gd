class_name ItemArea
extends Node3D
## Os itens de uma região. Lembra quais existiam no começo, para saber quais
## foram pegos e pôr de volta os que um ponto salvo ainda tinha.

## Nome do item: [cena, lugar].
var _origin := {}


func _ready() -> void:
	for item in get_children():
		_origin[String(item.name)] = [load(item.scene_file_path), item.transform]


## Nomes dos itens que já foram pegos.
func save_state() -> Array:
	return _origin.keys().filter(func(item: String) -> bool: return not has_node(item))


func load_state(taken: Array) -> void:
	for item: String in _origin:
		var node := get_node_or_null(item)
		if node and item in taken:
			remove_child(node)
			node.queue_free()
		elif node == null and item not in taken:
			node = (_origin[item][0] as PackedScene).instantiate()
			node.name = item
			node.transform = _origin[item][1]
			add_child(node)


static func is_state(state: Variant) -> bool:
	return state is Array and state.all(func(item: Variant) -> bool: return item is String)
