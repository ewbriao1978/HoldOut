extends SceneTree
## Testa a bolsa: espaços, garrafa, mala, rádio, largar, tela e salvamento.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_inventory.gd

const FOLDER := "user://test_inventory"
const CLEARING := Vector2(-47, 44)
const STREAM_POINT := Vector2(-9, 21)
const SHELTER := Vector2(12, -66)
const BITE := preload("res://resources/fauna/goliath_bite.tres")

var _failures := 0
var _main: Node
var _player: Player
var _bag: Inventory
var _items: ItemArea
var _panel: BagPanel
var _game: SaveGame
var _events: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	_test_data()
	await _open_game()
	_test_spaces()
	await _test_tap_and_hold()
	await _test_bottle()
	await _test_filling()
	await _test_interruption()
	await _test_drop()
	await _test_swap()
	await _test_stashes()
	await _test_panel()
	await _test_strip()
	await _test_save()
	_main.free()
	_clean()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


## Cada item tem dados, cena, ícone e textos que combinam.
func _test_data() -> void:
	var portuguese := load("res://translations/ui.pt_BR.translation") as Translation
	for file in DirAccess.get_files_at("res://resources/items"):
		var id := file.get_basename()
		var data := ItemData.by_id(id)
		var item: PickupItem = data.scene().instantiate()
		var has_text := portuguese.get_message(data.name_key) != "" and portuguese.get_message(data.description_key) != ""
		_check(data.id == id and item.data == data and data.icon != null and has_text, "%s: dados, cena, ícone e textos combinam" % id)
		item.free()
	_check(not ItemData.exists("../segredo") and not ItemData.exists("nada") and not ItemData.exists(3.0), "um item desconhecido é recusado")


func _test_spaces() -> void:
	_bag.clear()
	_check(_bag.capacity() == 4 and _bag.used() == 0, "começa com 4 espaços vazios")
	for i in 3:
		_bag.add(_data("stone"))
	_check(_bag.used() == 1 and _bag.stacks.size() == 1, "três pedras ocupam um espaço")
	_bag.add(_data("stone"))
	_check(_bag.used() == 2, "a quarta abre outro")
	_check(is_equal_approx(_bag.run_factor(), 1.0), "com folga, correr custa o normal")
	_bag.add(_data("water_bottle"))
	_check(_bag.used() == 4 and is_equal_approx(_bag.run_factor(), 1.25), "a garrafa ocupa dois; cheia, a bolsa pesa na corrida")
	_check(not _bag.add(_data("tapereba")) and _bag.used() == 4, "cheia, recusa uma fruta")
	_check(_bag.can_add(_data("stone")), "mas uma pedra ainda completa a pilha")
	_check(_bag.add(_data("letter")) and _bag.used() == 4, "a carta não ocupa espaço")
	_bag.clear()
	_check(_bag.add(_data("backpack")) and _bag.capacity() == 10 and _bag.stacks.is_empty(), "a mochila dá mais 6 espaços e não ocupa nenhum")
	_bag.clear()
	_check(not _bag.has_backpack, "um jogo novo começa sem ela")


func _test_tap_and_hold() -> void:
	await _place(CLEARING)
	_player.hunger._set_value(40.0)
	var fruit := _spawn("tapereba")
	await _wait(0.3)
	await _tap(&"interact")
	await _wait(2.8)
	_check(not is_instance_valid(fruit) and _bag.find("tapereba") != null and _player.hunger.value < 40.5, "um toque guarda a fruta")
	fruit = _spawn("tapereba")
	await _wait(0.3)
	await _hold(&"interact")
	await _wait(2.8)
	_check(not is_instance_valid(fruit) and _bag.find("tapereba").amount == 1 and _player.hunger.value > 57.0, "segurar come na hora")
	# Comer da bolsa, andando.
	var before := _player.hunger.value
	var at := _player.global_position
	_player.use(_bag.find("tapereba"))
	Input.action_press("move_back")
	await _wait(_bag.config.eat_time * 0.4)
	_check(_player.hunger.value < before + 1.0 and _bag.find("tapereba") != null, "a fruta só some quando chega à boca")
	await _wait(_bag.config.eat_time)
	Input.action_release("move_back")
	_check(_bag.find("tapereba") == null and _player.hunger.value > before + 17.0, "come da bolsa")
	_check(_player.global_position.distance_to(at) > 0.8, "e pode andar enquanto come")
	# Bolsa cheia: o item fica.
	_bag.clear()
	for i in 2:
		_bag.add(_data("water_bottle"))
	var stone := _spawn("stone")
	await _wait(0.4)
	_events.clear()
	await _tap(&"interact")
	await _wait(0.3)
	_check(_events == ["cheia"] and is_instance_valid(stone) and not _player.is_occupied(), "sem espaço, avisa e deixa o item")
	stone.free()
	await _wait(0.1)
	_check(not (_main.get_node("Hud/%Prompt") as Label).visible, "se o item some do mundo, o comando some junto")
	await _place(CLEARING)
	fruit = _spawn("tapereba")
	_player.hunger._set_value(40.0)
	await _wait(0.3)
	await _hold(&"interact")
	await _wait(2.8)
	_check(not is_instance_valid(fruit) and _player.hunger.value > 57.0, "mas dá para comer com a bolsa cheia")
	_bag.clear()


func _test_bottle() -> void:
	# O jogo começa sob chuva fraca, que encheria a garrafa.
	(_main.get_node("Weather") as Weather).load_state({"state": 0.0, "time_left": 900.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})
	await _place(CLEARING)
	_bag.add(_data("water_bottle"), 2)
	var bottle := _bag.bottle()
	_player.thirst._set_value(30.0)
	var closest := [9.0]
	var measure := func() -> void:
		var held := _player.get_node("Body")._held as Node3D
		if is_instance_valid(held):
			var neck: Vector3 = held.global_transform * Vector3(0, 0.11, 0)
			closest[0] = minf(closest[0], neck.distance_to(_player.get_node("Body")._mouth()))
	process_frame.connect(measure)
	await _tap(&"use_bottle")
	await _wait(_bag.config.sip_time + 0.2)
	process_frame.disconnect(measure)
	_check(bottle.charge == 1 and absf(_player.thirst.value - 30.0 - bottle.data.hydration) < 0.5, "um toque bebe um gole (%.0f)" % _player.thirst.value)
	_check(closest[0] < 0.07, "o gargalo chega à boca (%.0f cm)" % (closest[0] * 100.0))
	_check(_player.get_node("Body")._held == null and not _player.is_occupied(), "depois, a garrafa some da mão")
	await _tap(&"use_bottle")
	await _wait(_bag.config.sip_time + 0.2)
	_events.clear()
	await _tap(&"use_bottle")
	await _wait(0.2)
	_check(bottle.charge == 0 and _events == ["vazia"] and not _player.is_occupied(), "vazia, avisa")
	_player.fill_bottle()
	_check(not _player.is_occupied(), "longe da água e sem chuva, não enche")


func _test_filling() -> void:
	var bottle := _bag.bottle()
	_player.thirst._set_value(100.0)
	bottle.charge = 1
	_player.use(bottle)
	_check(not _player.is_occupied(), "sem sede, ele não gasta o gole")
	bottle.charge = 0
	await _place(STREAM_POINT)
	var prompt: Label = _main.get_node("Hud/%Prompt")
	_check(not _player.drinking.is_available and _player.drinking.can_fill, "sem sede, ainda dá para encher")
	_check(prompt.visible and prompt.text == "[1] Segurar: encher a garrafa", "e a tela mostra como (%s)" % prompt.text)
	await _press(&"bag")
	_check(not prompt.visible, "com a bolsa aberta, o comando some")
	await _press(&"bag")
	await _wait(0.2)
	_check(prompt.visible, "e volta ao fechar")
	await _hold(&"use_bottle")
	_check(_player.drinking.is_busy() and _player.drinking.is_filling, "segurar 1 no igarapé começa a encher")
	await _wait(_player.drinking.duration())
	_check(bottle.is_full() and not _player.drinking.can_fill, "enche tudo")
	# Chuva.
	bottle.charge = 0
	var weather: Weather = _main.get_node("Weather")
	weather.load_state({"state": 2.0, "time_left": 300.0, "strength": 1.0, "clouds": 1.0, "rain": 1.0, "wetness": 1.0})
	await _place(SHELTER)
	await _wait(1.0)
	_player.fill_bottle()
	_check(_player.condition.rain < 0.05 and not _player.is_occupied(), "sob o abrigo, a chuva não enche")
	await _place(CLEARING)
	await _wait(1.0)
	await _hold(&"use_bottle")
	var at := _player.global_position
	Input.action_press("move_back")
	await _wait(3.0)
	_check(_player.global_position.distance_to(at) < 0.1 and bottle.charge == 0, "na chuva, ele espera parado")
	Input.action_release("move_back")
	await _wait(_bag.config.rain_time)
	_check(bottle.is_full() and not _player.is_occupied(), "e a garrafa enche")
	weather.load_state({"state": 0.0, "time_left": 900.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})


func _test_interruption() -> void:
	await _place(CLEARING)
	var bottle := _bag.bottle()
	_player.thirst._set_value(30.0)
	await _tap(&"use_bottle")
	await _wait(0.4)
	_player.health.take(BITE, _player.global_position)
	await _wait(0.1)
	_check(not _player.is_occupied() and bottle.charge == 3 and _player.get_node("Body")._held == null, "um golpe interrompe, e o gole não se perde")
	_player.health.revive()
	await _wait(1.0)


func _test_drop() -> void:
	_bag.clear()
	await _place(CLEARING)
	_bag.add(_data("water_bottle"), 1)
	_bag.add(_data("letter"))
	_player.drop(_bag.find("letter"))
	_check(_bag.find("letter") != null, "a carta não se larga")
	_player.drop(_bag.bottle())
	await _wait(0.4)
	_check(_player.is_occupied() and _bag.bottle() != null and is_instance_valid((_player.get_node("Body") as PlayerBody)._held), "ele se abaixa com a garrafa na mão")
	_player.hand_use.cancel()
	_check(_bag.bottle() != null and _items.save_dropped().is_empty(), "interrompido, não larga nada")
	await _wait(0.6)
	_player.drop(_bag.bottle())
	await _wait(_bag.config.drop_time + 0.3)
	_check(_bag.bottle() == null and _items.save_dropped().size() == 1, "larga a garrafa no chão")
	_check(_player.interactor.target is PickupItem and (_player.interactor.target as PickupItem).data.id == &"water_bottle", "ela fica ao alcance")
	await _tap(&"interact")
	await _wait(2.8)
	_check(_bag.bottle() != null and _bag.bottle().charge == 1 and _items.save_dropped().is_empty(), "e volta com a mesma água")


## Bolsa cheia diante de um item: a roda escolhe o que sai, e G troca.
func _test_swap() -> void:
	var hud := _main.get_node("Hud") as Hud
	var warning: Label = hud.get_node("%Warning")
	var prompt: Label = hud.get_node("%Prompt")
	_bag.clear()
	_items.load_dropped([])
	await _place(CLEARING)
	_bag.add(_data("water_bottle"), 1)
	_bag.add(_data("stone"))
	for i in 3:
		_bag.add(_data("dry_branch"))
	_check(_bag.used() == _bag.capacity(), "a bolsa está cheia")
	_items.drop(_data("palm_leaf"), -1, _ground(_player.global_position + (_player.get_node("Body") as PlayerBody).forward() * 0.6))
	await _wait(0.4)
	var wanted := _player.interactor.target as PickupItem
	_check(wanted != null and wanted.data.id == &"palm_leaf" and prompt.text.begins_with("Bolsa cheia"), "diante de uma folha, a tela avisa que não cabe (%s)" % prompt.text.replace("\n", " / "))
	await _tap(&"interact")
	_check(warning.text == "NOTICE_POCKETS_FULL" and _bag.find("palm_leaf") == null, "sem mochila, E manda procurá-la")
	_bag.has_backpack = true
	_player.bag_full.emit()
	_check(warning.text == "NOTICE_BAG_FULL", "com ela cheia, explica como trocar")
	_bag.has_backpack = false
	await _tap(&"drop_item")
	_check(warning.text == "NOTICE_CHOOSE_DROP" and _bag.used() == 4, "G sem escolha não larga nada")
	for tile in _panel._item_tiles():
		if tile.get_meta("stack") == _bag.find("dry_branch"):
			_panel._pick(tile)
	await _wait(0.1)
	var tip: String = (_panel.get_node("%TipText") as Label).text
	_check(tip.ends_with("[G] Trocar por: Folha de palmeira"), "com os galhos escolhidos, a tela oferece a troca (%s)" % tip)
	await _tap(&"drop_item")
	await _wait(4.5)
	_check(_bag.find("dry_branch") == null and _bag.find("palm_leaf") != null and _items.save_dropped().size() == 3, "G larga os três galhos e pega a folha")
	_bag.add(_data("letter"))
	for tile in _panel._item_tiles():
		if tile.get_meta("stack") == _bag.find("letter"):
			_panel._pick(tile)
	await _wait(0.1)
	await _tap(&"drop_item")
	_check(_bag.find("letter") != null and warning.text == "NOTICE_KEEP", "a carta não se larga, e Arthur diz por quê")
	_panel.open()
	_panel._choose(_bag.find("stone"))
	await _press(&"drop_item")
	await _wait(1.6)
	_check(_bag.find("stone") == null, "com a bolsa aberta, G também larga")
	_panel.close()
	_items.load_dropped([])


## Revista a mala e o rádio de vários lados, chegando a pé.
func _test_stashes() -> void:
	for id: String in ["suitcase", "radio"]:
		var stash := _stash(id)
		var reached := 0
		for turn in 8:
			stash.reset()
			_bag.clear()
			_bag.has_backpack = true
			_bag.changed.emit()
			var away := Vector2.from_angle(turn * TAU / 8.0) * 0.95
			await _place(Vector2(stash.global_position.x, stash.global_position.z) + away, atan2(away.x, away.y))
			if _player.interactor.target != stash:
				continue
			await _tap(&"interact")
			await _wait(3.0)
			if stash.remaining.is_empty() and not _player.is_occupied():
				reached += 1
		_check(reached >= 5, "%s: dá para revistar por %d de 8 lados" % [id, reached])
	_check(_bag.find("radio_wire") != null and _bag.find("radio_plate") != null, "o rádio dá o fio e a chapa")
	# O começo do jogo: garrafa e kit enchem os bolsos antes da mala.
	var case := _stash("suitcase")
	var hint := _main.get_node("Hud/%Warning") as Label
	case.reset()
	_bag.clear()
	_bag.add(_data("water_bottle"))
	_bag.add(_data("first_aid_kit"))
	(_main.get_node("Hud") as Hud)._on_searched(case, case.search(_bag))
	_check(case.remaining.size() == 8 and hint.text.ends_with("O resto não coube. Preciso achar a mochila."), "sem a mochila, a mala aponta para ela (%s)" % hint.text)
	_player.bag_full.emit()
	_check(hint.text == "NOTICE_POCKETS_FULL", "e um item que não cabe também")
	_bag.add(_data("backpack"))
	case.search(_bag)
	_check(case.remaining.is_empty() and _bag.used() == 6, "com a mochila, tudo cabe (%d de %d)" % [_bag.used(), _bag.capacity()])
	# Quase cheia e já com a mochila: leva o que cabe; o resto espera.
	case.reset()
	_bag.clear()
	_bag.has_backpack = true
	for i in 9:
		_bag.stacks.append(ItemStack.new(_data("stone")))
	_bag.add(_data("water_bottle"))
	_bag.add(_data("stone"))
	var taken := case.search(_bag)
	_check(taken.size() == 5 and case.remaining.size() == 5, "sem espaço para o dinheiro, ele fica na mala (%d e %d)" % [taken.size(), case.remaining.size()])
	_check(case.collision_layer != 0, "e a mala continua se oferecendo")
	var message := (_main.get_node("Hud") as Hud)
	message._on_searched(case, taken)
	_check((message.get_node("%Warning") as Label).text == "Pegou: Tecido (3), Carta de Emanuelle, Chave do apartamento. O resto não coube.", "a tela conta o que veio (%s)" % (message.get_node("%Warning") as Label).text)
	# Sem lugar nenhum, o rádio ainda conta que está mudo.
	var radio := _stash("radio")
	radio.reset()
	_player.searched.emit(radio, radio.search(_bag))
	var said := (message.get_node("%Warning") as Label).text
	_check(radio.remaining.size() == 2 and said == "O rádio não vai chamar ninguém. Mas tem peças. Não cabe na bolsa.", "com a bolsa cheia, o rádio ainda diz que está mudo (%s)" % said)
	for stack: ItemStack in _bag.stacks.duplicate():
		if stack.data.id == &"stone":
			_bag.remove(stack)
	_check(radio.search(_bag).size() == 2, "com espaço, as duas peças vêm")
	for id: String in ["radio_wire", "radio_plate"]:
		_bag.remove(_bag.find(id))
	_check(case.search(_bag).size() == 5 and case.collision_layer == 0, "com espaço, leva o resto, e a mala vazia se cala")


func _test_panel() -> void:
	_bag.clear()
	await _place(CLEARING)
	_bag.add(_data("water_bottle"), 2)
	_bag.add(_data("cloth"))
	_bag.add(_data("cloth"))
	await _press(&"bag")
	_check(_panel.is_open and not paused, "a bolsa abre sem pausar")
	var clock: DayCycle = _main.get_node("DayCycle")
	var hour := clock.elapsed
	var at := _player.global_position
	for action: StringName in [&"move_forward", &"jump", &"crouch", &"interact"]:
		await _tap(action)
	Input.action_press("move_forward")
	await _wait(0.5)
	Input.action_release("move_forward")
	_check(_player.global_position.distance_to(at) < 0.05 and not _player.posture.is_low(), "aberta, ele não anda, pula nem agacha")
	_check(clock.elapsed > hour + 0.5, "mas o tempo corre")
	_check(_shown() == ["Use", "Fill", "Drop"], "a garrafa oferece beber, encher e largar (%s)" % ", ".join(_shown()))
	_check((_panel.get_node("%Fill") as Button).disabled, "encher só perto da água ou na chuva")
	_player.thirst._set_value(30.0)
	(_panel.get_node("%Use") as Button).pressed.emit()
	await _wait(_bag.config.sip_time + 0.2)
	_check(_bag.bottle().charge == 1 and _panel.is_open, "bebe pela bolsa")
	_panel._choose(_bag.find("cloth"))
	_check(_shown() == ["Use", "Drop"], "o tecido oferece o curativo (%s)" % ", ".join(_shown()))
	_bag.add(_data("backpack"))
	await _wait(0.1)
	_check(_bag.has_backpack and _panel.get_node("%Tiles").get_child_count() == 9, "a mochila aparece em novos espaços")
	# O mesmo botão que fecha no controle também agacha.
	var close := InputEventAction.new()
	close.action = &"ui_cancel"
	close.pressed = true
	Input.parse_input_event(close)
	Input.action_press("crouch")
	await _wait(0.05)
	Input.action_release("crouch")
	await _wait(0.7)
	_check(not _panel.is_open and not _player.posture.is_low(), "fechar não faz agachar")
	await _tap(&"crouch")
	await _wait(0.7)
	_check(_player.posture.is_low(), "e logo ele volta a obedecer")
	await _tap(&"crouch")
	await _wait(0.7)
	await _press(&"bag")
	_player.health.take(BITE, _player.global_position)
	await _wait(0.1)
	_check(not _panel.is_open and not _player.is_browsing, "um golpe fecha a bolsa")
	_player.health.revive()
	await _wait(1.0)


func _test_save() -> void:
	_clean()
	_game.open(FOLDER)
	_bag.clear()
	for id: String in ["suitcase", "radio"]:
		_stash(id).reset()
	_items.load_dropped([])
	_items.load_state([])
	await _place(CLEARING)
	# Pega a garrafa do cenário, larga uma pedra e revista parte da mala.
	_items.get_node("WaterBottle").free()
	_bag.has_backpack = true
	_bag.add(_data("water_bottle"), 2)
	for i in 7:
		_bag.stacks.append(ItemStack.new(_data("stone")))
	_stash("suitcase").search(_bag)
	_player.drop(_bag.find("stone"))
	await _wait(1.6)
	var place: Vector3 = _dropped()[0].global_position
	_game.save("Teste")
	var bag := _bag.save_state()
	# Depois do ponto, muda tudo e morre.
	_player.drop(_bag.bottle())
	await _wait(1.6)
	_stash("suitcase").search(_bag)
	_stash("radio").search(_bag)
	_dropped()[0].free()
	await _wait(0.2)
	_player.health._set_value(0.0, "CAUSE_SNAKE")
	await _wait(Respawn.PAUSE + 0.4)
	_check(_bag.save_state() == bag, "a morte devolve a bolsa do ponto")
	_check(_stash("suitcase").remaining.size() == 5 and _stash("radio").remaining.size() == 2, "a mala e o rádio também voltam")
	_check(_dropped().size() == 1 and _dropped()[0].global_position.distance_to(place) < 0.01, "o que foi largado antes está lá; o de depois, não")
	_check(not _items.has_node("WaterBottle"), "e a garrafa não se repete no mapa")
	# Outra partida, pelo disco.
	_main.free()
	await _open_game()
	_game.open(FOLDER)
	_game.resume()
	await _wait(0.3)
	_check(_bag.save_state() == bag and _bag.bottle().charge == 2, "ao continuar pelo disco, a bolsa é a mesma")
	_check(_dropped().size() == 1 and _stash("suitcase").remaining.size() == 5, "com o chão e a mala iguais")
	# Ponto antigo, de antes da bolsa.
	var old: Dictionary = _game._current.duplicate(true)
	for key: String in ["bag", "dropped", "stashes"]:
		old.erase(key)
	old.taken = ["WaterBottle", "Tapereba1"]
	_check(_game._is_valid(old), "um ponto de antes da bolsa continua válido")
	_game._current = old
	_game.restore()
	_check(_items.has_node("WaterBottle") and not _items.has_node("Tapereba1"), "nele, a garrafa volta ao mapa; a fruta comida, não")
	_check(_bag.stacks.is_empty() and _dropped().is_empty() and _stash("suitcase").remaining.size() == 10, "com a bolsa vazia e a mala cheia")
	# Pontos estragados.
	for damage: Array in [
		["item desconhecido", func(state: Dictionary) -> void: state.bag["items"][0][0] = "../x"],
		["quantidade zero", func(state: Dictionary) -> void: state.bag["items"][0][1] = 0.0],
		["sem o chão", func(state: Dictionary) -> void: state.erase("dropped")],
		["mala com lixo", func(state: Dictionary) -> void: state.stashes.suitcase = [3.0]],
	]:
		var broken: Dictionary = _game._found.duplicate(true)
		damage[1].call(broken)
		_check(_game._is_valid(_game._found) and not _game._is_valid(broken), "recusa um ponto com %s" % damage[0])


func _open_game() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await physics_frame
	_player = _main.get_node("Player")
	_bag = _player.inventory
	_items = _main.get_node("FirstArea/Items")
	_panel = _main.get_node("BagPanel")
	_game = _main.get_node("SaveGame")
	_player.bag_full.connect(func() -> void: _events.append("cheia"))
	_player.bottle_empty.connect(func() -> void: _events.append("vazia"))
	await _wait(0.5)


func _data(id: String) -> ItemData:
	return ItemData.by_id(id)


func _stash(id: String) -> Stash:
	for stash: Stash in get_nodes_in_group(Stash.GROUP):
		if stash.id == id:
			return stash
	return null


func _dropped() -> Array[Node]:
	return _items._dropped()


## Nomes dos botões à vista, fora o de fechar.
## A faixa sempre na tela: números, roda, clique, Tab e rolagem.
func _test_strip() -> void:
	_bag.clear()
	_player.return_to(_player.global_transform)
	await _place(CLEARING)
	_check(_panel.visible and (_panel.get_node("%Strip") as Control).visible, "a faixa fica na tela mesmo vazia")
	_bag.has_backpack = true
	for id: String in ["stone", "tapereba", "water_bottle", "first_aid_kit", "dry_branch", "letter"]:
		_bag.add(_data(id))
	await _wait(0.1)
	var order := _panel._item_tiles().map(func(tile: Button) -> String: return tile.get_meta("stack").data.id)
	_check(order.slice(0, 3) == ["water_bottle", "first_aid_kit", "stone"] and order.back() == "letter", "garrafa e kit vêm primeiro, e a carta no fim (%s)" % ", ".join(order))
	# Números: 3 é a pedra, que não se usa; 4 é a fruta.
	_player.hunger._set_value(30.0)
	await _key(KEY_3)
	_check(not _player.is_occupied(), "3 mostra a pedra, sem gastar nada")
	await _key(KEY_4)
	_check(_player.hand_use.is_busy(), "4 come a fruta")
	await _wait(_bag.config.eat_time + 0.3)
	_check(_bag.find("tapereba") == null, "e ela sai da faixa")
	# Roda e clique, sem cursor.
	_player.thirst._set_value(30.0)
	_panel._pick_left = 0.0
	_panel._chosen = _bag.find("stone")
	await _mouse(MOUSE_BUTTON_LEFT, Vector2(640, 200))
	_check(not _player.is_occupied(), "sem escolher antes, o clique não gasta nada")
	await _mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(640, 200))
	_check(_panel._chosen.data.id == &"stone", "o primeiro giro só mostra o escolhido")
	await _mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(640, 200))
	await _mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(640, 200))
	_check(_panel._chosen == _bag.bottle(), "a roda chega à garrafa")
	var before := _bag.bottle().charge
	await _mouse(MOUSE_BUTTON_LEFT, Vector2(640, 200))
	await _wait(_bag.config.sip_time + 0.3)
	_check(_bag.bottle().charge == before - 1, "e o clique bebe")
	# Roda e botão de ação: tudo na faixa responde.
	_player.thirst._set_value(30.0)
	before = _bag.bottle().charge
	_check(_player.chosen == null, "depois de usado, o item se solta")
	await _mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(640, 200))
	await _wait(0.05)
	await _press(&"interact")
	await _wait(_bag.config.sip_time + 0.3)
	_check(_bag.bottle().charge == before - 1, "escolher a garrafa e apertar E bebe")
	var said: Array[String] = []
	var listen := func(text: String) -> void: said.append(text)
	_player.notice.connect(listen)
	for id: String in ["stone", "dry_branch", "letter"]:
		for tile in _panel._item_tiles():
			if tile.get_meta("stack") == _bag.find(id):
				_panel._pick(tile)
		await _wait(0.05)
		await _press(&"interact")
	_player.notice.disconnect(listen)
	_check(said.size() == 3 and said[0] == "ITEM_STONE_DESCRIPTION" and said[2] == "ITEM_LETTER_DESCRIPTION", "E na pedra, no galho e na carta sempre responde (%s)" % ", ".join(said))
	_panel._pick_left = 0.0
	# Tab: cursor na tela, sem prender o personagem.
	_player.thirst._set_value(30.0)
	Input.action_press("move_forward")
	_send(&"show_cursor", true)
	await _wait(0.05)
	var at := _player.global_position
	await _wait(0.6)
	Input.action_release("move_forward")
	_check(_panel._has_cursor() and _player.global_position.distance_to(at) > 0.5, "com Tab, ele continua andando")
	before = _bag.bottle().charge
	await _click_on("water_bottle", MOUSE_BUTTON_LEFT)
	await _wait(_bag.config.sip_time + 0.3)
	_check(_bag.bottle().charge == before - 1, "clicar na garrafa bebe")
	_player.health.take(BITE, _player.global_position)
	await _wait(1.2)
	await _click_on("first_aid_kit", MOUSE_BUTTON_LEFT)
	_check(_player.hand_use.is_busy() and _player.hand_use.kind == HandUse.Kind.TREAT, "clicar no kit cuida do ferimento")
	await _wait(_bag.config.treat_time + 0.3)
	_check(_bag.kit().charge == 2, "e gasta um uso")
	await _click_on("water_bottle", MOUSE_BUTTON_RIGHT)
	_check((_panel.get_node("%Card") as Control).visible and _shown() == ["Use", "Fill", "Drop"], "o botão direito abre a ficha")
	await _click_on("letter", MOUSE_BUTTON_LEFT)
	_check(_panel._chosen.data.id == &"letter" and _shown().is_empty(), "a carta só se lê")
	await _click_on("stone", MOUSE_BUTTON_RIGHT)
	await _click_at((_panel.get_node("%Drop") as Control).get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _wait(1.6)
	_check(_bag.find("stone") == null, "Largar, na ficha, larga")
	await _click_at(Vector2(640, 200), MOUSE_BUTTON_LEFT)
	_check(not (_panel.get_node("%Card") as Control).visible and _panel._has_cursor(), "clicar fora fecha só a ficha")
	# Rolagem: mais itens do que cabem.
	for id: String in ["cloth", "money", "radio_wire", "radio_plate", "apartment_key", "stone"]:
		_bag.add(_data(id))
	await _wait(0.1)
	var scroll: ScrollContainer = _panel.get_node("%Scroll")
	scroll.scroll_horizontal = 0
	await _wait(0.1)
	_check(not (_panel.get_node("%Right") as Button).disabled and (_panel.get_node("%Left") as Button).disabled, "com itens demais, a seta da direita acende")
	for i in 12:
		await _mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2(640, 660))
	_check(scroll.scroll_horizontal > 60 and (_panel.get_node("%Right") as Button).disabled, "a roda leva até o fim (%d px)" % scroll.scroll_horizontal)
	var last: Button = _panel._item_tiles().back()
	_check(scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()), "e o último item aparece inteiro")
	_send(&"show_cursor", false)
	await _wait(0.1)
	_check(not _panel._has_cursor(), "soltar Tab devolve a câmera")
	_bag.clear()
	_player.return_to(_player.global_transform)


func _click_on(id: String, button: MouseButton) -> void:
	for tile in _panel._item_tiles():
		if tile.get_meta("stack").data.id == StringName(id):
			(_panel.get_node("%Scroll") as ScrollContainer).ensure_control_visible(tile)
			await _wait(0.05)
			await _click_at(tile.get_global_rect().get_center(), button)
			return


func _click_at(at: Vector2, button: MouseButton) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await _mouse(button, at)


func _mouse(button: MouseButton, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.global_position = at
		event.pressed = pressed
		root.push_input(event, true)
		await _wait(0.05)


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	await _wait(0.1)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _shown() -> Array[String]:
	var names: Array[String] = []
	for button: String in ["Use", "Fill", "Drop"]:
		if (_panel.get_node("%" + button) as Button).visible:
			names.append(button)
	return names


## Põe um item no chão, à frente dele.
func _spawn(id: String) -> PickupItem:
	var item: PickupItem = _data(id).scene().instantiate()
	var body: PlayerBody = _player.get_node("Body")
	item.position = _ground(_player.global_position + body.forward() * 0.8) + Vector3.UP * 0.05
	_main.add_child(item)
	return item


func _ground(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 8.5 if Vector2(at.x, at.z).distance_to(SHELTER) < 5.0 else 40.0, at.z), Vector3(at.x, -10, at.z), 1)
	return _player.get_world_3d().direct_space_state.intersect_ray(ray).position


func _place(at: Vector2, yaw := 0.0) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = _ground(Vector3(at.x, 0, at.y)) + Vector3.UP * 0.05
	(_player.get_node("Body") as Node3D).rotation = Vector3(0, yaw + PI, 0)
	(_player.get_node("CameraRig") as CameraRig).yaw = yaw
	_player.reset_physics_interpolation()
	await _wait(0.6)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _wait(0.05)
	Input.action_release(action)
	await physics_frame


func _hold(action: StringName) -> void:
	Input.action_press(action)
	await _wait(_bag.config.hold_time + 0.1)
	Input.action_release(action)
	await physics_frame


## Um evento de verdade, para quem escuta _input.
func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.05)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _clean() -> void:
	var folder := DirAccess.open(FOLDER)
	if folder:
		for file in folder.get_files():
			folder.remove(file)
		DirAccess.remove_absolute(FOLDER)


func _check(ok: bool, text: String) -> void:
	print(("ok     " if ok else "FALHA  ") + text)
	_failures += 0 if ok else 1
