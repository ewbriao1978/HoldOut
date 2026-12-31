extends SceneTree
## Testa vida, veneno, ferimentos, morte e retorno.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_health.gd

const SNAKE := preload("res://resources/fauna/lancehead_bite.tres")
const SPIDER := preload("res://resources/fauna/goliath_bite.tres")

var _failures := 0
var _causes: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(0.5)
	var player: Player = main.get_node("Player")
	var health := player.health
	var death: Control = main.find_child("Death", true, false)
	var start := player.global_position
	health.died.connect(func(cause: String) -> void: _causes.append(cause))

	_check(is_equal_approx(health.value, health.config.maximum), "começa com a vida cheia")
	_check(not death.visible, "a tela de morte começa escondida")

	health.take(SPIDER, start)
	_check(is_equal_approx(health.value, 100.0 - SPIDER.damage), "a mordida da aranha tira %d de vida" % SPIDER.damage)
	_check(health.is_staggered(), "o golpe abala o personagem")
	await _wait(0.3)
	_check(health.is_staggered(), "0,3 s depois, ele ainda está abalado")
	await _wait(0.5)
	_check(not health.is_staggered(), "0,8 s depois, já se firmou")
	# Em repouso, o veneno demoraria mais: aqui ele se mexe.
	health.venom_pace = 1.0
	player.condition.config.venom_rest_pace = 1.0
	await _wait(SPIDER.venom_seconds + 0.2)
	_check(not health.is_poisoned(), "o veneno da aranha passa")
	_check(absf(health.value - (100.0 - SPIDER.damage - SPIDER.venom_damage)) < 0.6, "o veneno tira o total previsto (vida %.1f)" % health.value)
	var low := health.value
	await _wait(health.config.recovery_delay - 3.0)
	_check(is_equal_approx(health.value, low), "a recuperação espera depois do veneno")
	await _wait(14.0)
	_check(health.value > low + health.config.recovery * 9.0, "sem novos golpes, a vida se recupera (%.1f)" % health.value)

	health.take(SNAKE, start)
	low = health.value
	await _wait(5.0)
	var expected := SNAKE.venom_damage / SNAKE.venom_seconds * 5.0
	_check(health.is_poisoned() and absf(low - health.value - expected) < 0.5, "o veneno da jararaca age aos poucos (%.1f para %.1f)" % [low, health.value])

	player.global_position += Vector3(3, 0.2, 2)
	for i in 6:
		health.take(SNAKE, start)
	_check(health.is_dead and is_zero_approx(health.value), "sem vida, ele morre")
	_check(_causes == ["CAUSE_SNAKE"], "a morte é avisada uma vez, com a causa certa")
	await _wait(0.5)
	_check(death.visible, "a tela mostra a morte")
	_check(tr("CAUSE_SNAKE") != "CAUSE_SNAKE" and tr("DEATH_TITLE") != "DEATH_TITLE", "os textos da morte têm tradução")
	var fallen := player.global_position
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_check(Vector2(player.global_position.x - fallen.x, player.global_position.z - fallen.z).length() < 0.3, "morto, ele não obedece aos comandos")
	_check(not player.can_interact() if player.has_method("can_interact") else true, "morto, ele não pega itens")
	await _wait(5.0)
	_check(not health.is_dead and is_equal_approx(health.value, 100.0), "depois da pausa, volta com a vida cheia")
	_check(not health.is_poisoned(), "volta sem veneno")
	_check(player.global_position.distance_to(start) < 0.6, "volta ao ponto de partida")
	_check(not death.visible, "a tela de morte some")
	_check(not player.posture.is_low(), "volta de pé")

	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _check(ok: bool, text: String) -> void:
	print(("ok     " if ok else "FALHA  ") + text)
	_failures += 0 if ok else 1
