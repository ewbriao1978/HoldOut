class_name HandUse
extends Node
## Usar com a mão algo da bolsa: comer, beber da garrafa,
## enchê-la na chuva, cuidar de um ferimento, construir ou largar.
##
## Só conta o tempo e avisa. O jogador aplica o efeito quando a mão chega ao
## fim do gesto; interrompido antes disso, nada é gasto.

enum Kind { EAT, SIP, CATCH_RAIN, TREAT, BUILD, DROP }

signal started(stack: ItemStack, kind: Kind)
## Emitido no instante do efeito.
signal done(stack: ItemStack, kind: Kind)
## Emitido no fim ou na interrupção.
signal ended

## Partes do gesto: a mão chega, faz o efeito e começa a voltar.
const ARRIVE := 0.38
const EFFECT := 0.55
const LEAVE := 0.68

@export var config: InventoryConfig

var kind := Kind.EAT
var stack: ItemStack
## Tempo desde o início; negativo quando não está em uso.
var time := -1.0

var _is_done := false
var _build_seconds := 0.0


func is_busy() -> bool:
	return time >= 0.0


func start(item: ItemStack, use: Kind) -> void:
	if is_busy():
		return
	stack = item
	kind = use
	time = 0.0
	_is_done = false
	started.emit(stack, kind)


func build(item: ItemStack, seconds: float) -> void:
	_build_seconds = seconds
	start(item, Kind.BUILD)


func step(delta: float) -> void:
	if not is_busy():
		return
	time += delta
	var progress := time / duration()
	if not _is_done and progress >= _effect_at():
		_is_done = true
		done.emit(stack, kind)
	if progress >= 1.0:
		_end()


func cancel() -> void:
	if is_busy():
		_end()


## A garrafa só fica cheia, e o curativo só fica pronto, perto do fim.
func _effect_at() -> float:
	match kind:
		Kind.CATCH_RAIN:
			return 0.92
		Kind.TREAT:
			return 0.8
		Kind.BUILD:
			return 0.85
	return EFFECT


func duration() -> float:
	match kind:
		Kind.EAT:
			return config.eat_time
		Kind.SIP:
			return config.sip_time
		Kind.TREAT:
			return config.treat_time
		Kind.BUILD:
			return _build_seconds
		Kind.DROP:
			return config.drop_time
	return config.rain_time


## Quanto a mão já foi de onde estava até o alvo, de 0 a 1.
func hand_raise() -> float:
	if kind in [Kind.CATCH_RAIN, Kind.TREAT, Kind.BUILD]:
		return smoothstep(0.0, 0.8, time) * (1.0 - smoothstep(duration() - 0.7, duration(), time))
	var progress := time / duration()
	return smoothstep(0.0, ARRIVE, progress) * (1.0 - smoothstep(LEAVE, 1.0, progress))


func _end() -> void:
	time = -1.0
	stack = null
	ended.emit()
