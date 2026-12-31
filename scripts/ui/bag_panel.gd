class_name BagPanel
extends CanvasLayer
## A bolsa na tela: o que ele carrega e o que dá para fazer com cada coisa.
##
## Não pausa o jogo. Enquanto está aberta, o jogador não ouve comandos; as
## regras continuam nele e no inventário.

const TILE := 84.0
const GAP := 8.0
const MARKED := Color(1.0, 0.95, 0.75)
const EMPTY_TILE := preload("res://resources/ui/empty_tile.tres")
const UNMARKED := Color(0.78, 0.78, 0.74)

@export var player: Player

## O item escolhido, que continua escolhido quando a lista muda.
var _chosen: ItemStack

@onready var _title: Label = %Title
@onready var _spaces: Label = %Spaces
@onready var _heavy: Label = %Heavy
@onready var _tiles: HFlowContainer = %Tiles
@onready var _mementos_title: Label = %MementosTitle
@onready var _mementos: HFlowContainer = %Mementos
@onready var _name: Label = %ItemName
@onready var _charges: Label = %Charges
@onready var _description: Label = %Description
@onready var _use: Button = %Use
@onready var _fill: Button = %Fill
@onready var _bundle: Button = %Bundle
@onready var _drop: Button = %Drop


func _ready() -> void:
	visible = false
	set_process(false)
	_tiles.add_theme_constant_override("h_separation", int(GAP))
	_tiles.add_theme_constant_override("v_separation", int(GAP))
	_use.pressed.connect(func() -> void: player.use(_chosen))
	_fill.pressed.connect(player.fill_bottle)
	_drop.pressed.connect(func() -> void: player.drop(_chosen))
	_bundle.pressed.connect(player.inventory.make_bundle)
	%Close.pressed.connect(close)
	player.inventory.changed.connect(_on_changed)
	player.health.hurt.connect(func(_attack: Attack, _from: Vector3) -> void: close())
	player.health.died.connect(func(_cause: String) -> void: close())


## O estado dos botões depende do lugar e do que as mãos estão fazendo.
func _process(_delta: float) -> void:
	_update_buttons()


## Antes da interface e da câmera, que também usam Esc.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("bag"):
		if visible:
			close()
		else:
			open()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()


func open() -> void:
	if player.health.is_dead or not player.is_on_floor():
		return
	visible = true
	set_process(true)
	player.is_browsing = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()


func close() -> void:
	if not visible:
		return
	visible = false
	set_process(false)
	player.is_browsing = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_changed() -> void:
	if visible:
		_rebuild()


## Refaz os quadros. Os maiores vêm antes, para não sobrar buraco na grade.
func _rebuild() -> void:
	var bag := player.inventory
	for tile in _tiles.get_children() + _mementos.get_children():
		tile.get_parent().remove_child(tile)
		tile.queue_free()
	var stacks := bag.stacks.duplicate()
	stacks.sort_custom(func(a: ItemStack, b: ItemStack) -> bool: return a.data.spaces > b.data.spaces)
	if _chosen not in stacks:
		_chosen = stacks[0] if stacks else null
	for stack: ItemStack in stacks:
		(_mementos if stack.data.is_story() else _tiles).add_child(_tile(stack))
	for i in bag.capacity() - bag.used():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(TILE, TILE)
		empty.add_theme_stylebox_override("panel", EMPTY_TILE)
		_tiles.add_child(empty)
	_title.text = "BAG_BUNDLE" if bag.has_bundle else "BAG_POCKETS"
	_spaces.text = tr("BAG_SPACES").format({"used": bag.used(), "total": bag.capacity()})
	_heavy.visible = bag.run_factor() > 1.0
	_mementos_title.visible = _mementos.get_child_count() > 0
	_show_chosen()
	_focus_chosen.call_deferred()


func _tile(stack: ItemStack) -> Button:
	var button := Button.new()
	var width := maxi(stack.data.spaces, 1)
	button.custom_minimum_size = Vector2(TILE * width + GAP * (width - 1), TILE)
	button.icon = stack.data.icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.set_meta("stack", stack)
	var corner := Label.new()
	corner.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if stack.data.charges > 0:
		corner.text = "%d/%d" % [stack.charge, stack.data.charges]
	elif stack.amount > 1:
		corner.text = str(stack.amount)
	button.add_child(corner)
	button.focus_entered.connect(_choose.bind(stack))
	return button


func _choose(stack: ItemStack) -> void:
	_chosen = stack
	_show_chosen()


func _show_chosen() -> void:
	for tile in _tiles.get_children() + _mementos.get_children():
		if tile is Button:
			tile.self_modulate = MARKED if tile.get_meta("stack") == _chosen else UNMARKED
	_charges.visible = _chosen != null and _chosen.data.charges > 0
	_name.text = _chosen.data.name_key if _chosen else ""
	_description.text = _chosen.data.description_key if _chosen else "BAG_EMPTY"
	if _charges.visible:
		_charges.text = tr("BAG_SIPS").format({"left": _chosen.charge, "total": _chosen.data.charges})
	_update_buttons()


func _update_buttons() -> void:
	var bag := player.inventory
	var is_bottle := _chosen != null and _chosen == bag.bottle()
	var is_food := _chosen != null and _chosen.data.is_food()
	_use.visible = is_food or is_bottle
	_use.text = "BAG_DRINK" if is_bottle else "BAG_EAT"
	_use.disabled = not player.can_use_hands() or is_bottle and _chosen.charge == 0
	_fill.visible = is_bottle
	_fill.disabled = not player.can_fill_bottle()
	_bundle.visible = _chosen != null and _chosen == bag.find(Inventory.CLOTH) and bag.can_make_bundle()
	_drop.visible = _chosen != null and not _chosen.data.is_story()
	_drop.disabled = player.is_occupied()


## Sem um botão em foco, o teclado e o controle não navegam.
func _focus_chosen() -> void:
	if not visible:
		return
	for tile in _tiles.get_children() + _mementos.get_children():
		if tile is Button and tile.get_meta("stack") == _chosen:
			tile.grab_focus()
			return
	%Close.grab_focus()
