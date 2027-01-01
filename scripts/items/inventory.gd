class_name Inventory
extends Node
## O que o personagem carrega: espaços, e não quilos.
##
## Não conhece o jogador nem a tela. Guarda, tira e avisa por Signal.

## Emitido sempre que algo entra, sai, enche ou esvazia.
signal changed

const BOTTLE := "water_bottle"
const CLOTH := "cloth"
const BACKPACK := "backpack"
const KIT := "first_aid_kit"
const MONEY := "money"

@export var config: InventoryConfig

var stacks: Array[ItemStack] = []
## Usada nas costas: não ocupa espaço nem se larga.
var has_backpack := false


func capacity() -> int:
	return config.backpack if has_backpack else config.pockets


func used() -> int:
	var total := 0
	for stack in stacks:
		total += stack.data.spaces
	return total


## Quanto correr cansa a mais com a bolsa quase cheia.
func run_factor() -> float:
	return config.heavy_run_factor if used() > capacity() * config.heavy_ratio else 1.0


func can_add(data: ItemData) -> bool:
	return data.id == BACKPACK or _open_stack(data) != null or used() + data.spaces <= capacity()


## Guarda um item. Devolve falso, sem mudar nada, se não couber.
func add(data: ItemData, charge := -1) -> bool:
	if not can_add(data):
		return false
	if data.id == BACKPACK:
		has_backpack = true
		changed.emit()
		return true
	var stack := _open_stack(data)
	if stack:
		stack.amount += 1
	else:
		stacks.append(ItemStack.new(data, charge))
	changed.emit()
	return true


func remove(stack: ItemStack, amount := 1) -> void:
	stack.amount -= amount
	if stack.amount <= 0:
		stacks.erase(stack)
	changed.emit()


func set_charge(stack: ItemStack, charge: int) -> void:
	stack.charge = clampi(charge, 0, stack.data.charges)
	changed.emit()


func find(id: String) -> ItemStack:
	for stack in stacks:
		if stack.data.id == id:
			return stack
	return null


func count(data: ItemData) -> int:
	var total := 0
	for stack in stacks:
		if stack.data == data:
			total += stack.amount
	return total


## Tira esta quantidade, de uma pilha ou de várias.
func take(data: ItemData, amount: int) -> void:
	for stack: ItemStack in stacks.duplicate():
		if stack.data == data and amount > 0:
			var part := mini(stack.amount, amount)
			amount -= part
			remove(stack, part)


## Algo seco para começar o fogo. O dinheiro vai primeiro: não serve para mais nada.
func tinder() -> ItemStack:
	var best: ItemStack = null
	for stack in stacks:
		if stack.data.is_tinder and (best == null or stack.data.id == MONEY):
			best = stack
	return best


func bottle() -> ItemStack:
	return find(BOTTLE)


func kit() -> ItemStack:
	return find(KIT)


## Gasta um uso de um item com usos, ou um dos iguais.
func spend(stack: ItemStack) -> void:
	if stack.data.charges > 1 and stack.charge > 1:
		set_charge(stack, stack.charge - 1)
	else:
		remove(stack)


func clear() -> void:
	stacks.clear()
	has_backpack = false
	changed.emit()


## Números como float: é assim que o JSON os devolve. "bundle" é o nome antigo,
## da trouxa que a mochila substituiu: mantido para os jogos salvos abrirem.
func save_state() -> Dictionary:
	var items := []
	for stack in stacks:
		items.append([String(stack.data.id), float(stack.amount), float(stack.charge)])
	return {"bundle": has_backpack, "items": items}


func load_state(state: Dictionary) -> void:
	stacks.clear()
	has_backpack = state.bundle
	for item: Array in state["items"]:
		var stack := ItemStack.new(ItemData.by_id(item[0]), int(item[2]))
		stack.amount = int(item[1])
		stacks.append(stack)
	changed.emit()


static func is_state(state: Variant) -> bool:
	if not state is Dictionary or not state.get("bundle") is bool or not state.get("items") is Array:
		return false
	return state["items"].all(func(item: Variant) -> bool:
		return (item is Array and item.size() == 3 and ItemData.exists(item[0])
			and item[1] is float and item[1] >= 1.0 and item[2] is float and item[2] >= 0.0))


## Uma pilha do mesmo item que ainda tenha lugar.
func _open_stack(data: ItemData) -> ItemStack:
	for stack in stacks:
		if stack.data.id == data.id and stack.amount < data.stack_limit:
			return stack
	return null
