class_name ItemArea
extends Node3D
## Os itens de uma região: os do cenário e os que o jogador largou.
##
## Lembra quais existiam no começo, para saber quais foram pegos e pôr de
## volta os que um ponto salvo ainda tinha.

## Só a região em que ele está recebe o que ele larga. Quem muda é Regions.
var is_active := true

## Nome do item: [cena, lugar, usos].
var _origin := {}


func _ready() -> void:
	for item: PickupItem in get_children():
		_origin[String(item.name)] = [load(item.scene_file_path), item.transform, item.charge]
	var player: Player = get_tree().get_first_node_in_group("player")
	if player:
		player.item_dropped.connect(func(data: ItemData, charge: int, place: Vector3) -> void:
			if is_active:
				drop(data, charge, place))


## Põe no chão um item largado.
func drop(data: ItemData, charge: int, place: Vector3) -> void:
	var item: PickupItem = data.scene().instantiate()
	# Nome próprio: com o nome da cena, passaria por um item do cenário.
	item.name = "Dropped"
	item.charge = charge
	item.rotation.y = randf() * TAU
	add_child(item, true)
	item.global_position = place


## Nomes dos itens do cenário que já foram pegos.
func save_state() -> Array:
	return _origin.keys().filter(func(item: String) -> bool: return not has_node(item))


func load_state(taken: Array) -> void:
	for item: String in _origin:
		var node := get_node_or_null(item)
		if node and item in taken:
			_discard(node)
		elif node == null and item not in taken:
			node = (_origin[item][0] as PackedScene).instantiate()
			node.name = item
			node.transform = _origin[item][1]
			node.charge = _origin[item][2]
			add_child(node)


## Tira do mundo um item do cenário, se ainda estiver lá.
func take_away(item: String) -> void:
	if has_node(item):
		_discard(get_node(item))


## Dos nomes dados, só os de comida. Em pontos gravados antes de a bolsa
## existir, o resto foi pego sem ir a lugar nenhum e precisa voltar.
func only_food(taken: Array) -> Array:
	return taken.filter(func(item: String) -> bool:
		if not _origin.has(item):
			return false
		var probe: PickupItem = _origin[item][0].instantiate()
		var is_food := probe.data.is_food()
		probe.free()
		return is_food)


## Itens largados: [id, usos, [x, y, z]].
func save_dropped() -> Array:
	var dropped := []
	for item: PickupItem in _dropped():
		var at := item.global_position
		dropped.append([String(item.data.id), float(item.charge), [at.x, at.y, at.z]])
	return dropped


func load_dropped(dropped: Array) -> void:
	for item in _dropped():
		_discard(item)
	for item: Array in dropped:
		drop(ItemData.by_id(item[0]), int(item[1]), Vector3(item[2][0], item[2][1], item[2][2]))


static func is_state(state: Variant) -> bool:
	return state is Array and state.all(func(item: Variant) -> bool: return item is String)


static func is_dropped(state: Variant) -> bool:
	return state is Array and state.all(func(item: Variant) -> bool:
		return (item is Array and item.size() == 3 and ItemData.exists(item[0]) and item[1] is float
			and item[2] is Array and item[2].size() == 3
			and item[2].all(func(number: Variant) -> bool: return number is float and is_finite(number))))


func _dropped() -> Array[Node]:
	return get_children().filter(func(item: Node) -> bool: return not _origin.has(String(item.name)))


func _discard(item: Node) -> void:
	remove_child(item)
	item.queue_free()
