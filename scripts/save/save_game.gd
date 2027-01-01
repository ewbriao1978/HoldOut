class_name SaveGame
extends Node
## Junta o estado do jogo em um ponto salvo e o devolve depois.
##
## Os lugares que salvam são nós Area3D no grupo "save_point". Ao chegar a um
## deles, o jogo salva assim que for seguro. A morte volta ao ponto guardado
## na memória; ao abrir o jogo, ele vem do disco. O que Arthur descobriu é a
## exceção: não se perde na morte, e o ponto é regravado com isso.

## Emitido depois de gravar um ponto.
signal saved
## Emitido quando o disco recusou a gravação.
signal failed
## Emitido quando um ponto estragado foi ignorado.
signal damage_found

const POINT_GROUP := &"save_point"

@export var player: Player
@export var items: ItemArea
@export var clock: DayCycle
@export var weather: Weather
@export var atmosphere: Atmosphere
@export var camp: Camp
@export var objectives: ObjectiveManager
@export var config: SaveConfig
@export var folder := "user://saves"

var _store: SaveStore
## O ponto para onde a morte leva. Começa com o estado inicial.
var _current := {}
## O ponto mais recente achado no disco ao abrir o jogo.
var _found := {}
var _is_new_game := false
## O lugar em que o jogador está, até conseguir salvar.
var _pending := ""
var _since_saved := INF


func _ready() -> void:
	_current = _capture("")
	for point: Area3D in get_tree().get_nodes_in_group(POINT_GROUP):
		point.body_entered.connect(_on_arrived.bind(point))
		point.body_exited.connect(_on_left.bind(point))
	player.health.died.connect(func(_cause_key: String) -> void: _keep_knowledge())
	# Só o jogo de verdade mexe no disco. Testes e ferramentas abrem a mesma
	# cena dentro de outra e não podem tocar nos pontos do jogador.
	if get_tree().current_scene == owner:
		open(folder)


func _physics_process(delta: float) -> void:
	_since_saved += delta
	if _pending == "" or not is_safe():
		return
	if _pending == _current.point and _since_saved < config.repeat_seconds:
		return
	save(_pending)
	_pending = ""


## Passa a usar o disco e procura um ponto salvo nele.
func open(path: String) -> void:
	_store = SaveStore.new(path, _is_valid)
	_found = _store.latest()
	if _store.found_damage:
		damage_found.emit()


func has_saved_game() -> bool:
	return not _found.is_empty()


## Retoma o jogo do disco.
func resume() -> void:
	_current = _found
	restore()


## Os pontos antigos só somem quando o novo jogo salvar pela primeira vez.
func start_over() -> void:
	_is_new_game = true


func save(point: String) -> void:
	_current = _capture(point)
	_since_saved = 0.0
	if _write():
		saved.emit()
	else:
		failed.emit()


## Devolve o jogo ao último ponto.
func restore() -> void:
	# Pontos gravados antes de a bolsa existir só sabem o que sumiu do mapa.
	var has_bag := _current.has("bag")
	items.load_state(_current.taken if has_bag else items.only_food(_current.taken))
	# Quem já tem a mochila não acha outra: antes dela havia uma trouxa.
	if has_bag and _current.bag.bundle:
		items.take_away("Backpack")
	items.load_dropped(_current.dropped if has_bag else [])
	if has_bag:
		player.inventory.load_state(_current.bag)
	else:
		player.inventory.clear()
	for stash: Stash in get_tree().get_nodes_in_group(Stash.GROUP):
		if has_bag and _current.stashes.has(String(stash.id)):
			stash.load_state(_current.stashes[String(stash.id)])
		else:
			stash.reset()
	camp.load_state(_current.get("camp", []))
	player.load_state(_current.player, config.minimum)
	# Pontos gravados antes de o tempo existir não têm estas partes.
	if _current.has("clock"):
		clock.load_state(_current.clock)
	if _current.has("weather"):
		weather.load_state(_current.weather)
	atmosphere.refresh()
	# Por último: usa o relógio e, em pontos antigos, o que já voltou ao mundo.
	if not _current.has("objectives"):
		_current["objectives"] = objectives.guess_state()
	objectives.load_state(_current.objectives)
	_since_saved = 0.0


## Em perigo, um ponto salvo poderia prender o jogador em mortes seguidas.
func is_safe() -> bool:
	if not player.is_settled():
		return false
	return not is_danger_near()


func is_danger_near() -> bool:
	return get_tree().get_nodes_in_group(Animal.DANGER_GROUP).any(func(animal: Animal) -> bool:
		return animal.global_position.distance_to(player.global_position) < config.safe_distance)


## Salva assim que for seguro, sem depender de um lugar do mapa. Usado ao acordar.
func save_soon(point: String) -> void:
	_pending = point
	_since_saved = INF


## Na morte, junta ao ponto guardado o que foi descoberto depois dele. Assim,
## fechar o jogo antes de voltar também não apaga a descoberta. A parte física
## do ponto não muda.
func _keep_knowledge() -> void:
	# Sem um ponto de verdade, gravar apagaria o jogo antigo de quem começou outro.
	if _current.point == "":
		return
	var now := objectives.save_state()
	var before: Dictionary = _current.objectives
	if now.knowledge.size() == before.knowledge.size() and now.started.size() == before.started.size():
		return
	_current["objectives"] = {"knowledge": now.knowledge, "facts": before.facts, "started": now.started}
	if not _write():
		failed.emit()


func _write() -> bool:
	if _store and not _store.write(_current, _is_new_game):
		return false
	_is_new_game = false
	return true


func _on_arrived(_body: Node3D, point: Area3D) -> void:
	_pending = point.name


func _on_left(_body: Node3D, point: Area3D) -> void:
	if _pending == point.name:
		_pending = ""


func _capture(point: String) -> Dictionary:
	var stashes := {}
	for stash: Stash in get_tree().get_nodes_in_group(Stash.GROUP):
		stashes[String(stash.id)] = stash.save_state()
	return {
		"point": point,
		"player": player.save_state(),
		"taken": items.save_state(),
		"dropped": items.save_dropped(),
		"bag": player.inventory.save_state(),
		"stashes": stashes,
		"clock": clock.save_state(),
		"weather": weather.save_state(),
		"camp": camp.save_state(),
		"objectives": objectives.save_state(),
	}


func _is_valid(state: Dictionary) -> bool:
	if state.has("clock") and not DayCycle.is_state(state.clock) or state.has("weather") and not Weather.is_state(state.weather):
		return false
	if state.has("camp") and not Camp.is_state(state.camp):
		return false
	if state.has("objectives") and not ObjectiveManager.is_state(state.objectives):
		return false
	if state.has("bag") and not _is_bag_valid(state):
		return false
	return state.get("point") is String and Player.is_state(state.get("player")) and ItemArea.is_state(state.get("taken"))


## A bolsa, o que foi largado e os esconderijos só valem juntos: um sem o
## outro faria itens sumirem ou se repetirem.
func _is_bag_valid(state: Dictionary) -> bool:
	return (Inventory.is_state(state.bag) and ItemArea.is_dropped(state.get("dropped"))
		and state.get("stashes") is Dictionary and state.stashes.values().all(Stash.is_state))
