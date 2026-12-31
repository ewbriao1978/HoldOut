class_name Need
extends Node
## Uma necessidade do corpo, que cai com o tempo: sede ou fome.
## Não conhece a vida, a interface nem a comida; só avisa por Signals.

enum Level { FINE, LOW, CRITICAL, EMPTY }

signal changed(value: float, maximum: float)
signal level_changed(level: Level, previous: Level)

@export var config: NeedConfig

var value := 0.0
var level := Level.FINE
## Ritmo da queda; 1.0 é o normal. O jogador aumenta ao correr.
var effort := 1.0


func _ready() -> void:
	value = config.starting
	level = _level_of(value)


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	if value > 0.0:
		_set_value(value - config.maximum / (config.minutes_to_empty * 60.0) * effort * seconds)


func ratio() -> float:
	return value / config.maximum


func restore(amount: float) -> void:
	_set_value(value + amount)


## Recomeça com este valor; o inicial, se nada for dito. Usado depois da morte.
func reset(amount := config.starting) -> void:
	_set_value(amount)


## Chave do aviso do nível atual; vazia quando está tudo bem.
func notice_key() -> String:
	return ["", config.low_key, config.critical_key, config.empty_key][level]


func _set_value(new_value: float) -> void:
	value = clampf(new_value, 0.0, config.maximum)
	changed.emit(value, config.maximum)
	var now := _level_of(value)
	if now != level:
		var previous := level
		level = now
		level_changed.emit(level, previous)


func _level_of(amount: float) -> Level:
	if amount <= 0.0:
		return Level.EMPTY
	if amount < config.maximum * config.critical_ratio:
		return Level.CRITICAL
	return Level.LOW if amount < config.maximum * config.low_ratio else Level.FINE
