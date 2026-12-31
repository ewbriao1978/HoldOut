class_name ObjectiveManager
extends Node
## Guarda o que Arthur sabe e o que fez, e calcula o estado de cada objetivo.
##
## Há dois tipos de fato. O conhecimento, como um lugar achado, fica depois da
## morte. O fato físico, como uma fogueira acesa, volta ao último ponto salvo.
## Os dois são guardados mesmo sem um objetivo à espera deles: o que o jogador
## faz antes da hora também vale. Repetir um fato não muda nada.

## Emitido quando algo que aconteceu no jogo muda um objetivo.
signal state_changed(id: StringName, state: State)
## Emitido na primeira vez em que Arthur fica sabendo de algo.
signal learned(fact: StringName)
## Emitido depois de voltar a um ponto. Substitui os avisos um a um: quem
## mostra os objetivos deve ler tudo de novo.
signal restored

enum State { LOCKED, AVAILABLE, ACTIVE, COMPLETED }

@export var objectives: Array[Objective] = []
## Opcional: sem relógio, todo momento é zero.
@export var clock: DayCycle

## Fato: momento em que aconteceu, no relógio do jogo.
var _knowledge: Dictionary[StringName, float] = {}
var _facts: Dictionary[StringName, float] = {}
## Objetivos que o jogador escolheu começar. Uma escolha não se perde na morte.
var _started: Array[StringName] = []
## Últimos estados avisados.
var _states: Dictionary[StringName, State] = {}


func _ready() -> void:
	_states = _current_states()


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
	if clock:
		# O relógio voltou: nada pode ter sido descoberto no futuro.
		for fact in _knowledge:
			_knowledge[fact] = minf(_knowledge[fact], clock.elapsed)
	_states = _current_states()
	restored.emit()


## Confere só a forma. Um nome desconhecido não estraga o ponto inteiro.
static func is_state(state: Variant) -> bool:
	return (state is Dictionary and _are_facts(state.get("knowledge")) and _are_facts(state.get("facts"))
		and state.get("started") is Array and state.started.all(func(id: Variant) -> bool: return id is String))


static func _are_facts(saved: Variant) -> bool:
	return (saved is Dictionary and saved.keys().all(func(fact: Variant) -> bool: return fact is String)
		and saved.values().all(func(moment: Variant) -> bool: return moment is float and is_finite(moment) and moment >= 0.0))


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
