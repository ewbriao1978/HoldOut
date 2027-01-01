class_name DayCycle
extends Node
## Relógio do jogo. Só conta o tempo: a luz fica em Atmosphere.
##
## Guarda um número só, os segundos reais desde o nascer do sol do primeiro
## dia. A hora e o dia são calculados a partir dele.

## Emitido quando o sol se põe (verdadeiro) ou nasce (falso).
signal night_changed(is_night: bool)

const SUNRISE := 6.0
const SUNSET := 18.0

@export var config: DayConfig

var elapsed := 0.0


func _ready() -> void:
	elapsed = _seconds_at(config.starting_hour)


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	var was_night := is_night()
	elapsed += seconds
	if is_night() != was_night:
		night_changed.emit(is_night())


## Hora do dia, de 0 a 24.
func hour() -> float:
	var light := config.light_minutes * 60.0
	var today := fposmod(elapsed, _day_seconds())
	if today < light:
		return SUNRISE + today / light * (SUNSET - SUNRISE)
	var night := (today - light) / (config.night_minutes * 60.0)
	return fposmod(SUNSET + night * (24.0 - SUNSET + SUNRISE), 24.0)


## O primeiro dia é 1. Um dia vai de um nascer do sol ao seguinte.
func day() -> int:
	return int(elapsed / _day_seconds()) + 1


func is_night() -> bool:
	return fposmod(elapsed, _day_seconds()) >= config.light_minutes * 60.0


## Quanto do dia, ou da noite, já passou: de 0 a 1.
func part() -> float:
	var light := config.light_minutes * 60.0
	var today := fposmod(elapsed, _day_seconds())
	return today / light if today < light else (today - light) / (config.night_minutes * 60.0)


## Segundos reais até a próxima vez em que der esta hora.
func seconds_to(wanted: float) -> float:
	return fposmod(_seconds_at(wanted) - elapsed, _day_seconds())


## Vai para uma hora do dia atual. Usado por testes e pelo benchmark.
func set_hour(new_hour: float) -> void:
	elapsed = (day() - 1) * _day_seconds() + _seconds_at(new_hour)


func save_state() -> float:
	return elapsed


func load_state(state: float) -> void:
	elapsed = state


static func is_state(state: Variant) -> bool:
	return state is float and is_finite(state) and state >= 0.0


func _day_seconds() -> float:
	return (config.light_minutes + config.night_minutes) * 60.0


## Segundos reais do nascer do sol até esta hora.
func _seconds_at(wanted: float) -> float:
	if wanted >= SUNRISE and wanted < SUNSET:
		return (wanted - SUNRISE) / (SUNSET - SUNRISE) * config.light_minutes * 60.0
	var into_night := fposmod(wanted - SUNSET, 24.0) / (24.0 - SUNSET + SUNRISE)
	return (config.light_minutes + into_night * config.night_minutes) * 60.0
