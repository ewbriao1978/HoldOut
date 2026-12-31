class_name Drinking
extends Node
## Beber com a mão ou encher a garrafa: acha a água à frente e conduz o gesto.
##
## O jogador chama step(); o corpo e a interface reagem aos Signals.

## Emitido quando passa a dar, ou deixa de dar, para beber.
signal available_changed(is_available: bool)
## O mesmo, para encher a garrafa.
signal fill_changed(can_fill: bool)
signal started
## Emitido a cada gole, quando a mão chega à boca.
signal gulped
## Emitido quando a garrafa fica cheia.
signal filled
## Emitido no fim ou na interrupção.
signal ended

@export var config: DrinkConfig

var is_available := false
var can_fill := false
## Verdadeiro enquanto enche a garrafa, em vez de beber.
var is_filling := false
## Ponto da superfície que a mão toca.
var water_point := Vector3.ZERO
## Tempo desde o início; negativo quando não está bebendo.
var time := -1.0

var _gulps_done := 0

@onready var _player: Player = owner
@onready var _body: PlayerBody = owner.get_node("Body")
@onready var _posture: Posture = owner.get_node("Posture")
@onready var _wading: Wading = owner.get_node("Wading")
@onready var _thirst: Need = owner.get_node("Thirst")
@onready var _inventory: Inventory = owner.get_node("Inventory")


func is_busy() -> bool:
	return time >= 0.0


func start() -> void:
	if not is_available or is_busy():
		return
	_begin(false)


func fill() -> void:
	if can_fill and not is_busy():
		_begin(true)


## Avança um instante de física. is_free diz se o corpo pode começar a beber.
func step(delta: float, is_free: bool) -> void:
	if not is_busy():
		_look_for_water(is_free and not _posture.is_crawling())
		return
	time += delta
	if is_filling:
		if _gulps_done == 0 and time >= config.bend_time + config.fill_time:
			_gulps_done = 1
			filled.emit()
	elif _gulps_done < config.gulps and time >= config.bend_time + (_gulps_done + 0.6) * config.gulp_time:
		_gulps_done += 1
		_thirst.restore(config.hydration)
		gulped.emit()
	if time >= duration():
		_end()


func cancel() -> void:
	_look_for_water(false)
	if is_busy():
		_end()


func duration() -> float:
	return config.bend_time + _water_time() + config.rise_time


## Parte do caminho da mão entre a água (0) e a boca (1).
func hand_raise() -> float:
	var into := time - config.bend_time
	if is_filling or into < 0.0 or into > _water_time():
		return 0.0
	var phase := fmod(into, config.gulp_time) / config.gulp_time
	return smoothstep(0.15, 0.5, phase) * (1.0 - smoothstep(0.72, 1.0, phase))


## Tempo com a mão na água.
func _water_time() -> float:
	return config.fill_time if is_filling else config.gulps * config.gulp_time


func _begin(to_fill: bool) -> void:
	is_filling = to_fill
	_set_available(false)
	_set_can_fill(false)
	time = 0.0
	_gulps_done = 0
	started.emit()


func _end() -> void:
	time = -1.0
	ended.emit()


## Com sede, dá para beber; com a garrafa menos que cheia, dá para enchê-la.
func _look_for_water(is_free: bool) -> void:
	var bottle := _inventory.bottle()
	var is_thirsty := _thirst.ratio() < config.enough_ratio
	var has_room := bottle != null and not bottle.is_full()
	var has_water := is_free and (is_thirsty or has_room) and _find_water()
	_set_available(has_water and is_thirsty)
	_set_can_fill(has_water and has_room)


func _set_available(value: bool) -> void:
	if value != is_available:
		is_available = value
		available_changed.emit(value)


func _set_can_fill(value: bool) -> void:
	if value != can_fill:
		can_fill = value
		fill_changed.emit(value)


func _find_water() -> bool:
	water_point = _wading.water_at(_player.global_position + _body.forward() * config.reach, config.min_depth)
	if water_point == Vector3.INF:
		return false
	var height := water_point.y - _player.global_position.y
	return height > config.lowest and height < config.highest
