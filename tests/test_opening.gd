extends SceneTree
## Testa o prólogo e o despertar de um jogo novo.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_opening.gd

var _failures := 0
var _main: Node
var _player: Player
var _opening: Opening


func _initialize() -> void:
	_run()


func _run() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	_opening = _main.get_node("Opening")
	await _wait(0.3)
	_check(_opening.stage == Opening.Stage.OFF and not paused, "dentro de um teste, a abertura não começa sozinha")
	await _test_prologue()
	await _test_waking()
	await _test_skipping()
	_main.free()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


func _test_prologue() -> void:
	var clock: DayCycle = _main.get_node("DayCycle")
	(_main.get_node("StartPanel") as StartPanel).new_game_started.emit()
	var elapsed := clock.elapsed
	_check(_opening.stage == Opening.Stage.PROLOGUE and paused, "Novo jogo abre o prólogo, com o jogo parado")
	_check(not (_main.get_node("Hud") as CanvasLayer).visible and not (_main.get_node("BagPanel") as CanvasLayer).visible, "sem barras nem itens na tela")
	await _wait(2.0)
	_check(_opening._shown == 0, "o primeiro trecho dá tempo de ler")
	await _key(KEY_SPACE)
	_check(_opening._shown == 1, "uma tecla avança")
	await _wait(60.0)
	var lines := _opening._text.get_children()
	_check(_opening._shown == lines.size() - 1 and lines.all(func(line: Label) -> bool: return line.modulate.a > 0.99), "sozinho, vai até o último trecho")
	_check(_opening.stage == Opening.Stage.PROLOGUE, "e espera quem lê")
	var screen := root.get_visible_rect()
	_check(lines.all(func(line: Label) -> bool: return screen.encloses(line.get_global_rect())), "o texto cabe na tela")
	_check(is_equal_approx(clock.elapsed, elapsed), "o tempo do jogo não passou")


func _test_waking() -> void:
	var at := _player.global_position
	await _key(KEY_SPACE)
	_check(_opening.stage == Opening.Stage.WAKING and not paused, "outra tecla: ele acorda")
	_check(root.get_camera_3d() == _opening._eyes, "primeiro, pelos olhos dele")
	Input.action_press("move_forward")
	await _wait(1.0)
	_check(_player.posture.is_crawling(), "caído no chão")
	await _key(KEY_I)
	_check(not (_main.get_node("BagPanel") as BagPanel).is_open, "nenhuma tecla abre a bolsa")
	await _wait(2.4)
	_check(root.get_camera_3d() != _opening._eyes, "depois, a câmera de sempre")
	var flat := _player.global_position - at
	_check(Vector2(flat.x, flat.z).length() < 0.1, "e ele não anda antes da hora")
	Input.action_release("move_forward")
	await _wait(1.8)
	_check(_opening.stage == Opening.Stage.OFF and not _opening.visible, "em 5 s, acaba")
	_check(not _player.posture.is_low() and not _player.is_browsing, "de pé e no comando")
	_check((_main.get_node("Hud") as CanvasLayer).visible and (_main.get_node("BagPanel") as CanvasLayer).visible, "as barras e os itens voltam")
	_check(is_equal_approx(_player.health.value, 100.0), "sem perder vida")
	at = _player.global_position
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_check(_player.global_position.distance_to(at) > 0.8, "e anda")


func _test_skipping() -> void:
	_opening.play()
	await _wait(0.2)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	root.push_input(event)
	await _wait(0.1)
	_check(_opening.stage == Opening.Stage.WAKING, "Esc pula o texto, não o despertar")
	await _wait(Opening.WAKE_SECONDS)
	_check(_opening.stage == Opening.Stage.OFF and not _player.posture.is_low(), "e termina igual")


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event)
		await _wait(0.05)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


func _check(ok: bool, text: String) -> void:
	print(("ok     " if ok else "FALHA  ") + text)
	_failures += 0 if ok else 1
