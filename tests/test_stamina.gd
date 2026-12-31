extends SceneTree
## Verifica as regras da stamina, sem personagem nem interface.
## Uso: godot --headless --path . --script res://tests/test_stamina.gd

const STEP := 1.0 / 60.0

var _failures := 0


func _initialize() -> void:
	var stamina := Stamina.new()
	stamina.config = StaminaConfig.new()
	stamina._ready()
	var config := stamina.config
	var tired_events: Array[bool] = []
	stamina.tired_changed.connect(func(is_tired: bool) -> void: tired_events.append(is_tired))

	_check(stamina.value == config.maximum, "começa cheia")
	_check(stamina.try_spend_jump(), "permite o pulo com força")
	_check(is_equal_approx(stamina.value, config.maximum - config.jump_cost), "o pulo gasta o custo definido")

	var before := stamina.value
	_wait(stamina, config.recovery_delay * 0.9)
	_check(stamina.value == before, "não recupera durante a pausa")
	_wait(stamina, 1.1)
	_check(stamina.value > before + config.recovery * 0.9, "recupera depois da pausa")

	_wait(stamina, 5.0)
	var ran := 0.0
	while stamina.can_run():
		stamina.spend_running(STEP)
		ran += STEP
	_check(ran > 16.0, "com fôlego cheio, corre por %.0f s" % ran)
	_check(stamina.value == 0.0 and stamina.is_exhausted, "correr até o fim esgota")
	_check(tired_events == [true], "avisa o cansaço uma única vez")
	_check(not stamina.try_spend_jump() and stamina.value == 0.0, "nega o pulo sem gastar")

	_wait(stamina, config.recovery_delay + 1.0)
	_check(stamina.value > 0.0 and not stamina.can_run(), "não volta a correr cedo demais")
	_wait(stamina, 1.0)
	_check(stamina.value >= config.run_again_at and stamina.can_run(), "volta a correr após recuperar")
	_wait(stamina, 10.0)
	_check(stamina.value == config.maximum, "não passa do máximo")
	_check(tired_events == [true, false], "avisa o fim do cansaço")

	stamina.free()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	quit(0 if _failures == 0 else 1)


func _wait(stamina: Stamina, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		stamina._physics_process(STEP)


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
