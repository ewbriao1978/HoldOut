extends SceneTree
## Testa o salvamento: arquivos, lugares que salvam, perigo e volta da morte.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_save.gd
##
## Usa uma pasta só dele; os pontos do jogador não são tocados.

const FOLDER := "user://test_saves"
const SNAKE := preload("res://resources/fauna/lancehead_bite.tres")
const CLEARING := Vector2(-40, 48)

var _failures := 0
var _main: Node
var _player: Player
var _game: SaveGame
var _saves := 0
var _fails := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	_clean()
	_test_store()
	_clean()
	await _open_game()
	_check(_game._store == null, "dentro de um teste, o jogo não mexe nos pontos do jogador")
	_check(not (_main.get_node("StartPanel") as StartPanel).visible, "sem jogo salvo, a pergunta inicial não aparece")
	await _test_death_before_any_point()
	_game.open(FOLDER)
	await _test_points()
	await _test_danger()
	await _test_death()
	await _test_failure()
	await _test_reopen()
	await _test_panel()
	_main.free()
	_clean()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


func _test_store() -> void:
	var store := SaveStore.new(FOLDER, func(state: Dictionary) -> bool: return state.get("n") is float)
	_check(store.latest().is_empty() and not store.found_damage, "sem arquivos, não há ponto nem dano")
	for n in 5:
		_check(store.write({"n": float(n)}), "grava o ponto %d" % n)
	_check(store.latest().n == 4.0, "o mais novo é o último gravado")
	_check(_files().size() == 3, "só três pontos ficam, sem sobras (%s)" % ", ".join(_files()))
	# Os pontos 2, 3 e 4 estão nos arquivos 2, 0 e 1.
	var newest := store.path_of(1)
	var text := FileAccess.get_file_as_string(newest)
	for damage: Array in [
		["cortado ao meio", text.left(text.length() / 2)],
		["vazio", ""],
		["com um número trocado", text.replace("\"n\":4", "\"n\":9")],
		["com lixo", "não é um ponto salvo"],
		["com a soma certa e o conteúdo errado", _signed("{\"format\":1,\"number\":9,\"state\":{\"n\":\"4\"}}")],
		["de outro formato", _signed("{\"format\":99,\"number\":9,\"state\":{\"n\":4}}")],
	]:
		_write(newest, damage[1])
		_check(store.latest().get("n") == 3.0 and store.found_damage, "arquivo %s: volta ao ponto anterior" % damage[0])
	_check(store.write({"n": 5.0}) and store.latest().n == 5.0 and not store.found_damage, "o próximo ponto ocupa o lugar do estragado")
	for slot in SaveStore.SLOTS:
		_write(store.path_of(slot), "lixo")
	_check(store.latest().is_empty() and store.found_damage, "com os três estragados, não há ponto")
	store.write({"n": 6.0})
	store.write({"n": 7.0})
	_check(store.write({"n": 8.0}, true) and _files().size() == 1 and store.latest().n == 8.0, "o novo jogo apaga os pontos antigos ao salvar")


func _test_death_before_any_point() -> void:
	var start := _player.global_position
	var thirst := _player.thirst
	thirst._set_value(50.0)
	await _place(Vector2(-36, 42))
	await _die()
	_check(_flat_distance(start) < 0.3, "sem ponto salvo, volta ao começo")
	_check(thirst.value > thirst.config.starting - 1.0, "e com a água do começo")


func _test_points() -> void:
	for point: Area3D in get_nodes_in_group(SaveGame.POINT_GROUP):
		var before := _saves
		var at := Vector2(point.global_position.x, point.global_position.z)
		await _place(at)
		_check(absf(point.global_position.y - _player.global_position.y) < 1.5, "%s: o lugar fica na altura do chão" % point.name)
		_check(_saves == before + 1 and _game._current.point == String(point.name), "%s: chegar salva o jogo" % point.name)
		_check((_main.get_node("Hud/%SaveNotice") as Label).modulate.a > 0.5, "%s: o aviso aparece" % point.name)
		await _wait(1.0)
		_check(_saves == before + 1, "%s: ficar parado não salva de novo" % point.name)
		await _place(CLEARING)
		await _place(at)
		_check(_saves == before + 1, "%s: voltar logo depois também não" % point.name)
		await _place(CLEARING)
		_game._since_saved = INF
		await _place(at)
		_check(_saves == before + 2, "%s: voltar mais tarde salva" % point.name)
	_check(_files().size() == 3, "o disco guarda três pontos")
	for key: String in ["NOTICE_SAVED", "NOTICE_SAVE_FAILED", "NOTICE_SAVE_DAMAGED", "MENU_CONTINUE", "MENU_NEW_GAME", "MENU_NEW_GAME_NOTE"]:
		_check(tr(key) != key, "%s tem tradução" % key)


func _test_danger() -> void:
	await _leave()
	_player.health.take(SNAKE, _player.global_position)
	var before := _saves
	await _place(Vector2(-9, 21))
	await _wait(1.0)
	_check(_player.health.is_poisoned() and _saves == before, "envenenado, não salva")
	_player.health.revive()
	await _wait(0.2)
	_check(_saves == before + 1, "curado ainda no lugar, salva")

	await _leave()
	# Um bicho perigoso parado, só para medir a distância.
	var fake := Animal.new()
	fake.config = AnimalConfig.new()
	fake.config.attack = SNAKE
	_main.add_child(fake)
	fake.global_position = Vector3(-6, 2.8, 21)
	before = _saves
	await _place(Vector2(-9, 21))
	_check(_saves == before, "com um bicho perigoso por perto, não salva")
	fake.global_position = Vector3(40, 2.8, 21)
	await _wait(0.2)
	_check(_saves == before + 1, "quando ele se afasta, salva")
	fake.free()

	await _leave()
	before = _saves
	await _tap(&"crouch")
	await _wait(0.6)
	await _place(Vector2(-9, 21))
	_check(_player.posture.is_low() and _saves == before, "abaixado, espera")
	await _tap(&"crouch")
	await _wait(0.8)
	_check(_saves == before + 1, "ao se levantar, salva")


func _test_death() -> void:
	var items: ItemArea = _main.get_node("FirstArea/Items")
	# Pega um item, salva, pega outro e morre.
	items.get_node("Stone").free()
	await _leave()
	_player.health._set_value(70.0, "")
	_player.thirst._set_value(8.0)
	_player.hunger._set_value(55.0)
	await _place(Vector2(-9, 21))
	var at := _player.global_position
	var facing: float = _player.get_node("Body").rotation.y
	var place: Vector3 = items.get_node("Tapereba1").global_position
	await _place(Vector2(place.x, place.z) + Vector2(0.0, 0.75))
	_player.hunger._set_value(40.0)
	await _wait(0.3)
	_check(_player.interactor.target != null, "há uma fruta ao alcance")
	await _hold(&"interact")
	await _wait(2.5)
	_check(not items.has_node("Tapereba1") and _player.hunger.value > 50.0, "ele come a fruta")
	_player.thirst._set_value(90.0)
	await _die()
	_check(_flat_distance(at) < 0.3, "a morte volta ao último ponto")
	_check(absf(angle_difference(_player.get_node("Body").rotation.y, facing)) < 0.05, "virado para o mesmo lado")
	_check(absf(_player.health.value - 70.0) < 2.0, "com a vida do ponto (%.0f)" % _player.health.value)
	_check(absf(_player.hunger.value - 55.0) < 1.0, "com a comida do ponto (%.0f)" % _player.hunger.value)
	_check(absf(_player.thirst.value - 30.0) < 1.0, "com pouca água, volta com 30 (%.0f)" % _player.thirst.value)
	_check(items.has_node("Tapereba1") and not items.has_node("Stone"), "a fruta comida depois volta; a pedra pega antes, não")
	var camera: Camera3D = _player.get_node("CameraRig/Pitch/Arm/Camera")
	_check(camera.global_position.distance_to(_player.global_position) < 5.0, "a câmera já está com ele")
	_check(_player.can_interact() and not _player.is_occupied(), "e ele está livre para agir")
	await _place(Vector2(place.x, place.z) + Vector2(0.0, 0.75))
	await _wait(0.3)
	_check(_player.interactor.target == items.get_node("Tapereba1"), "a fruta que voltou pode ser pega de novo")

	# Morto com um item destacado, que some na volta.
	_game._current.taken = ["Stone", "Tapereba1"]
	_player.health._set_value(0.0, "CAUSE_SNAKE")
	await _wait(0.2)
	var prompt: Label = _main.get_node("Hud/%Prompt")
	_check(_player.interactor.target == null and not prompt.visible, "ao morrer, o destaque e o comando se apagam")
	await _wait(Respawn.PAUSE + 0.4)
	_check(not items.has_node("Tapereba1") and _player.interactor.target == null, "um item destacado pode sumir na volta")
	_check(not prompt.visible or prompt.text == "[E] Beber", "e o comando que resta é só o da água (%s)" % prompt.text)


func _test_failure() -> void:
	var good := _game._store
	var before := good.latest()
	# Um arquivo no lugar da pasta: nada pode ser gravado ali.
	_write(FOLDER + "/bloqueio", "x")
	_game._store = SaveStore.new(FOLDER + "/bloqueio", _game._is_valid)
	var fails := _fails
	await _leave()
	await _place(Vector2(-9, 21))
	_check(_fails == fails + 1, "se o disco recusar, o jogo avisa")
	_check((_main.get_node("Hud/%SaveNotice") as Label).text == "NOTICE_SAVE_FAILED", "com a mensagem certa")
	_check(good.latest() == before, "e os pontos anteriores continuam inteiros")
	_game._store = good
	DirAccess.remove_absolute(FOLDER + "/bloqueio")


func _test_reopen() -> void:
	await _leave()
	_player.hunger._set_value(61.0)
	await _place(Vector2(12, -62))
	var at := _player.global_position
	_main.free()
	await _open_game()
	_game.open(FOLDER)
	_check(_game.has_saved_game(), "ao abrir de novo, o jogo salvo é encontrado")
	_game.resume()
	await _wait(0.3)
	_check(_flat_distance(at) < 0.3 and absf(_player.hunger.value - 61.0) < 1.0, "continuar volta ao lugar e ao estado salvos")
	_check(not _main.has_node("FirstArea/Items/Stone"), "o item pego antes continua pego")


## A pergunta inicial e as duas respostas.
func _test_panel() -> void:
	for choice: String in ["Continue", "NewGame"]:
		_main.free()
		_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		_connect_game()
		# O teste não é a cena principal: abre a pasta e a pergunta à mão.
		_game.open(FOLDER)
		var panel: StartPanel = _main.get_node("StartPanel")
		panel._ready()
		_check(panel.visible and paused, "com jogo salvo, a pergunta aparece e o jogo espera")
		_check(panel.get_node("%Continue").has_focus(), "o botão Continuar já vem escolhido")
		var start := _player.global_position
		(panel.get_node("%" + choice) as Button).pressed.emit()
		await _wait(0.3)
		var opening: Opening = _main.get_node("Opening")
		if choice == "NewGame":
			_check(opening.stage == Opening.Stage.PROLOGUE, "Novo jogo passa pelo prólogo")
			opening._wake()
			await _wait(Opening.WAKE_SECONDS + 0.5)
		_check(not panel.visible and not paused and opening.stage == Opening.Stage.OFF, "%s: fecha a pergunta e solta o jogo" % choice)
		if choice == "Continue":
			_check(_flat_distance(start) > 50.0, "Continuar leva ao abrigo")
		else:
			_check(_flat_distance(start) < 0.3 and _files().size() == 3, "Novo jogo fica na clareira e ainda não apaga nada")
			await _place(Vector2(-9, 21))
			_check(_files().size() == 1, "ao salvar, o novo jogo substitui o antigo")


func _open_game() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_connect_game()
	await _wait(0.5)


func _connect_game() -> void:
	_player = _main.get_node("Player")
	_game = _main.get_node("SaveGame")
	_game.saved.connect(func() -> void: _saves += 1)
	_game.failed.connect(func() -> void: _fails += 1)


func _die() -> void:
	_player.health._set_value(0.0, "CAUSE_SNAKE")
	await _wait(Respawn.PAUSE + 0.3)


## Sai de qualquer lugar que salva e libera o próximo salvamento.
func _leave() -> void:
	await _place(CLEARING)
	_game._since_saved = INF


func _place(at: Vector2) -> void:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 40, at.y), Vector3(at.x, -10, at.y), 1)
	if at.distance_to(Vector2(12, -62)) < 8.0:
		ray.from.y = 8.5
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	_player.velocity = Vector3.ZERO
	_player.global_position = (hit.position as Vector3) + Vector3.UP * 0.05
	(_player.get_node("Body") as Node3D).rotation = Vector3(0, PI, 0)
	(_player.get_node("CameraRig") as CameraRig).yaw = 0.0
	_player.reset_physics_interpolation()
	await _wait(0.6)


func _flat_distance(to: Vector3) -> float:
	return Vector2(_player.global_position.x - to.x, _player.global_position.z - to.z).length()


func _signed(text: String) -> String:
	return text.sha256_text() + "\n" + text


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _files() -> PackedStringArray:
	return DirAccess.get_files_at(FOLDER)


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in _files():
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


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


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _check(ok: bool, text: String) -> void:
	print(("ok     " if ok else "FALHA  ") + text)
	_failures += 0 if ok else 1
