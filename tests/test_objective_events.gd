extends SceneTree
## Testa a ligação dos objetivos com o jogo: cada ação vira um fato, uma vez só.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_objective_events.gd

const OPEN := Vector2(-47, 44)
const SHELTER := Vector2(11.4, -65.4)
const STREAM := Vector2(-9, 21)
const LOOKOUT := Vector2(-54, 0)
const CREVICE := Vector2(-66, -67.3)
const INSIDE := Vector2(-65.8, -74.5)
const NONE := Vector2(-20, 10)

var _failures := 0
var _main: Node
var _player: Player
var _bag: Inventory
var _camp: Camp
var _clock: DayCycle
var _manager: ObjectiveManager
var _hud: Hud
## Mudanças de estado e descobertas, na ordem em que foram avisadas.
var _changes: Array[String] = []
var _learned: Array[StringName] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await _open()
	_test_scene()
	await _test_backpack()
	await _test_places()
	await _test_wreckage()
	await _test_water()
	await _test_camp()
	await _test_second_mission()
	_test_sources()
	_test_hud_end()
	_main.free()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


func _test_scene() -> void:
	var defined := Array(DirAccess.get_files_at("res://resources/objectives")).map(func(file: String) -> String: return file.get_basename())
	var used := _manager.objectives.map(func(objective: Objective) -> String: return String(objective.id))
	defined.sort()
	used.sort()
	_check(defined == used, "a cena usa todos os objetivos definidos (%s)" % ", ".join(used))
	_check(_manager.get_index() < _main.get_node("SaveGame").get_index(), "o gerenciador fica pronto antes do salvamento")
	_check(_learned.is_empty() and _manager._facts.is_empty(), "no lugar da queda, nada foi descoberto ainda")
	_check(_state(&"search_wreckage") == ObjectiveManager.State.ACTIVE, "começa por revistar os destroços")
	# A abertura e o sono escondem a interface e a devolvem no fim.
	_hud.visible = false
	_hud.visible = true
	_check(_shown() == ["Achar a mochila"], "quando a interface aparece, mostra o que fazer (%s)" % ", ".join(_shown()))


func _test_backpack() -> void:
	var pack: PickupItem = _main.get_node("FirstArea/Items/Backpack")
	var back := (_player.get_node("Body") as PlayerBody)._backpack
	_check(not back.visible, "no começo, não há mochila nas costas")
	var at := Vector2(pack.global_position.x, pack.global_position.z)
	await _place(at + Vector2(0.3, -0.85))
	var rig: CameraRig = _player.get_node("CameraRig")
	rig.yaw = PI
	rig.pitch = -0.4
	await _wait(0.4)
	_check(_player.interactor.target == pack, "a mochila está ao alcance, perto do avião")
	_player.interactor.pick()
	await _wait(3.0)
	_check(_bag.has_backpack and _bag.capacity() == 10 and back.visible, "pegá-la dá espaço, e ela vai para as costas")
	_check(_changes == ["find_backpack COMPLETED"] and _shown() == ["Feito: Achar a mochila", "Revistar a mala"], "o próximo passo é a mala (%s)" % ", ".join(_shown()))
	_changes.clear()


## Antes da mala, de propósito: o que se acha fora de ordem também vale.
func _test_places() -> void:
	await _place(SHELTER)
	_check(_changes == ["find_shelter COMPLETED", "make_campfire ACTIVE"] and _learned == [&"found_shelter"], "chegar ao abrigo conclui o objetivo, mesmo antes da mala")
	_check(_shown() == ["Feito: Achar abrigo no paredão de pedra", "Revistar a mala"], "a tela conta o que foi feito e o que falta (%s)" % ", ".join(_shown()))
	await _place(NONE)
	await _place(SHELTER)
	_check(_changes.size() == 2 and _learned.size() == 1, "voltar ao abrigo não avisa de novo")
	await _place(LOOKOUT)
	_check(_manager.knows(&"found_lookout") and _changes.size() == 2 and not _main.get_node("SearchPlane").is_flying(), "a elevação, visitada antes da hora, fica conhecida, mas o avião ainda não passa")
	_check(_state(&"find_water_source") == ObjectiveManager.State.LOCKED, "a água ainda espera a mala")


func _test_wreckage() -> void:
	_changes.clear()
	# Com os bolsos cheios, revistar repete o aviso do jogo.
	_bag.has_backpack = true
	while _bag.used() < _bag.capacity():
		_bag.add(ItemData.by_id("stone"))
	var suitcase: Stash = _main.get_node("FirstArea/CrashSite/Suitcase/Stash")
	var times: Array[int] = [0]
	_player.searched.connect(func(_stash: Stash, _taken: Array[ItemData]) -> void: times[0] += 1)
	await _search(suitcase)
	await _search(suitcase)
	_check(times[0] == 2 and _changes == ["find_water_source ACTIVE", "inspect_radio AVAILABLE", "search_pilot_coat ACTIVE", "search_wreckage COMPLETED"], "revistar a mala duas vezes conta uma (%s)" % ", ".join(_changes))
	_check(_shown() == ["Feito: Revistar a mala", "Revistar o casaco do Oswaldo"], "várias mudanças de uma vez viram uma mensagem (%s)" % ", ".join(_shown()))
	await _test_peek()
	_changes.clear()
	await _search(_main.get_node("FirstArea/CrashSite/Radio/Stash"))
	_check(_changes == ["inspect_radio COMPLETED"] and _manager.knows(&"inspected_radio"), "examinar o rádio conclui, sem começar o objetivo nem ter espaço na bolsa")
	await _search(_main.get_node("FirstArea/CrashSite/PilotCoat/Stash"))
	_check(_manager.has_fact(&"searched_pilot_coat") and not _manager.knows(&"searched_pilot_coat"), "o casaco do piloto é um fato físico")
	_check(_shown() == ["Feito: Revistar o casaco do Oswaldo", "Achar uma fonte de água"], "com o isqueiro, falta a água (%s)" % ", ".join(_shown()))
	_bag.clear()


func _test_water() -> void:
	_bag.add(ItemData.by_id("tapereba"))
	_player.hunger._set_value(50.0)
	_player.thirst._set_value(50.0)
	_player.use(_bag.find("tapereba"))
	await _wait(_bag.config.eat_time + 0.5)
	_check(_bag.find("tapereba") == null and not _manager.has_fact(&"drank_water"), "comer uma fruta não é beber água")
	_bag.add(ItemData.by_id("water_bottle"), 1)
	_player.use(_bag.bottle())
	await _wait(0.2)
	_player.hand_use.cancel()
	_check(not _manager.has_fact(&"drank_water"), "um gole interrompido não conta")
	await _wait(0.5)
	_player.use(_bag.bottle())
	await _wait(_bag.config.sip_time + 0.5)
	_check(_manager.has_fact(&"drank_water") and _bag.bottle().charge == 0, "beber da garrafa conta")

	_manager._facts.erase(&"drank_water")
	_changes.clear()
	await _place(STREAM)
	_check(_changes == ["find_water_source COMPLETED"], "chegar ao igarapé conclui a fonte de água")
	_check(not _manager.has_fact(&"drank_water") and not _manager.has_fact(&"filled_bottle"), "achar água não é beber nem encher")
	_check(_shown().back() == "Acender uma fogueira no abrigo", "já no abrigo e com água, a tela diz o que fazer lá (%s)" % ", ".join(_shown()))
	await _face_water()
	_player.drinking.start()
	await _wait(_player.drinking.duration() + 0.3)
	_check(_manager.has_fact(&"drank_water"), "beber com a mão conta")
	_player.drinking.fill()
	await _wait(_player.drinking.duration() + 0.3)
	_check(_manager.has_fact(&"filled_bottle") and _bag.bottle().is_full(), "encher a garrafa conta")


func _test_camp() -> void:
	(_main.get_node("Weather") as Weather).load_state({"state": 0.0, "time_left": 5000.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})
	_clock.set_hour(12.0)
	_player.condition.awake_minutes = 0.0
	await _place(OPEN)
	_camp.load_state([["campfire", [-47.0, 3.0, 40.0], 0.0, [10.0, true]]])
	_check(_camp.get_child_count() == 1 and not _manager.has_fact(&"built_campfire"), "uma fogueira vinda do ponto salvo não conta como feita")
	_camp.clear()
	_bag.clear()
	for id: String in ["lighter", "money", "dry_branch", "dry_branch", "dry_branch"]:
		_bag.add(ItemData.by_id(id))
	var fire: Buildable = load("res://resources/camp/campfire.tres")
	_player.building.start(fire)
	await _wait(fire.seconds + 0.5)
	_check(_manager.has_fact(&"built_campfire") and not _manager.knows(&"built_campfire"), "fazer a fogueira é um fato físico")
	_check(_shown().back() == "Passar a noite no abrigo", "depois do fogo, a noite (%s)" % ", ".join(_shown()))
	_camp.clear()

	await _bed_at(OPEN, false)
	_check(not _slept(), "uma cama recusada, sem sono, não conta")
	await _bed_at(OPEN, true)
	_check(not _slept(), "dormir ao relento não é usar o abrigo")
	await _bed_at(SHELTER, true)
	_check(_manager.has_fact(&"slept_in_shelter"), "dormir no abrigo conta")


## Do avião à fenda, com as ações do jogador.
func _test_second_mission() -> void:
	_check(_shown().back() == "Subir à elevação do oeste", "depois da noite, a elevação (%s)" % ", ".join(_shown()))
	_changes.clear()
	var plane: SearchPlane = _main.get_node("SearchPlane")
	await _place(LOOKOUT)
	_check(plane.is_flying() and plane.visible and _changes.is_empty(), "na elevação, o avião aparece ao longe")
	(_player.get_node("CameraRig") as CameraRig).yaw = atan2(-(plane.opening.x - LOOKOUT.x), -(plane.opening.y - LOOKOUT.y))
	await _wait(plane.seconds + 0.5)
	_check(not plane.visible and _changes == ["inspect_first_cut ACTIVE", "reach_lookout COMPLETED"], "ele some, e o próximo passo é a árvore marcada (%s)" % ", ".join(_changes))
	var clue: Clue = _main.get_node("FirstArea/Cuts/Cut1/Clue")
	_check(await _reach(clue), "o primeiro corte está ao alcance")
	_player.interactor.pick()
	await _wait(2.0)
	_check(_manager.knows(&"inspected_first_cut") and _shown().back() == "Seguir os cortes de facão", "examiná-lo manda seguir os cortes (%s)" % ", ".join(_shown()))
	_changes.clear()
	await _place(CREVICE)
	_check(_shown().back() == "Fazer uma tocha", "na boca da fenda, falta a tocha (%s)" % ", ".join(_shown()))
	await _place(INSIDE)
	_check(not _manager.knows(&"crossed_dark_passage"), "entrar no escuro não conclui")
	_bag.clear()
	for id: String in ["lighter", "money", "dry_branch"]:
		_bag.add(ItemData.by_id(id))
	await _place(SHELTER)
	var fire: Campfire = _camp.build(load("res://resources/camp/campfire.tres"), Transform3D(Basis.IDENTITY, _player.global_position + Vector3(0, 0, -0.9)))
	_check(await _reach(fire), "a fogueira está ao alcance")
	_player.use(_bag.find("money"))
	await _wait(_player.building.torch.seconds + 0.5)
	_check(_manager.has_fact(&"built_torch") and _player.torch.is_lit and _shown().back() == "Entrar na fenda", "junto do fogo, as notas e um galho viram uma tocha acesa (%s)" % ", ".join(_shown()))
	await _place(INSIDE)
	_check(_manager.knows(&"crossed_dark_passage"), "com a tocha acesa, ele passa")
	_check(_shown().back() == "Achar a saída do túnel", "e precisa achar a saída (%s)" % ", ".join(_shown()))
	_camp.clear()
	var passage: Passage = _main.get_node("Crevice")
	_player.return_to(Transform3D(Basis.IDENTITY, passage.to_global(Vector3(0.0, -2.0, -Passage.LENGTH - 2.5))))
	await _wait(1.0)
	_check(_manager.has_fact(&"reached_second_area"), "ao pé do degrau, chegou à região 2")
	(_main.get_node("Regions") as Regions).go_to(&"first_area")
	await _place(SHELTER)


## Procura um lado de onde se alcance a coisa.
func _reach(goal: Interactable) -> bool:
	var rig: CameraRig = _player.get_node("CameraRig")
	for turn in 8:
		var away := Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0) * 0.95
		if not goal is Campfire:
			await _place(Vector2(goal.global_position.x + away.x, goal.global_position.z + away.z), 0.1)
			rig.yaw = turn * TAU / 8.0
			rig.pitch = -0.1
		else:
			var to := goal.global_position - _player.global_position
			rig.yaw = atan2(-to.x, -to.z)
			rig.pitch = -0.6
		await _wait(0.4)
		if _player.interactor.target == goal:
			return true
	return false


## Um fato que ninguém registra deixaria um objetivo sem fim.
func _test_sources() -> void:
	for objective in _manager.objectives:
		var missing := (objective.goal_facts + objective.unlock_facts).filter(func(fact: StringName) -> bool: return not _manager.has_fact(fact))
		_check(missing.is_empty() and _state(objective.id) == ObjectiveManager.State.COMPLETED, "%s se conclui jogando %s" % [objective.id, missing])


## Os detalhes somem sozinhos, e Tab os traz de volta. O título fica.
func _test_peek() -> void:
	await _wait(Hud.OBJECTIVE_SECONDS + 1.0)
	_check(_details() == 0.0 and _shown() == ["Revistar o casaco do Oswaldo"], "depois de alguns segundos, só o título fica")
	Input.action_press("show_cursor")
	await _wait(0.3)
	_check(_details() == 1.0 and _shown() == ["Revistar o casaco do Oswaldo"], "com Tab, o objetivo volta, sem repetir o que já foi feito (%s)" % ", ".join(_shown()))
	await _wait(Hud.OBJECTIVE_SECONDS + 1.0)
	_check(_details() == 1.0, "e fica enquanto Tab estiver apertado")
	Input.action_release("show_cursor")
	await _wait(1.2)
	_check(_details() == 0.0, "ao soltar, sobra o título")


func _details() -> float:
	return (_hud.get_node("%ObjectiveText") as Label).modulate.a


func _test_hud_end() -> void:
	_hud._show_objective()
	_check(_shown() == ["Fim desta versão"], "com tudo feito, a tela diz que a versão termina ali (%s)" % ", ".join(_shown()))
	_manager.load_state({})
	_check(_shown() == ["Achar a mochila"], "ao voltar a um ponto, mostra o objetivo daquele momento (%s)" % ", ".join(_shown()))


## O que se lê no canto da tela, sem a descrição.
func _shown() -> Array[String]:
	var texts: Array[String] = []
	if (_hud.get_node("%Objective") as Control).modulate.a > 0.5:
		for label: Label in [_hud.get_node("%ObjectiveDone"), _hud.get_node("%ObjectiveTitle")]:
			if label.visible and label.modulate.a > 0.5:
				texts.append(tr(label.text).replace("\n" + tr("HUD_NEW_OBJECTIVE"), ""))
	return texts


func _open() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	_bag = _player.get_node("Inventory")
	_camp = _main.get_node("Camp")
	_clock = _main.get_node("DayCycle")
	_manager = _main.get_node("ObjectiveManager")
	_hud = _main.get_node("Hud")
	_manager.state_changed.connect(func(id: StringName, state: ObjectiveManager.State) -> void:
		_changes.append("%s %s" % [id, ObjectiveManager.State.keys()[state]])
		_changes.sort())
	_manager.learned.connect(func(fact: StringName) -> void: _learned.append(fact))
	# Os bichos têm testes próprios; aqui, só atrapalhariam o sono.
	_main.get_node("FirstArea/Fauna").free()
	await _wait(0.5)


func _state(id: StringName) -> ObjectiveManager.State:
	return _manager.state_of(id)


func _slept() -> bool:
	return _manager._facts.keys().any(func(fact: StringName) -> bool: return String(fact).begins_with("slept"))


func _bed_at(at: Vector2, is_sleepy: bool) -> void:
	await _place(at)
	var sleep: Sleep = _main.get_node("Sleep")
	var bed: LeafBed = _camp.build(load("res://resources/camp/leaf_bed.tres"), Transform3D(Basis.IDENTITY, _player.global_position))
	_player.thirst._set_value(100.0)
	_player.hunger._set_value(100.0)
	_player.condition.awake_minutes = 40.0 if is_sleepy else 0.0
	_clock.set_hour(20.0 if is_sleepy else 12.0)
	var woke: Array[String] = []
	sleep.woke.connect(func(reason: String) -> void: woke.append(reason), CONNECT_ONE_SHOT)
	_player.bed_used.emit(bed)
	for i in 1500:
		if sleep.stage == Sleep.Stage.AWAKE:
			break
		await physics_frame
	await _wait(0.1)
	_check(woke.size() == int(is_sleepy) and not _player.is_asleep, "dormiu" if is_sleepy else "não dormiu")
	_camp.clear()


func _search(stash: Stash) -> void:
	for turn in 8:
		var away := Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0) * 0.9
		await _place(Vector2(stash.global_position.x + away.x, stash.global_position.z + away.z))
		var rig: CameraRig = _player.get_node("CameraRig")
		rig.yaw = turn * TAU / 8.0
		rig.pitch = -0.6
		await _wait(0.4)
		if _player.interactor.target == stash:
			break
	_check(_player.interactor.target == stash, "alcança %s" % stash.id)
	_player.interactor.pick()
	await _wait(3.0)


## Procura, em volta do lugar, um ponto e uma direção com água à frente.
func _face_water() -> void:
	for ring in 5:
		for turn in 12:
			var way := Vector2.from_angle(turn * TAU / 12.0)
			await _place(STREAM + way * ring, 0.1)
			for look in 8:
				(_player.get_node("Body") as Node3D).rotation.y = look * TAU / 8.0
				await _wait(0.05)
				if _player.drinking.is_available and _player.drinking.can_fill:
					return
	_check(false, "há água ao alcance no igarapé")


func _place(at: Vector2, pause := 0.4) -> void:
	# Dentro do abrigo, o raio parte de baixo da pedra.
	var from := 8.4 if at in [SHELTER, INSIDE] else 40.0
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, from, at.y), Vector3(at.x, -10, at.y), 1, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	_player.return_to(Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.05))
	await _wait(pause)


func _wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
