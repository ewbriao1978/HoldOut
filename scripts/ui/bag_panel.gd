class_name BagPanel
extends CanvasLayer
## A faixa de itens, sempre na tela, e a ficha do item escolhido.
##
## Três jeitos de usar, sem pausar o jogo:
## - andando: os números usam direto; a roda escolhe, E ou o clique usa, e G larga;
## - segurando Tab: o cursor aparece. E ou o clique esquerdo usa, o direito abre a ficha;
## - com I (ou o controle): ele para, e as setas percorrem os itens.
## As regras continuam no jogador e no inventário.

const TILE := 72.0
const GAP := 6.0
const EMPTY_TILE := preload("res://resources/ui/empty_tile.tres")
const TILE_STYLE := preload("res://resources/ui/item_tile.tres")
const CHOSEN_STYLE := preload("res://resources/ui/item_tile_chosen.tres")
const HOVER_STYLE := preload("res://resources/ui/item_tile_hover.tres")
## Tempo que a escolha pela roda fica valendo, em segundos.
const PICK_SECONDS := 6.0
## 1 é sempre a garrafa e 2 é sempre o kit; os outros vêm depois.
const FIRST_FREE_KEY := 3
const LAST_KEY := 9

@export var player: Player

## Aberta com I: o jogador para, e o teclado ou o controle navega.
var is_open := false

## Tab segurado: o cursor aparece, mas ele continua andando.
var _is_peeking := false
## O item escolhido, que continua escolhido quando a lista muda.
var _chosen: ItemStack
var _hovered: ItemStack
var _pick_left := 0.0

@onready var _strip: Control = %Strip
@onready var _scroll: ScrollContainer = %Scroll
@onready var _left: Button = %Left
@onready var _right: Button = %Right
@onready var _tiles: HBoxContainer = %Tiles
@onready var _mementos: HBoxContainer = %Mementos
@onready var _spaces: Label = %Spaces
@onready var _heavy: Label = %Heavy
@onready var _tip: Control = %Tip
@onready var _tip_text: Label = %TipText
@onready var _card: Control = %Card
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %ItemName
@onready var _charges: Label = %Charges
@onready var _description: Label = %Description
@onready var _use: Button = %Use
@onready var _fill: Button = %Fill
@onready var _drop: Button = %Drop
@onready var _build: Button = %Build


func _ready() -> void:
	_card.visible = false
	_left.pressed.connect(_scroll_by.bind(-1))
	_right.pressed.connect(_scroll_by.bind(1))
	_use.pressed.connect(func() -> void: player.use(_chosen))
	_fill.pressed.connect(player.fill_bottle)
	_drop.pressed.connect(func() -> void: player.drop(_chosen))
	_build.pressed.connect(_build_chosen)
	player.inventory.changed.connect(_rebuild)
	player.health.hurt.connect(func(_attack: Attack, _from: Vector3) -> void: close())
	player.health.died.connect(_on_died)
	# Depois de usado, o item se solta: E volta a servir para o mundo.
	player.hand_use.started.connect(func(_stack: ItemStack, _kind: HandUse.Kind) -> void: _pick_left = 0.0)
	_rebuild()


func _notification(what: int) -> void:
	# Fora da janela, ninguém avisa que Tab foi solto.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _is_peeking:
		_peek(false)


## O estado dos botões depende do lugar e do que as mãos estão fazendo.
func _process(delta: float) -> void:
	# Com a marca do lugar à vista, a escolha espera por ele.
	if not player.building.shows_spot:
		_pick_left = maxf(_pick_left - delta, 0.0)
	player.chosen = _pointed()
	_mark_tiles()
	_update_arrows()
	_update_tip()
	if _card.visible:
		_update_buttons()
		_put_above(_card, _chosen)


## Antes da interface e da câmera, que também usam Esc, a roda e o clique.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("bag"):
		if is_open:
			close()
		else:
			open()
	elif event.is_action_pressed("show_cursor"):
		_peek(true)
	elif event.is_action_released("show_cursor"):
		_peek(false)
	elif is_open and event.is_action_pressed("ui_cancel"):
		close()
	elif is_open and event.is_action_pressed("interact") and _chosen:
		_use_now(_chosen)
	elif is_open and event.is_action_pressed("drop_item") and _chosen:
		player.drop_all(_chosen)
	elif event is InputEventMouseButton and event.pressed:
		if not _press_mouse(event.button_index):
			return
	elif event is InputEventKey and event.pressed and not event.echo:
		if not _press_number(event.physical_keycode - KEY_0):
			return
	else:
		return
	get_viewport().set_input_as_handled()


## Um clique fora dos itens só fecha a ficha: não devolve o mouse à câmera.
func _unhandled_input(event: InputEvent) -> void:
	if _has_cursor() and event is InputEventMouseButton and event.pressed:
		if not is_open:
			_card.visible = false
		get_viewport().set_input_as_handled()


func open() -> void:
	if is_open or player.health.is_dead or not player.is_on_floor():
		return
	is_open = true
	player.is_browsing = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()


## Fecha a ficha e devolve o comando ao jogador.
func close() -> void:
	_card.visible = false
	if not is_open:
		return
	is_open = false
	player.is_browsing = false
	_rebuild()
	if not _is_peeking:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _peek(shown: bool) -> void:
	if shown == _is_peeking or shown and player.health.is_dead:
		return
	_is_peeking = shown
	_pick_left = 0.0
	if is_open:
		return
	_card.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if shown else Input.MOUSE_MODE_CAPTURED


func _on_died(_cause: String) -> void:
	_peek(false)
	close()


func _has_cursor() -> bool:
	return is_open or _is_peeking


## Devolve se o botão do mouse foi aproveitado aqui.
func _press_mouse(button: MouseButton) -> bool:
	var way := int(button == MOUSE_BUTTON_WHEEL_DOWN) - int(button == MOUSE_BUTTON_WHEEL_UP)
	if way != 0:
		if _has_cursor():
			_scroll_by(way)
		else:
			_pick_next(way)
		return true
	if button == MOUSE_BUTTON_LEFT and not _has_cursor() and _pick_left > 0.0 and _chosen:
		_pick_left = PICK_SECONDS
		_use_now(_chosen)
		return true
	return false


## Escolhe o vizinho e o traz para a parte visível da faixa.
func _pick_next(way: int) -> void:
	var tiles := _item_tiles()
	if tiles.is_empty() or player.health.is_dead:
		return
	var at := tiles.find_custom(func(tile: Button) -> bool: return tile.get_meta("stack") == _chosen)
	# O primeiro giro só mostra o que já estava escolhido.
	if _pick_left > 0.0:
		at = wrapi(at + way, 0, tiles.size())
	_pick(tiles[maxi(at, 0)])


func _pick(tile: Button) -> void:
	_chosen = tile.get_meta("stack")
	_pick_left = PICK_SECONDS
	_scroll.ensure_control_visible(tile)


## Garrafa e kit têm comandos próprios no jogador, em 1 e 2.
func _press_number(number: int) -> bool:
	if number < FIRST_FREE_KEY or number > LAST_KEY or is_open:
		return false
	for tile in _item_tiles():
		if tile.get_meta("key") == number:
			_pick(tile)
			_use_now(_chosen)
			return true
	return false


## O item sob o cursor ou, sem cursor, o escolhido na roda.
func _pointed() -> ItemStack:
	if _has_cursor():
		return _hovered
	return _chosen if _pick_left > 0.0 else null


## Usa o item. Com o cursor, o que só se examina abre a ficha.
func _use_now(stack: ItemStack) -> void:
	var is_building := player.building.kind_using(stack.data) != null
	if _has_cursor() and _verb(stack) == "BAG_LOOK":
		_show_card(stack)
		return
	if is_building:
		# Fecha a ficha antes: ele constrói à vista.
		close()
	player.use(stack)


## Fecha a ficha antes: ele constrói à vista.
func _build_chosen() -> void:
	var kind := player.building.kind_using(_chosen.data)
	close()
	player.building.start(kind)


func _item_tiles() -> Array[Button]:
	var found: Array[Button] = []
	for tile in _tiles.get_children() + _mementos.get_children():
		if tile is Button:
			found.append(tile)
	return found


func _scroll_by(way: int) -> void:
	_scroll.scroll_horizontal += int(way * (TILE + GAP))


## Refaz os quadros: garrafa, kit, o resto na ordem em que foi pego e, por
## fim, os espaços livres e as lembranças.
func _rebuild() -> void:
	var bag := player.inventory
	for tile in _tiles.get_children() + _mementos.get_children():
		tile.get_parent().remove_child(tile)
		tile.queue_free()
	var stacks: Array[ItemStack] = []
	for stack: ItemStack in [bag.bottle(), bag.kit()]:
		if stack:
			stacks.append(stack)
	for stack in bag.stacks:
		if stack not in stacks:
			stacks.append(stack)
	if _chosen not in stacks:
		_chosen = stacks[0] if stacks else null
		_pick_left = 0.0
	_hovered = null
	var key := FIRST_FREE_KEY
	for stack in stacks:
		if stack.data.is_story() and not stack.data.gives_flame:
			_mementos.add_child(_tile(stack, 0))
		elif stack == bag.bottle():
			_tiles.add_child(_tile(stack, 1))
		elif stack == bag.kit():
			_tiles.add_child(_tile(stack, 2))
		else:
			_tiles.add_child(_tile(stack, key if key <= LAST_KEY else 0))
			key += 1
	for i in bag.capacity() - bag.used():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(TILE, TILE)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty.add_theme_stylebox_override("panel", EMPTY_TILE)
		_tiles.add_child(empty)
	_spaces.text = tr("BAG_SPACES").format({"used": bag.used(), "total": bag.capacity()})
	_heavy.visible = bag.run_factor() > 1.0
	var mode := Control.FOCUS_ALL if is_open else Control.FOCUS_NONE
	for button: Button in [_use, _fill, _drop, _build]:
		button.focus_mode = mode
	if is_open:
		_show_card(_chosen)
		_focus_chosen.call_deferred()
	elif _card.visible:
		_show_card(_chosen)


func _tile(stack: ItemStack, key: int) -> Button:
	var button := Button.new()
	var width := maxi(stack.data.spaces, 1)
	button.custom_minimum_size = Vector2(TILE * width + GAP * (width - 1), TILE)
	button.icon = stack.data.icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_ALL if is_open else Control.FOCUS_NONE
	button.set_meta("stack", stack)
	button.set_meta("key", key)
	if key > 0:
		button.add_child(_corner(str(key), Control.PRESET_TOP_LEFT, 13))
	if stack.data.charges > 0:
		button.add_child(_corner("%d/%d" % [stack.charge, stack.data.charges], Control.PRESET_BOTTOM_RIGHT, 15))
	elif stack.amount > 1:
		button.add_child(_corner("×%d" % stack.amount, Control.PRESET_BOTTOM_RIGHT, 17))
	button.gui_input.connect(_on_tile_input.bind(button))
	button.mouse_entered.connect(func() -> void: _hovered = stack)
	button.mouse_exited.connect(func() -> void: _hovered = null)
	button.focus_entered.connect(_choose.bind(stack))
	# Só o teclado e o controle chegam aqui: vão para os botões da ficha.
	button.pressed.connect(_focus_card)
	return button


func _corner(text: String, corner: Control.LayoutPreset, size: int) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.03, 0.9))
	label.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 4)
	if corner == Control.PRESET_BOTTOM_RIGHT:
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return label


func _on_tile_input(event: InputEvent, tile: Button) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	tile.accept_event()
	if not click.pressed or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	_choose(tile.get_meta("stack"))
	if click.button_index == MOUSE_BUTTON_LEFT:
		_use_now(_chosen)
	else:
		_show_card(_chosen)


func _choose(stack: ItemStack) -> void:
	_chosen = stack
	if is_open or _card.visible:
		_show_card(stack)


func _show_card(stack: ItemStack) -> void:
	_card.visible = stack != null
	if stack == null:
		return
	_chosen = stack
	_icon.texture = stack.data.icon
	_name.text = stack.data.name_key
	_description.text = stack.data.description_key
	_charges.visible = stack.data.charges > 0
	if _charges.visible:
		_charges.text = _charges_text(stack)
	_update_buttons()
	_card.reset_size()
	_put_above(_card, stack)


func _charges_text(stack: ItemStack) -> String:
	if stack.data.id == Torch.ITEM:
		return tr("BAG_MINUTES").format({"left": stack.charge})
	return tr("BAG_USES" if stack.data.is_remedy() else "BAG_SIPS").format({"left": stack.charge, "total": stack.data.charges})


## O que E ou o clique faz com o item.
func _verb(stack: ItemStack) -> String:
	if stack == player.inventory.bottle():
		return "BAG_DRINK"
	if stack.data.is_food():
		return "BAG_EAT"
	if stack.data.is_remedy():
		return "BAG_USE" if stack.data.venom_relief > 0.0 else "BAG_TREAT"
	if stack.data.id == Torch.ITEM:
		return "BAG_PUT_OUT" if player.torch.is_lit else "BAG_LIGHT"
	if player.building.can_make_torch(stack.data):
		return _build_text(player.building.torch)
	var kind := player.building.kind_using(stack.data)
	return _build_text(kind) if kind else "BAG_LOOK"


func _build_text(kind: Buildable) -> String:
	return tr(kind.name_key).format({"have": player.inventory.count(kind.item), "need": kind.amount})


func _update_buttons() -> void:
	var bag := player.inventory
	var verb := _verb(_chosen)
	var is_bottle := _chosen == bag.bottle()
	var kind := player.building.kind_using(_chosen.data)
	_use.visible = _chosen.data.is_food() or is_bottle or _chosen.data.is_remedy() or _chosen.data.id == Torch.ITEM
	_use.text = verb
	_use.disabled = not player.can_use_hands() or is_bottle and _chosen.charge == 0 or _chosen.data.is_remedy() and not player.can_treat(_chosen.data)
	_fill.visible = is_bottle
	_fill.disabled = not player.can_fill_bottle()
	_build.visible = kind != null
	if kind:
		_build.text = _build_text(kind)
		_build.disabled = not player.can_use_hands()
	_drop.visible = not _chosen.data.is_story()
	_drop.disabled = player.is_occupied()


func _mark_tiles() -> void:
	var is_marked := is_open or _card.visible or _pick_left > 0.0
	for tile in _item_tiles():
		var is_chosen: bool = is_marked and tile.get_meta("stack") == _chosen
		var style: StyleBox = CHOSEN_STYLE if is_chosen else TILE_STYLE
		if tile.get_theme_stylebox("normal") != style:
			for state: String in ["normal", "pressed", "focus"]:
				tile.add_theme_stylebox_override(state, style)
			tile.add_theme_stylebox_override("hover", CHOSEN_STYLE if is_chosen else HOVER_STYLE)


## As setas só acendem quando há mais itens daquele lado.
func _update_arrows() -> void:
	var bar := _scroll.get_h_scroll_bar()
	var room := bar.max_value - bar.page
	_left.disabled = _scroll.scroll_horizontal <= 0
	_right.disabled = _scroll.scroll_horizontal >= room - 1.0
	var has_more := room > 1.0
	_left.modulate.a = 1.0 if has_more else 0.0
	_right.modulate.a = 1.0 if has_more else 0.0


## Diz o que E e G fazem, em cima do item sob o cursor ou escolhido na roda.
func _update_tip() -> void:
	var stack := _pointed()
	_tip.visible = stack != null and not _card.visible
	if not _tip.visible:
		return
	var text := "%s  ·  [%s] %s" % [tr(stack.data.name_key), tr("BUTTON_INTERACT_KEYBOARD"), tr(_verb(stack))]
	if not stack.data.is_story():
		var other := player.swap_target(stack)
		text += "  ·  [%s] %s" % [tr("BUTTON_DROP_KEYBOARD"), tr("BAG_SWAP").format({"item": tr(other.data.name_key)}) if other else tr("BAG_DROP")]
	if text != _tip_text.text:
		_tip_text.text = text
		_tip.reset_size()
	_put_above(_tip, stack)


## Centra a caixa sobre o quadro do item, sem sair da tela.
func _put_above(box: Control, stack: ItemStack) -> void:
	for tile in _item_tiles():
		if tile.get_meta("stack") == stack:
			var strip := _strip.get_global_rect()
			var middle := clampf(tile.get_global_rect().get_center().x, strip.position.x, strip.end.x)
			var limit := box.get_viewport_rect().size.x - box.size.x - 8.0
			box.global_position = Vector2(clampf(middle - box.size.x / 2.0, 8.0, limit), strip.position.y - box.size.y - 8.0).round()


## Sem um botão em foco, o teclado e o controle não navegam.
func _focus_chosen() -> void:
	if not is_open:
		return
	for tile in _item_tiles():
		if tile.get_meta("stack") == _chosen:
			tile.grab_focus()


func _focus_card() -> void:
	for button: Button in [_use, _build, _fill, _drop]:
		if button.visible and not button.disabled:
			button.grab_focus()
			return
