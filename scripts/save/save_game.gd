class_name SaveGame
extends Node
## Junta o estado do jogo em um ponto salvo e o devolve depois.
##
## Os lugares que salvam são nós Area3D no grupo "save_point". Ao chegar a um
## deles, o jogo salva assim que for seguro. A morte volta ao ponto guardado
## na memória; ao abrir o jogo, ele vem do disco.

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
@export var config: SaveConfig
@export var folder := "user://saves"

var _store: SaveStore
## O ponto para onde a morte leva. Começa com o estado inicial.
var _current := {}
## O ponto mais recente achado no disco ao abrir o jogo.
var _found := {}
var _is_new_game := false
## O lugar em que o jogador está, até conseguir salvar.
var _pending: Area3D
var _since_saved := INF


func _ready() -> void:
	_current = _capture("")
	for point: Area3D in get_tree().get_nodes_in_group(POINT_GROUP):
		point.body_entered.connect(_on_arrived.bind(point))
		point.body_exited.connect(_on_left.bind(point))
	# Só o jogo de verdade mexe no disco. Testes e ferramentas abrem a mesma
	# cena dentro de outra e não podem tocar nos pontos do jogador.
	if get_tree().current_scene == owner:
		open(folder)


func _physics_process(delta: float) -> void:
	_since_saved += delta
	if _pending == null or not is_safe():
		return
	if _pending.name == _current.point and _since_saved < config.repeat_seconds:
		return
	save(_pending.name)
	_pending = null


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
	if _store == null or _store.write(_current, _is_new_game):
		_is_new_game = false
		saved.emit()
	else:
		failed.emit()


## Devolve o jogo ao último ponto.
func restore() -> void:
	items.load_state(_current.taken)
	player.load_state(_current.player, config.minimum)
	# Pontos gravados antes de o tempo existir não têm estas partes.
	if _current.has("clock"):
		clock.load_state(_current.clock)
	if _current.has("weather"):
		weather.load_state(_current.weather)
	atmosphere.refresh()
	_since_saved = 0.0


## Em perigo, um ponto salvo poderia prender o jogador em mortes seguidas.
func is_safe() -> bool:
	if not player.is_settled():
		return false
	for animal: Animal in get_tree().get_nodes_in_group(Animal.DANGER_GROUP):
		if animal.global_position.distance_to(player.global_position) < config.safe_distance:
			return false
	return true


func _on_arrived(_body: Node3D, point: Area3D) -> void:
	_pending = point


func _on_left(_body: Node3D, point: Area3D) -> void:
	if _pending == point:
		_pending = null


func _capture(point: String) -> Dictionary:
	return {
		"point": point,
		"player": player.save_state(),
		"taken": items.save_state(),
		"clock": clock.save_state(),
		"weather": weather.save_state(),
	}


func _is_valid(state: Dictionary) -> bool:
	if state.has("clock") and not DayCycle.is_state(state.clock) or state.has("weather") and not Weather.is_state(state.weather):
		return false
	return state.get("point") is String and Player.is_state(state.get("player")) and ItemArea.is_state(state.get("taken"))
