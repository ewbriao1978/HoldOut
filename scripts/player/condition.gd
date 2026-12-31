class_name Condition
extends Node
## Estado do corpo além das barras: dor, umidade, temperatura, cansaço e
## reserva nutricional. Junta esses estados à vida, à sede, à fome e ao fôlego.
##
## Tudo passa por advance(), que serve ao jogo e à simulação de vários dias.

enum Kind { PAIN, COLD, HEAT, FATIGUE, RESERVE }

## Emitido quando um estado passa a ser sentido, ou deixa de ser.
signal felt_changed(kind: Kind, is_felt: bool)

## Diferença entre começar e deixar de sentir, para o sinal não piscar.
const MARGIN := 0.8

@export var config: ConditionConfig

var pain := 0.0
var bandage_left := 0.0
## 0 seco a 1 encharcado.
var wetness := 0.0
## -1 frio a 1 calor.
var warmth := 0.0
var awake_minutes := 0.0
var reserve := 100.0

## O ambiente. Quem conhece o tempo e o lugar atualiza; sem isso, é ameno.
var rain := 0.0
var night := 0.0
var sun := 0.0
var is_covered := false
## Calor de uma fogueira por perto, de 0 a 1.
var fire := 0.0
## Dormindo: descansa e gasta menos.
var is_asleep := false

var _felt := {}

@onready var _health: Health = owner.get_node("Health")
@onready var _stamina: Stamina = owner.get_node("Stamina")
@onready var _thirst: Need = owner.get_node("Thirst")
@onready var _hunger: Need = owner.get_node("Hunger")


func _ready() -> void:
	_health.hurt.connect(_on_hurt)


## Avança o corpo. O esforço, o repouso e a água nas pernas vêm do jogador.
func advance(seconds: float, is_running := false, is_resting := false, water_depth := 0.0) -> void:
	if _health.is_dead:
		return
	_soothe(seconds, is_resting)
	_soak(seconds, water_depth)
	_change_warmth(seconds)
	awake_minutes = maxf(awake_minutes + (-config.sleep_rest if is_asleep else 1.0) * seconds / 60.0, 0.0)
	_thirst.effort = (_thirst.config.running_factor if is_running else 1.0) * (config.hot_thirst if is_felt(Kind.HEAT) else 1.0)
	_hunger.effort = (_hunger.config.running_factor if is_running else 1.0) * (config.cold_hunger if is_felt(Kind.COLD) else 1.0)
	if is_asleep:
		_thirst.effort = config.sleep_use
		_hunger.effort = config.sleep_use
	_starve(seconds)
	_health.venom_pace = config.venom_rest_pace if is_resting else 1.0
	_health.recovery_factor = config.bandage_recovery if bandage_left > 0.0 else 1.0
	_stamina.set_max_factor(stamina_factor())
	_update_felt()


func is_felt(kind: Kind) -> bool:
	return _felt.get(kind, false)


## Parte do passo normal que a dor permite.
func speed_factor() -> float:
	return 1.0 - config.pain_slowdown * pain / 100.0


## Parte da volta do fôlego que a dor permite.
func breath_factor() -> float:
	return 1.0 - config.pain_breath_loss * pain / 100.0


## 0 descansado a 1 exausto.
func fatigue() -> float:
	return clampf((awake_minutes - config.tired_after) / config.exhausted_after, 0.0, 1.0)


## Parte do fôlego que resta. Vale a pior causa, e não a soma das duas.
func stamina_factor() -> float:
	var rested := lerpf(1.0, config.exhausted_stamina, fatigue())
	var fed := lerpf(config.starved_stamina, 1.0, clampf(reserve / config.reserve_felt, 0.0, 1.0))
	return minf(rested, fed)


## Diz se um curativo serviria para alguma coisa agora.
func needs_bandage() -> bool:
	return bandage_left <= 0.0 and (pain > 1.0 or _health.value < _health.config.maximum * 0.95)


func bandage(relief: float) -> void:
	pain = maxf(pain - relief, 0.0)
	bandage_left = config.bandage_seconds
	_update_felt()


## Corpo são e seco, de barriga cheia.
func reset() -> void:
	pain = 0.0
	bandage_left = 0.0
	wetness = 0.0
	warmth = 0.0
	awake_minutes = 0.0
	reserve = 100.0
	_stamina.set_max_factor(1.0)
	_update_felt()


func save_state() -> Dictionary:
	return {
		"pain": pain, "bandage": bandage_left, "wetness": wetness,
		"warmth": warmth, "awake": awake_minutes, "reserve": reserve,
	}


func load_state(state: Dictionary, minimum: float) -> void:
	pain = clampf(state.pain, 0.0, 100.0)
	bandage_left = maxf(state.bandage, 0.0)
	wetness = clampf(state.wetness, 0.0, 1.0)
	warmth = clampf(state.warmth, -1.0, 1.0)
	awake_minutes = maxf(state.awake, 0.0)
	reserve = clampf(state.reserve, minimum, 100.0)
	_stamina.set_max_factor(stamina_factor())
	_update_felt()


static func is_state(state: Variant) -> bool:
	return state is Dictionary and ["pain", "bandage", "wetness", "warmth", "awake", "reserve"].all(func(key: String) -> bool:
		return state.get(key) is float and is_finite(state[key]))


func _on_hurt(attack: Attack, _from: Vector3) -> void:
	pain = minf(pain + attack.pain, 100.0)
	# O golpe novo não está coberto pelo curativo antigo.
	bandage_left = 0.0
	_update_felt()


func _soothe(seconds: float, is_resting: bool) -> void:
	var pace := config.pain_relief / 60.0
	if is_resting:
		pace *= config.pain_rest_factor
	if bandage_left > 0.0:
		pace *= config.pain_bandage_factor
	pain = maxf(pain - pace * seconds, 0.0)
	bandage_left = maxf(bandage_left - seconds, 0.0)


func _soak(seconds: float, water_depth: float) -> void:
	if rain > 0.05:
		wetness = minf(wetness + rain * seconds / config.soak_seconds, 1.0)
	else:
		var minutes := config.dry_covered_minutes if is_covered else config.dry_minutes
		# O sol forte seca em metade do tempo; o fogo, bem mais depressa.
		wetness = maxf(wetness - (1.0 + sun + fire * config.fire_dry) * seconds / (minutes * 60.0), 0.0)
	# Atravessar o igarapé molha as pernas.
	wetness = maxf(wetness, clampf(water_depth, 0.0, 0.7))


func _change_warmth(seconds: float) -> void:
	var target := sun * config.sun_heat * (1.0 - wetness) - wetness * lerpf(config.wet_day_cold, 1.0, night)
	# O fogo tira o frio, mas não faz calor.
	target = lerpf(target, maxf(target, 0.0), fire)
	warmth = move_toward(warmth, target, (1.0 + fire) * seconds / (config.change_minutes * 60.0))


## Sem água, a vida cai. Sem comida, o corpo gasta a reserva; só depois, a vida.
func _starve(seconds: float) -> void:
	if _thirst.level == Need.Level.EMPTY:
		_health.drain(_thirst.config.health_loss * seconds, _thirst.config.cause_key)
	var per_day: float = [config.gain_fed, -config.loss_low, -config.loss_critical, -config.loss_empty][_hunger.level]
	if is_asleep:
		# O sono não consome o corpo.
		per_day = maxf(per_day, 0.0)
	reserve = clampf(reserve + per_day * seconds / (config.day_minutes * 60.0), 0.0, 100.0)
	if _hunger.level == Need.Level.EMPTY:
		if reserve <= 0.0:
			_health.drain(_hunger.config.health_loss * seconds, _hunger.config.cause_key)
		else:
			_health.hold_recovery()


func _update_felt() -> void:
	_set_felt(Kind.PAIN, pain / config.pain_felt)
	_set_felt(Kind.COLD, -warmth / config.felt)
	_set_felt(Kind.HEAT, warmth / config.felt)
	_set_felt(Kind.FATIGUE, awake_minutes / config.tired_after)
	_set_felt(Kind.RESERVE, 1.0 if reserve < config.reserve_felt else 0.0)


## Começa a ser sentido em 1.0 e só passa um pouco abaixo disso.
func _set_felt(kind: Kind, strength: float) -> void:
	var now := strength >= (MARGIN if is_felt(kind) else 1.0)
	if now != is_felt(kind):
		_felt[kind] = now
		felt_changed.emit(kind, now)
