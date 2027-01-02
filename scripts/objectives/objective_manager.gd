class_name ObjectiveManager
extends Node
## Guarda o que Arthur sabe e o que fez, e calcula o estado de cada objetivo.
##
## Há dois tipos de fato. O conhecimento, como um lugar achado, fica depois da
## morte. O fato físico, como uma fogueira acesa, volta ao último ponto salvo.
## Os dois são guardados mesmo sem um objetivo à espera deles: o que o jogador
## faz antes da hora também vale. Repetir um fato não muda nada.
##
## Escuta os Signals do jogo; nenhum sistema precisa conhecê-lo. Os lugares que
## se descobrem são nós Area3D no grupo "discovery": chegar a "Shelter" é o
## fato "found_shelter".

## Emitido quando algo que aconteceu no jogo muda um objetivo.
signal state_changed(id: StringName, state: State)
## Emitido na primeira vez em que Arthur fica sabendo de algo.
signal learned(fact: StringName)
## Emitido depois de voltar a um ponto. Substitui os avisos um a um: quem
## mostra os objetivos deve ler tudo de novo.
signal restored

enum State { LOCKED, AVAILABLE, ACTIVE, COMPLETED }

const PLACE_GROUP := &"discovery"

@export var objectives: Array[Objective] = []
## Opcional: sem relógio, todo momento é zero.
@export var clock: DayCycle
## Opcionais, para as regras funcionarem sem o jogo.
@export var player: Player
@export var sleep: Sleep
## Avisa quando ele muda de região.
@export var regions: Regions

## Fato: momento em que aconteceu, no relógio do jogo.
var _knowledge: Dictionary[StringName, float] = {}
var _facts: Dictionary[StringName, float] = {}
## Objetivos que o jogador escolheu começar. Uma escolha não se perde na morte.
var _started: Array[StringName] = []
## Últimos estados avisados.
var _states: Dictionary[StringName, State] = {}
var _places: Array[Area3D] = []


func _ready() -> void:
	_states = _current_states()
	if player:
		player.searched.connect(_on_searched)
		player.examined.connect(func(clue: Clue) -> void: learn(StringName("inspected_%s" % clue.id)))
		player.consumed.connect(_on_consumed)
		player.bottle_filled.connect(record.bind(&"filled_bottle"))
		player.drinking.gulped.connect(record.bind(&"drank_water"))
		player.building.built.connect(_on_built)
		player.interactor.picked.connect(_on_picked)
	if sleep:
		sleep.woke.connect(_on_woke)
	if regions:
		watch(regions.first)
		regions.entered.connect(watch)
		regions.crossed.connect(func(id: StringName) -> void: record(StringName("reached_%s" % id)))


## Passa a reconhecer os lugares de uma região. A anterior já terá saído. Os
## lugares escuros ficam nas passagens, que não são de região nenhuma.
func watch(new_region: Node) -> void:
	_places.clear()
	for place: Area3D in get_tree().get_nodes_in_group(PLACE_GROUP):
		if new_region.is_ancestor_of(place):
			_places.append(place)
			if not place.body_entered.is_connected(_on_arrived):
				place.body_entered.connect(_on_arrived.bind(place))
	for dark: DarkPlace in get_tree().get_nodes_in_group(DarkPlace.GROUP):
		if not dark.crossed.is_connected(learn):
			dark.crossed.connect(learn.bind(StringName("crossed_" + String(dark.name).to_snake_case())))


## Registra algo que Arthur descobriu, leu ou examinou.
func learn(fact: StringName) -> void:
	if fact.is_empty() or _knowledge.has(fact):
		return
	_knowledge[fact] = _now()
	learned.emit(fact)
	_announce()


## Registra algo que ele fez no mundo.
func record(fact: StringName) -> void:
	if fact.is_empty() or _facts.has(fact):
		return
	_facts[fact] = _now()
	_announce()


## Começa um objetivo disponível. Falso se ele não estava disponível.
func start(id: StringName) -> bool:
	if state_of(id) != State.AVAILABLE:
		return false
	_started.append(id)
	_announce()
	return true


func knows(fact: StringName) -> bool:
	return _knowledge.has(fact)


func has_fact(fact: StringName) -> bool:
	return _knowledge.has(fact) or _facts.has(fact)


## A conclusão vem primeiro: o que já foi feito vale mesmo fora de ordem.
func state_of(id: StringName) -> State:
	var objective := _find(id)
	if objective == null:
		return State.LOCKED
	if _is_done(objective):
		return State.COMPLETED
	if not objective.after.all(_is_id_done) or not objective.unlock_facts.all(has_fact):
		return State.LOCKED
	if objective.starts_alone or id in _started:
		return State.ACTIVE
	return State.AVAILABLE


## Falso se só se cumpre em uma região que ficou para trás.
func is_within_reach(objective: Objective) -> bool:
	return regions == null or objective.region == regions.id


## Só tipos que o JSON devolve iguais.
func save_state() -> Dictionary:
	return {
		"knowledge": _to_saved(_knowledge),
		"facts": _to_saved(_facts),
		"started": _started.map(func(id: StringName) -> String: return String(id)),
	}


## Volta a um ponto. Os fatos físicos são trocados pelos do ponto; o
## conhecimento e as escolhas se somam aos que já existem. O relógio precisa
## ter voltado antes.
func load_state(state: Dictionary) -> void:
	_facts.clear()
	_add_saved(state.get("facts", {}), _facts)
	_add_saved(state.get("knowledge", {}), _knowledge)
	for id: String in state.get("started", []):
		# Um objetivo que deixou de existir é ignorado.
		if _find(id) and StringName(id) not in _started:
			_started.append(StringName(id))
	# Pontos gravados antes de a mochila ser um objetivo.
	if player and player.inventory.has_backpack and not _facts.has(&"took_backpack"):
		_facts[&"took_backpack"] = _now()
	if clock:
		# O relógio voltou: nada pode ter sido descoberto no futuro.
		for fact in _knowledge:
			_knowledge[fact] = minf(_knowledge[fact], clock.elapsed)
	_states = _current_states()
	restored.emit()


## O que dá para saber olhando o mundo, para pontos gravados antes de os
## objetivos existirem: o que já foi revistado e se há uma fogueira feita.
func guess_state() -> Dictionary:
	var knowledge := {}
	var facts := {}
	for stash: Stash in get_tree().get_nodes_in_group(Stash.GROUP):
		if stash.remaining.size() < stash.contents.size():
			(knowledge if _is_known(stash) else facts)[_fact_of(stash)] = _now()
	if get_tree().get_node_count_in_group(Campfire.GROUP) > 0:
		facts["built_campfire"] = _now()
	return {"knowledge": knowledge, "facts": facts, "started": []}


## Confere só a forma. Um nome desconhecido não estraga o ponto inteiro.
static func is_state(state: Variant) -> bool:
	return (state is Dictionary and _are_facts(state.get("knowledge")) and _are_facts(state.get("facts"))
		and state.get("started") is Array and state.started.all(func(id: Variant) -> bool: return id is String))


static func _are_facts(saved: Variant) -> bool:
	return (saved is Dictionary and saved.keys().all(func(fact: Variant) -> bool: return fact is String)
		and saved.values().all(func(moment: Variant) -> bool: return moment is float and is_finite(moment) and moment >= 0.0))


func _on_arrived(_body: Node3D, place: Area3D) -> void:
	learn(StringName("found_" + _name_of(place)))


func _on_searched(stash: Stash, _taken: Array[ItemData]) -> void:
	if _is_known(stash):
		learn(_fact_of(stash))
	else:
		record(_fact_of(stash))


## O rádio só se examina: saber que ele não funciona não se desfaz. Os outros
## lugares voltam a ficar cheios depois da morte.
func _is_known(stash: Stash) -> bool:
	return stash.id == &"radio"


func _fact_of(stash: Stash) -> String:
	return ("inspected_%s" if _is_known(stash) else "searched_%s") % stash.id


## A fruta também mata a sede, mas só a garrafa tem usos.
func _on_consumed(data: ItemData, _left: int) -> void:
	if data.charges > 0:
		record(&"drank_water")


func _on_picked(data: ItemData) -> void:
	if data.id == Inventory.BACKPACK:
		record(&"took_backpack")


func _on_built(kind: Buildable, _place: Transform3D) -> void:
	record(StringName("built_%s" % kind.id))


## Só conta a noite inteira: quem acordou antes, com sede ou chuva, dorme de novo.
func _on_woke(reason: String) -> void:
	if reason != Sleep.RESTED:
		return
	for place in _places:
		if place.overlaps_body(player):
			record(StringName("slept_in_" + _name_of(place)))


func _name_of(place: Area3D) -> String:
	return String(place.name).to_snake_case()


## Avisa só o que mudou desde a última vez.
func _announce() -> void:
	var before := _states
	_states = _current_states()
	var changed := _states.keys().filter(func(id: StringName) -> bool: return _states[id] != before.get(id))
	for id: StringName in changed:
		state_changed.emit(id, state_of(id))


func _current_states() -> Dictionary[StringName, State]:
	var states: Dictionary[StringName, State] = {}
	for objective in objectives:
		states[objective.id] = state_of(objective.id)
	return states


func _is_done(objective: Objective) -> bool:
	return not objective.goal_facts.is_empty() and objective.goal_facts.all(has_fact)


func _is_id_done(id: StringName) -> bool:
	var objective := _find(id)
	return objective != null and _is_done(objective)


func _find(id: StringName) -> Objective:
	for objective in objectives:
		if objective.id == id:
			return objective
	return null


func _now() -> float:
	return clock.elapsed if clock else 0.0


func _to_saved(facts: Dictionary[StringName, float]) -> Dictionary:
	var saved := {}
	for fact in facts:
		saved[String(fact)] = facts[fact]
	return saved


## De um fato repetido, vale a primeira vez.
func _add_saved(saved: Dictionary, facts: Dictionary[StringName, float]) -> void:
	for fact: String in saved:
		facts[StringName(fact)] = minf(saved[fact], facts.get(StringName(fact), INF))
