extends SceneTree
## Confere as definições dos objetivos e as regras do gerenciador, sem abrir o jogo.
## Uso: godot --headless --path . --script res://tests/test_objectives.gd

const FOLDER := "res://resources/objectives"
const FIRST_CHAPTER: Array[StringName] = [&"find_backpack", &"find_shelter", &"find_water_source", &"inspect_radio", &"search_pilot_coat", &"search_wreckage"]

var _failures := 0


func _initialize() -> void:
	_test_defaults()
	_test_detection()
	var objectives := _load_all()
	_test_each(objectives)
	_test_links(objectives)
	_test_texts(objectives)
	_test_first_chapter(objectives)
	_test_states(objectives)
	_test_out_of_order(objectives)
	_test_conditions()
	_test_death(objectives)
	_test_saved_state(objectives)
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	quit(0 if _failures == 0 else 1)


func _test_defaults() -> void:
	var objective := Objective.new()
	_check(objective is Resource and objective.id == &"" and objective.title_key == "" and objective.description_key == "", "um objetivo novo começa sem id nem textos")
	_check(objective.chapter == 1 and objective.category == Objective.Category.MAIN and objective.priority == 0, "por padrão, é principal e do capítulo 1")
	_check(objective.after.is_empty() and objective.unlock_facts.is_empty() and objective.goal_facts.is_empty(), "por padrão, não tem condições")
	_check(objective.starts_alone, "por padrão, começa sozinho")
	objective.goal_facts.append(&"some_fact")
	_check(Objective.new().goal_facts.is_empty(), "um objetivo não divide as listas com outro")


## Definições erradas de propósito: a conferência precisa acusar cada uma.
func _test_detection() -> void:
	_check(_make(&"good").problems().is_empty(), "uma definição correta não tem problemas")
	for wrong: Array in [
		["id", &"", "sem id"],
		["chapter", 0, "capítulo fora de 1 a 5"],
		["chapter", 6, "capítulo fora de 1 a 5"],
		["category", 7, "categoria inválida"],
		["title_key", "", "sem chave de texto"],
		["description_key", "", "sem chave de texto"],
		["goal_facts", [] as Array[StringName], "sem fato de conclusão"],
		["goal_facts", [&""] as Array[StringName], "nome vazio em uma condição"],
	]:
		var objective := _make(&"bad")
		objective.set(wrong[0], wrong[1])
		_check(objective.problems() == PackedStringArray([wrong[2]]), "acusa %s = %s: %s" % [wrong[0], wrong[1], wrong[2]])
	var renamed: Objective = load(FOLDER.path_join("find_shelter.tres")).duplicate()
	renamed.id = &"other"
	renamed.take_over_path("res://resources/objectives/not_saved.tres")
	_check("id diferente do nome do arquivo" in renamed.problems(), "acusa id diferente do arquivo")
	_check(_repeated([_make(&"a"), _make(&"a")]) == [&"a"], "acusa id repetido")
	_check(_unknown([_make(&"a", [&"lost"])]) == [&"lost"], "acusa objetivo anterior que não existe")
	_check(_in_cycle([_make(&"a", [&"a"])]) == [&"a"], "acusa objetivo que depende de si mesmo")
	_check(_in_cycle([_make(&"a", [&"c"]), _make(&"b", [&"a"]), _make(&"c", [&"b"]), _make(&"d")]).size() == 3, "acusa uma volta de três objetivos")
	_check(_in_cycle([_make(&"a"), _make(&"b", [&"a"]), _make(&"c", [&"a"]), _make(&"d", [&"b", &"c"])]).is_empty(), "dois caminhos até o mesmo objetivo não são uma volta")


func _test_each(objectives: Array[Objective]) -> void:
	_check(not objectives.is_empty(), "há objetivos definidos (%d)" % objectives.size())
	for objective in objectives:
		var problems := objective.problems()
		_check(problems.is_empty(), "%s está bem definido %s" % [objective.resource_path.get_file(), ", ".join(problems)])


func _test_links(objectives: Array[Objective]) -> void:
	_check(_repeated(objectives).is_empty(), "nenhum id se repete %s" % [_repeated(objectives)])
	_check(_unknown(objectives).is_empty(), "todo objetivo anterior existe %s" % [_unknown(objectives)])
	_check(_in_cycle(objectives).is_empty(), "nenhum objetivo espera por si mesmo %s" % [_in_cycle(objectives)])


func _test_texts(objectives: Array[Objective]) -> void:
	for language: String in ["pt_BR", "en"]:
		var texts := load("res://translations/ui.%s.translation" % language) as Translation
		for objective in objectives:
			for key: String in [objective.title_key, objective.description_key]:
				_check(texts.get_message(key) != "", "%s existe em %s" % [key, language])


func _test_first_chapter(objectives: Array[Objective]) -> void:
	var chapter := objectives.filter(func(objective: Objective) -> bool: return objective.chapter == 1)
	var ids := chapter.map(func(objective: Objective) -> StringName: return objective.id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	_check(ids == Array(FIRST_CHAPTER), "o capítulo 1 tem os seis objetivos aprovados %s" % [ids])
	for objective: Objective in chapter:
		var words := " ".join([objective.id] + objective.goal_facts + objective.unlock_facts)
		_check(not ("fire" in words), "%s não pede fogueira, que é do capítulo 2" % objective.id)
		_check(objective.starts_alone == (objective.category == Objective.Category.MAIN), "%s: só os principais começam sozinhos" % objective.id)


func _test_states(objectives: Array[Objective]) -> void:
	var manager := _manager(objectives)
	var changes: Array[String] = []
	var known: Array[StringName] = []
	manager.state_changed.connect(func(id: StringName, state: ObjectiveManager.State) -> void:
		changes.append("%s %s" % [id, ObjectiveManager.State.keys()[state]]))
	manager.learned.connect(func(fact: StringName) -> void: known.append(fact))
	_check(_names(manager) == "cross_crevice LOCKED, find_backpack ACTIVE, find_shelter LOCKED, find_water_source LOCKED, find_way_out LOCKED, follow_cuts LOCKED, inspect_first_cut LOCKED, inspect_radio LOCKED, make_campfire LOCKED, make_torch LOCKED, reach_lookout LOCKED, search_pilot_coat LOCKED, search_wreckage ACTIVE, spend_first_night LOCKED", "no começo, só a mochila e a mala estão ativas")
	_check(not manager.start(&"inspect_radio") and not manager.start(&"lost"), "não começa um objetivo bloqueado nem um que não existe")

	manager.record(&"searched_suitcase")
	_check(_names(manager) == "cross_crevice LOCKED, find_backpack ACTIVE, find_shelter ACTIVE, find_water_source ACTIVE, find_way_out LOCKED, follow_cuts LOCKED, inspect_first_cut LOCKED, inspect_radio AVAILABLE, make_campfire LOCKED, make_torch LOCKED, reach_lookout LOCKED, search_pilot_coat ACTIVE, search_wreckage COMPLETED, spend_first_night LOCKED", "revistada a mala, água e abrigo começam, e o rádio fica disponível")
	_check(changes.size() == 5, "cada mudança é avisada uma vez (%s)" % ", ".join(changes))
	changes.clear()
	manager.record(&"searched_suitcase")
	_check(changes.is_empty(), "repetir um fato físico não avisa de novo")

	_check(manager.start(&"inspect_radio") and changes == ["inspect_radio ACTIVE"], "o jogador começa o do rádio")
	_check(not manager.start(&"inspect_radio") and changes.size() == 1, "não começa duas vezes")
	changes.clear()
	manager.learn(&"found_shelter")
	manager.learn(&"found_shelter")
	_check(changes == ["find_shelter COMPLETED", "make_campfire ACTIVE"] and known == [&"found_shelter"], "achar o abrigo duas vezes conclui uma vez, e a fogueira passa a ser o próximo passo")
	manager.learn(&"saw_morpho")
	_check(changes.size() == 2 and known.size() == 2 and manager.knows(&"saw_morpho"), "uma descoberta sem objetivo também fica guardada")
	manager.learn(&"")
	manager.record(&"")
	_check(known.size() == 2 and not manager.has_fact(&""), "um fato sem nome é ignorado")
	_check(not manager.knows(&"searched_suitcase") and manager.has_fact(&"searched_suitcase"), "um fato físico não conta como conhecimento")
	manager.free()


func _test_out_of_order(objectives: Array[Objective]) -> void:
	var manager := _manager(objectives)
	manager.learn(&"found_shelter")
	manager.learn(&"inspected_radio")
	_check(manager.state_of(&"find_shelter") == ObjectiveManager.State.COMPLETED, "o abrigo achado antes da mala já vale")
	_check(manager.state_of(&"inspect_radio") == ObjectiveManager.State.COMPLETED, "o rádio examinado sem começar o objetivo já vale")
	_check(manager.state_of(&"find_water_source") == ObjectiveManager.State.LOCKED, "os outros continuam bloqueados")
	manager.free()
	# Todas as ordens possíveis destes fatos levam ao mesmo fim.
	var stuck := 0
	var orders := _orders([&"searched_suitcase", &"found_stream", &"found_shelter", &"inspected_radio", &"built_campfire", &"slept_in_shelter"])
	for order: Array in orders:
		manager = _manager(objectives)
		manager.record(&"took_backpack")
		manager.record(&"searched_pilot_coat")
		manager.record(&"built_torch")
		manager.record(&"reached_second_area")
		for known: StringName in [&"saw_plane", &"inspected_first_cut", &"found_spring_crevice", &"crossed_dark_passage"]:
			manager.learn(known)
		for fact: StringName in order:
			if fact == &"searched_suitcase":
				manager.record(fact)
			else:
				manager.learn(fact)
		stuck += int(objectives.any(func(objective: Objective) -> bool: return manager.state_of(objective.id) != ObjectiveManager.State.COMPLETED))
		manager.free()
	_check(orders.size() == 720 and stuck == 0, "nas %d ordens possíveis, nenhum objetivo trava" % orders.size())


func _test_conditions() -> void:
	var both := _make(&"both")
	both.goal_facts = [&"one", &"two"]
	var hidden := _make(&"hidden")
	hidden.unlock_facts = [&"clue"]
	hidden.goal_facts = [&"three"]
	var orphan := _make(&"orphan", [&"lost"])
	var manager := _manager([both, hidden, orphan])
	manager.learn(&"one")
	_check(manager.state_of(&"both") == ObjectiveManager.State.ACTIVE, "com um fato de dois, continua ativo")
	manager.record(&"two")
	_check(manager.state_of(&"both") == ObjectiveManager.State.COMPLETED, "conhecimento e fato físico se completam")
	_check(manager.state_of(&"hidden") == ObjectiveManager.State.LOCKED, "sem a pista, fica bloqueado")
	manager.learn(&"clue")
	_check(manager.state_of(&"hidden") == ObjectiveManager.State.ACTIVE, "a pista o libera")
	_check(manager.state_of(&"orphan") == ObjectiveManager.State.LOCKED, "à espera de um objetivo que não existe, fica bloqueado")
	manager.free()


func _test_death(objectives: Array[Objective]) -> void:
	var fire := _make(&"make_first_fire")
	fire.goal_facts = [&"built_campfire"]
	var clock := DayCycle.new()
	var manager := _manager(objectives + ([fire] as Array[Objective]))
	manager.clock = clock
	clock.elapsed = 100.0
	manager.learn(&"found_stream")
	var point := manager.save_state()

	clock.elapsed = 500.0
	manager.record(&"searched_suitcase")
	manager.start(&"inspect_radio")
	manager.record(&"built_campfire")
	manager.learn(&"found_shelter")
	_check(point.facts.is_empty() and point.knowledge.size() == 1, "o ponto salvo não muda com o que vem depois")
	var signals: Array[String] = []
	manager.state_changed.connect(func(id: StringName, _state: ObjectiveManager.State) -> void: signals.append(String(id)))
	manager.learned.connect(func(_fact: StringName) -> void: signals.append("learned"))
	manager.restored.connect(func() -> void: signals.append("restored"))
	clock.elapsed = 100.0
	manager.load_state(point)
	_check(signals == ["restored"], "voltar avisa uma vez, sem repetir conquistas")
	_check(manager.state_of(&"make_first_fire") == ObjectiveManager.State.ACTIVE, "a fogueira perdida volta a ser objetivo")
	_check(manager.state_of(&"search_wreckage") == ObjectiveManager.State.ACTIVE, "a mala cheia de novo também")
	_check(manager.state_of(&"find_shelter") == ObjectiveManager.State.COMPLETED, "o abrigo achado continua conhecido")
	_check(manager.state_of(&"inspect_radio") == ObjectiveManager.State.LOCKED, "o do rádio espera a mala outra vez")
	_check(manager.save_state().knowledge == {"found_stream": 100.0, "found_shelter": 100.0}, "nenhuma descoberta fica no futuro do relógio")
	manager.record(&"searched_suitcase")
	_check(manager.state_of(&"inspect_radio") == ObjectiveManager.State.ACTIVE, "a escolha de começar o rádio não se perdeu")
	_check(signals == ["restored", "inspect_radio", "search_pilot_coat", "search_wreckage"], "refazer o que se perdeu avisa só o que mudou (%s)" % ", ".join(signals))
	manager.free()
	clock.free()


func _test_saved_state(objectives: Array[Objective]) -> void:
	var clock := DayCycle.new()
	clock.elapsed = 812.5
	var manager := _manager(objectives)
	manager.clock = clock
	manager.record(&"searched_suitcase")
	manager.learn(&"found_shelter")
	manager.start(&"inspect_radio")
	var saved := manager.save_state()
	var read: Variant = JSON.parse_string(JSON.stringify(saved, "", true, true))
	_check(ObjectiveManager.is_state(saved) and ObjectiveManager.is_state(read) and read == saved, "o estado passa pelo JSON sem mudar")
	var reopened := _manager(objectives)
	reopened.clock = clock
	reopened.load_state(read)
	_check(_names(reopened) == _names(manager) and reopened.save_state() == saved, "aberto de novo, o jogo continua igual")

	read.knowledge["old_place"] = 5.0
	read.started.append("old_objective")
	reopened.load_state(read)
	_check(ObjectiveManager.is_state(read) and _names(reopened) == _names(manager), "nomes desconhecidos não estragam o ponto")
	_check("old_objective" not in reopened.save_state().started, "um objetivo que não existe mais é esquecido")
	reopened.free()

	reopened = _manager(objectives)
	var fresh := _names(reopened)
	reopened.load_state({})
	_check(_names(reopened) == fresh, "um ponto antigo, sem objetivos, começa do zero")
	reopened.free()
	for wrong: Variant in [null, [], {}, {"knowledge": {}, "facts": {}}, {"knowledge": [], "facts": {}, "started": []},
			{"knowledge": {"a": "1"}, "facts": {}, "started": []}, {"knowledge": {}, "facts": {"a": -1.0}, "started": []},
			{"knowledge": {}, "facts": {"a": INF}, "started": []}, {"knowledge": {}, "facts": {}, "started": [1.0]}]:
		_check(not ObjectiveManager.is_state(wrong), "recusa o estado %s" % [wrong])
	manager.free()
	clock.free()


func _manager(objectives: Array[Objective]) -> ObjectiveManager:
	var manager := ObjectiveManager.new()
	manager.objectives = objectives
	manager._ready()
	return manager


## Os estados de todos, em ordem alfabética.
func _names(manager: ObjectiveManager) -> String:
	var names := manager.objectives.map(func(objective: Objective) -> String:
		return "%s %s" % [objective.id, ObjectiveManager.State.keys()[manager.state_of(objective.id)]])
	names.sort()
	return ", ".join(names)


func _orders(facts: Array) -> Array:
	if facts.size() <= 1:
		return [facts]
	var orders := []
	for fact: StringName in facts:
		var rest := facts.duplicate()
		rest.erase(fact)
		for order: Array in _orders(rest):
			orders.append([fact] + order)
	return orders


func _load_all() -> Array[Objective]:
	var objectives: Array[Objective] = []
	for file in DirAccess.get_files_at(FOLDER):
		var objective := load(FOLDER.path_join(file)) as Objective
		_check(objective != null, "%s é um objetivo" % file)
		if objective:
			objectives.append(objective)
	return objectives


func _make(id: StringName, after: Array[StringName] = []) -> Objective:
	var objective := Objective.new()
	objective.id = id
	objective.title_key = "TITLE"
	objective.description_key = "DESCRIPTION"
	objective.after = after
	objective.goal_facts = [&"fact"]
	return objective


func _repeated(objectives: Array[Objective]) -> Array[StringName]:
	var seen: Array[StringName] = []
	var repeated: Array[StringName] = []
	for objective in objectives:
		if objective.id in seen:
			repeated.append(objective.id)
		seen.append(objective.id)
	return repeated


func _unknown(objectives: Array[Objective]) -> Array[StringName]:
	var unknown: Array[StringName] = []
	for objective in objectives:
		for id in objective.after:
			if not objectives.any(func(other: Objective) -> bool: return other.id == id):
				unknown.append(id)
	return unknown


## Retira, um a um, os que não esperam por mais ninguém. Os que sobram estão em
## uma volta sem fim ou dependem de uma.
func _in_cycle(objectives: Array[Objective]) -> Array[StringName]:
	var waiting: Array[StringName] = []
	for objective in objectives:
		waiting.append(objective.id)
	var has_changed := true
	while has_changed:
		has_changed = false
		for objective in objectives:
			if objective.id in waiting and not objective.after.any(func(id: StringName) -> bool: return id in waiting):
				waiting.erase(objective.id)
				has_changed = true
	return waiting


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
