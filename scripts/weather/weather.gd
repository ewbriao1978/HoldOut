class_name Weather
extends Node
## Sorteia a chuva e diz como o tempo está agora. Não desenha nada:
## Atmosphere e Rain leem os valores daqui.

## Emitido quando o céu começa a fechar, de 1 a 2 minutos antes.
signal rain_coming
signal rain_started
signal rain_stopped

enum State { CLEAR, WARNING, RAINING }

@export var config: WeatherConfig

var state := State.RAINING
## Tempo até a próxima mudança, em segundos.
var time_left := 0.0
## Força desta chuva, de 0 a 1.
var strength := 1.0
## Tudo de 0 a 1, com mudança gradual.
var clouds := 0.0
var rain := 0.0
var wetness := 0.0

var _random := RandomNumberGenerator.new()


## O jogo começa no fim da tempestade que derrubou o avião.
func _ready() -> void:
	_random.randomize()
	time_left = config.opening_seconds
	strength = config.opening_strength
	clouds = strength
	rain = strength
	wetness = 1.0


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	time_left -= seconds
	while time_left <= 0.0:
		_next()
	var is_raining := state == State.RAINING
	var cloud_goal := 0.0
	var cloud_seconds := config.fade_seconds * 3.0
	if state != State.CLEAR:
		cloud_goal = strength
		if state == State.WARNING:
			cloud_seconds = config.shortest_warning * 60.0
	clouds = move_toward(clouds, cloud_goal, seconds / cloud_seconds)
	rain = move_toward(rain, strength if is_raining else 0.0, seconds / config.fade_seconds)
	wetness = move_toward(wetness, 1.0 if rain > 0.1 else 0.0, seconds / (config.soak_seconds if rain > 0.1 else config.dry_seconds))


func is_raining() -> bool:
	return rain > 0.05


func save_state() -> Dictionary:
	return {
		"state": float(state),
		"time_left": time_left,
		"strength": strength,
		"clouds": clouds,
		"rain": rain,
		"wetness": wetness,
	}


func load_state(saved: Dictionary) -> void:
	state = int(saved.state) as State
	for key: String in ["time_left", "strength", "clouds", "rain", "wetness"]:
		set(key, saved[key])


static func is_state(saved: Variant) -> bool:
	if not saved is Dictionary or not saved.get("state") in [0.0, 1.0, 2.0]:
		return false
	if not saved.get("time_left") is float or not is_finite(saved.time_left):
		return false
	for key: String in ["strength", "clouds", "rain", "wetness"]:
		var value: Variant = saved.get(key)
		if not value is float or not (value >= 0.0 and value <= 1.0):
			return false
	return true


func _next() -> void:
	match state:
		State.CLEAR:
			state = State.WARNING
			strength = _random.randf_range(0.6, 1.0)
			time_left += _minutes(config.shortest_warning, config.longest_warning)
			rain_coming.emit()
		State.WARNING:
			state = State.RAINING
			time_left += _minutes(config.shortest_rain, config.longest_rain)
			rain_started.emit()
		State.RAINING:
			state = State.CLEAR
			time_left += _minutes(config.shortest_pause, config.longest_pause)
			rain_stopped.emit()


func _minutes(least: float, most: float) -> float:
	return _random.randf_range(least, most) * 60.0
