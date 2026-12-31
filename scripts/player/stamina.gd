class_name Stamina
extends Node
## Fôlego do personagem. Não conhece o jogador nem a interface:
## apenas guarda o valor, aplica as regras e avisa por Signals.

## Emitido sempre que o valor muda.
signal changed(value: float, maximum: float)
## Emitido ao entrar ou sair do estado de cansaço (pouca stamina).
signal tired_changed(is_tired: bool)

@export var config: StaminaConfig

var value := 0.0
var is_tired := false
## Verdadeiro depois de zerar, até recuperar o suficiente para correr.
var is_exhausted := false

## Ritmo da recuperação; 1.0 é o normal.
var recovery_factor := 1.0
## Quanto correr custa; 1.0 é o normal.
var run_factor := 1.0

var _time_since_effort := 0.0


func _ready() -> void:
	value = config.maximum


func _physics_process(delta: float) -> void:
	_time_since_effort += delta
	if _time_since_effort > config.recovery_delay and value < config.maximum:
		_set_value(value + config.recovery * recovery_factor * delta)


func can_run() -> bool:
	return value > 0.0 and not is_exhausted


## Gasta o fôlego de um instante de corrida.
func spend_running(delta: float) -> void:
	_time_since_effort = 0.0
	_set_value(value - config.run_cost * run_factor * delta)


## Paga o custo do pulo. Devolve falso, sem gastar nada, se faltar força.
func try_spend_jump() -> bool:
	if value < config.jump_cost:
		return false
	_time_since_effort = 0.0
	_set_value(value - config.jump_cost)
	return true


## Fôlego cheio de uma vez.
func refill() -> void:
	_set_value(config.maximum)


func _set_value(new_value: float) -> void:
	value = clampf(new_value, 0.0, config.maximum)
	if value <= 0.0:
		is_exhausted = true
	elif value >= config.run_again_at:
		is_exhausted = false
	changed.emit(value, config.maximum)

	var tired_now := value < config.maximum * config.tired_ratio
	if tired_now != is_tired:
		is_tired = tired_now
		tired_changed.emit(is_tired)
