class_name Health
extends Node
## Vida do personagem: ferimentos, veneno, recuperação e morte.
## Não conhece os bichos nem a interface; recebe um Attack e avisa por Signals.

signal changed(value: float, maximum: float)
## Emitido a cada ferimento, com o lugar de onde veio.
signal hurt(attack: Attack, from: Vector3)
signal venom_changed(is_poisoned: bool)
signal died(cause_key: String)
signal revived

@export var config: HealthConfig

var value := 0.0
var is_dead := false
## Ritmo da recuperação e do veneno; 1.0 é o normal.
var recovery_factor := 1.0
var venom_pace := 1.0

## Doses em ação: [vida por segundo, segundos restantes, chave da causa].
var _venom: Array[Array] = []
var _time_since_hurt := INF


func _ready() -> void:
	value = config.maximum


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if is_dead:
		return
	_time_since_hurt += delta
	if is_poisoned():
		_suffer_venom(delta * venom_pace)
	elif _time_since_hurt > config.recovery_delay and value < config.maximum:
		_set_value(value + config.recovery * recovery_factor * delta, "")


func is_poisoned() -> bool:
	return not _venom.is_empty()


## Verdadeiro logo depois de um golpe, enquanto o corpo reage.
func is_staggered() -> bool:
	return _time_since_hurt < config.stagger_seconds


func take(attack: Attack, from: Vector3) -> void:
	if is_dead:
		return
	_time_since_hurt = 0.0
	if attack.venom_damage > 0.0:
		var was_poisoned := is_poisoned()
		_venom.append([attack.venom_damage / attack.venom_seconds, attack.venom_seconds, attack.cause_key])
		if not was_poisoned:
			venom_changed.emit(true)
	hurt.emit(attack, from)
	_set_value(value - attack.damage, attack.cause_key)


## Perda lenta, sem golpe: falta de água ou de comida.
func drain(amount: float, cause_key: String) -> void:
	if is_dead:
		return
	hold_recovery()
	_set_value(value - amount, cause_key)


## Enquanto for chamada, a recuperação não começa.
func hold_recovery() -> void:
	_time_since_hurt = minf(_time_since_hurt, config.stagger_seconds)


## Tira uma parte do veneno que ainda vai agir.
func weaken_venom(part: float) -> void:
	for dose in _venom:
		dose[0] *= 1.0 - part


## Volta à vida, sem veneno; com a vida cheia, se nada for dito.
func revive(amount := config.maximum) -> void:
	is_dead = false
	_time_since_hurt = INF
	_clear_venom()
	_set_value(amount, "")
	revived.emit()


func _suffer_venom(delta: float) -> void:
	var loss := 0.0
	var cause := ""
	for dose in _venom:
		loss += dose[0] * minf(delta, dose[1])
		dose[1] -= delta
		cause = dose[2]
	_venom = _venom.filter(func(dose: Array) -> bool: return dose[1] > 0.0)
	if _venom.is_empty():
		venom_changed.emit(false)
	# O abalo do golpe passa, mas a recuperação só conta depois do veneno.
	_time_since_hurt = minf(_time_since_hurt, config.stagger_seconds)
	_set_value(value - loss, cause)


func _clear_venom() -> void:
	if is_poisoned():
		_venom.clear()
		venom_changed.emit(false)


func _set_value(new_value: float, cause_key: String) -> void:
	value = clampf(new_value, 0.0, config.maximum)
	changed.emit(value, config.maximum)
	if value <= 0.0 and not is_dead:
		is_dead = true
		_clear_venom()
		died.emit(cause_key)
