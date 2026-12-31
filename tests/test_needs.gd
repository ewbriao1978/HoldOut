extends SceneTree
## Testa sede e fome: queda, avisos, beber no igarapé, comer e morrer de falta.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_needs.gd

const TAPEREBA := preload("res://scenes/items/tapereba.tscn")
const STONE := preload("res://scenes/items/stone.tscn")
## Um trecho do igarapé.
const STREAM := Vector2(-7.5, 25)

var _failures := 0
var _main: Node
var _player: Player
var _hud: Hud
var _causes: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(0.5)
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	_player.health.died.connect(func(cause: String) -> void: _causes.append(cause))
	# Só o corpo interessa aqui: sem bichos no caminho.
	_main.get_node("FirstArea/Fauna").free()

	await _test_pace()
	_test_notices()
	await _test_drinking()
	await _test_interruption()
	await _test_eating()
	await _test_starving()

	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	_main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


func _test_pace() -> void:
	for need: Need in [_player.thirst, _player.hunger]:
		_check(need.level == Need.Level.FINE, "%s começa sem incomodar" % need.name)
		var before := need.value
		await _wait(6.0)
		var expected := need.config.maximum * 6.0 / (need.config.minutes_to_empty * 60.0)
		_check(absf(before - need.value - expected) < 0.02, "%s cai no ritmo configurado (%.2f em 6 s)" % [need.name, before - need.value])
	var thirst := _player.thirst
	Input.action_press("move_forward")
	Input.action_press("run")
	await _wait(0.5)
	var start := thirst.value
	await _wait(2.0)
	var spent := start - thirst.value
	_release()
	var walking := thirst.config.maximum * 2.0 / (thirst.config.minutes_to_empty * 60.0)
	_check(_player.thirst.effort > 1.0 and spent > walking * 1.8, "correr dá mais sede (%.2f em 2 s)" % spent)
	await _wait(1.0)
	_check(is_equal_approx(thirst.effort, 1.0), "parado, o ritmo volta ao normal")


func _test_notices() -> void:
	var warning: Label = _hud.get_node("%Warning")
	for need: Need in [_player.thirst, _player.hunger]:
		var config := need.config
		for part: Array in [[config.low_ratio, config.low_key], [config.critical_ratio, config.critical_key], [0.0, config.empty_key]]:
			need._set_value(config.maximum * part[0] - 0.01)
			_check(warning.text == part[1] and tr(part[1]) != part[1], "%s avisa: %s" % [need.name, tr(part[1])])
		warning.text = ""
		need._set_value(config.maximum)
		_check(warning.text == "", "%s não avisa ao melhorar" % need.name)
		_check(tr(config.cause_key) != config.cause_key, "%s tem causa de morte traduzida" % need.name)


func _test_drinking() -> void:
	var thirst := _player.thirst
	var drinking := _player.drinking
	thirst._set_value(30.0)
	await _place(_dry_spot())
	_check(not drinking.is_available and not _prompt().visible, "longe da água, não há comando")
	await _place(STREAM)
	_check(drinking.is_available and _prompt().visible and _prompt().text == "[E] Beber", "no igarapé, mostra o comando (%s)" % _prompt().text)
	var closest := [9.0, 9.0]
	var measure := func() -> void:
		var palm := (_player.find_child("Palm", true, false) as Node3D).global_position
		if drinking.is_busy():
			closest[0] = minf(closest[0], palm.distance_to(drinking.water_point))
			closest[1] = minf(closest[1], palm.distance_to(_mouth()))
	process_frame.connect(measure)
	var before := thirst.value
	var at := _player.global_position
	await _tap(&"interact")
	_check(drinking.is_busy() and not _prompt().visible, "o comando começa a beber")
	Input.action_press("move_forward")
	await _wait(drinking.duration() - 0.4)
	_check(_player.global_position.distance_to(at) < 0.1, "bebendo, ele fica no lugar")
	_release()
	await _wait(0.8)
	process_frame.disconnect(measure)
	var gained := drinking.config.gulps * drinking.config.hydration
	_check(absf(thirst.value - before - gained) < 1.0, "os goles matam a sede (%.0f para %.0f)" % [before, thirst.value])
	_check(closest[0] < 0.08, "a mão toca a água (%.0f cm)" % (closest[0] * 100.0))
	_check(closest[1] < 0.16, "a mão chega à boca (%.0f cm)" % (closest[1] * 100.0))
	_check(not drinking.is_busy() and drinking.is_available, "depois, dá para beber de novo")
	thirst._set_value(thirst.config.maximum)
	await _wait(0.1)
	_check(not drinking.is_available, "sem sede, o comando some")
	thirst._set_value(30.0)
	var stone: PickupItem = STONE.instantiate()
	stone.position = _player.global_position + Vector3(0, 0.4, -0.7)
	_main.add_child(stone)
	await _wait(0.2)
	_check(_player.interactor.target == stone and not drinking.is_available, "um item ao alcance tem preferência sobre a água")
	stone.free()
	await _wait(0.1)
	await _tap(&"crouch")
	await _wait(0.6)
	before = thirst.value
	await _tap(&"interact")
	await _wait(drinking.duration() + 0.2)
	_check(thirst.value > before + gained - 1.0 and _player.posture.is_low(), "agachado, também bebe")
	await _tap(&"crouch")
	await _wait(0.6)


func _test_interruption() -> void:
	var drinking := _player.drinking
	_player.thirst._set_value(30.0)
	await _place(STREAM)
	await _tap(&"interact")
	await _wait(0.6)
	_player.health.take(load("res://resources/fauna/goliath_bite.tres"), _player.global_position)
	_check(not drinking.is_busy(), "um golpe interrompe o gole")
	_check(_player.thirst.value < 31.0, "gole interrompido não mata a sede")
	await _wait(0.8)
	var at := _player.global_position
	Input.action_press("move_forward")
	await _wait(1.0)
	_release()
	_check(_player.global_position.distance_to(at) > 0.4, "depois, ele volta a andar")
	_player.health.revive()


func _test_eating() -> void:
	var hunger := _player.hunger
	var spot := _dry_spot()
	await _place(spot)
	var fruit: PickupItem = TAPEREBA.instantiate()
	fruit.position = _player.global_position + Vector3(0, 0.05, -0.8)
	_main.add_child(fruit)
	hunger._set_value(hunger.config.maximum)
	await _wait(0.3)
	_check(_prompt().text == "[E] Pegar: Taperebá   Segurar: comer", "a fruta oferece guardar ou comer (%s)" % _prompt().text)
	await _hold(&"interact")
	await _wait(0.3)
	_check(not _player.is_occupied() and is_instance_valid(fruit), "sem fome, ele não gasta a fruta")
	hunger._set_value(40.0)
	var closest := [9.0]
	var measure := func() -> void:
		var palm := (_player.find_child("Palm", true, false) as Node3D).global_position
		closest[0] = minf(closest[0], palm.distance_to(_mouth()))
	process_frame.connect(measure)
	await _hold(&"interact")
	await _wait(3.0)
	process_frame.disconnect(measure)
	_check(not is_instance_valid(fruit), "com fome, ele come")
	_check(absf(hunger.value - 58.0) < 0.5, "a fruta mata parte da fome (%.0f)" % hunger.value)
	_check(closest[0] < 0.16, "a fruta chega à boca (%.0f cm)" % (closest[0] * 100.0))
	_check((_hud.get_node("%Warning") as Label).text == "Comeu: Taperebá", "a tela diz o que ele comeu")


func _test_starving() -> void:
	var health := _player.health
	var thirst := _player.thirst
	health.revive()
	thirst._set_value(1.0)
	await _wait(1.5)
	var body := _player.get_node("Body/Model").find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(body.current_animation == "idle_tired" and is_equal_approx(health.value, 100.0), "a postura abatida avisa antes de a vida cair")
	thirst._set_value(0.0)
	await _wait(10.0)
	var lost := health.config.maximum - health.value
	_check(absf(lost - thirst.config.health_loss * 10.0) < 0.1, "sem água, a vida cai aos poucos (%.1f em 10 s)" % lost)
	thirst.restore(20.0)
	var low := health.value
	await _wait(health.config.recovery_delay + 3.0)
	_check(health.value > low + health.config.recovery * 2.0, "depois de beber, a vida volta a se recuperar")
	thirst._set_value(0.0)
	var stone: PickupItem = STONE.instantiate()
	stone.position = _player.global_position + Vector3(0, 0.05, -0.8)
	_main.add_child(stone)
	await _wait(0.2)
	await _tap(&"interact")
	_check(_player.interactor.is_busy(), "começa a pegar uma pedra")
	health._set_value(0.05, "")
	await _wait(1.0)
	_check(health.is_dead and _causes == ["CAUSE_THIRST"], "a falta de água mata, com a causa certa")
	_check(not _player.is_occupied(), "morrer interrompe a coleta")
	var frozen := _player.hunger.value
	await _wait(1.0)
	_check(is_equal_approx(_player.hunger.value, frozen), "morto, as necessidades param")
	await _wait(5.0)
	_check(not health.is_dead and thirst.value > 29.0 and _player.hunger.value > 29.0, "na volta, ele tem água e comida para recomeçar")
	_check(_player.hunger.is_physics_processing(), "e voltam a cair")


func _mouth() -> Vector3:
	var skeleton: Skeleton3D = _player.get_node("Body/Model").find_children("*", "Skeleton3D", true, false)[0]
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")) * PlayerBody.MOUTH


func _prompt() -> Label:
	return _hud.get_node("%Prompt")


## Chão seco e plano na clareira.
func _dry_spot() -> Vector2:
	return Vector2(-47, 42)


func _place(at: Vector2) -> void:
	_release()
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 40, at.y), Vector3(at.x, -10, at.y), 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	_player.velocity = Vector3.ZERO
	_player.global_position = (hit.position as Vector3) + Vector3.UP * 0.05
	(_player.get_node("Body") as Node3D).rotation = Vector3(0, PI, 0)
	(_player.get_node("CameraRig") as CameraRig).yaw = 0.0
	_player.reset_physics_interpolation()
	await _wait(0.6)


## Segura o botão o bastante para comer.
func _hold(action: StringName) -> void:
	Input.action_press(action)
	await _wait(_player.inventory.config.hold_time + 0.1)
	Input.action_release(action)
	await physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _wait(0.05)
	Input.action_release(action)
	await physics_frame


func _release() -> void:
	for action: StringName in [&"move_forward", &"run"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _check(ok: bool, text: String) -> void:
	print(("ok     " if ok else "FALHA  ") + text)
	_failures += 0 if ok else 1
