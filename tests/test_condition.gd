extends SceneTree
## Testa dor, temperatura, cansaço, reserva e curativos, e simula vários dias
## com as mesmas classes do jogo.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_condition.gd

const SNAKE := preload("res://resources/fauna/lancehead_bite.tres")
const SPIDER := preload("res://resources/fauna/goliath_bite.tres")
const CLEARING := Vector2(-47, 44)
const FOREST := Vector2(30, -20)
const DAY := 48 * 60

var _failures := 0
var _main: Node
var _player: Player
var _body: Condition
var _causes: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await _open("res://scenes/world/test_level.tscn")
	_test_days()
	_test_hunger_order()
	_test_venom()
	_test_pain()
	_test_warmth()
	_test_fatigue()
	_main.free()
	await _open("res://scenes/main/main.tscn")
	_main.get_node("FirstArea/Fauna").free()
	await _test_places()
	await _test_kit()
	await _test_effects()
	await _test_save()
	_main.free()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


## Quatro jeitos de viver, a partir do começo do jogo.
func _test_days() -> void:
	_fresh()
	var died := _live(5 * DAY, 3, true)
	print("       3 frutas por dia: comida %.0f, reserva %.0f, vida %.0f" % [_player.hunger.value, _body.reserve, _player.health.value])
	_check(died < 0 and _body.reserve > 60.0, "com 3 frutas por dia e água, chega bem ao quinto dia")
	_fresh()
	died = _live(5 * DAY, 1, true)
	var fed := lerpf(_body.config.starved_stamina, 1.0, clampf(_body.reserve / _body.config.reserve_felt, 0.0, 1.0))
	print("       1 fruta por dia: reserva %.0f, fôlego pela fome %.0f%%, vida %.0f" % [_body.reserve, fed * 100.0, _player.health.value])
	_check(died < 0 and fed < 0.85, "com 1 fruta por dia, chega ao quinto dia, mas enfraquecido")
	_fresh()
	died = _live(DAY, 3, false)
	print("       sem beber: morre em %.1f min" % (died / 60.0))
	_check(died > 30 * 60 and died < 40 * 60 and _causes == ["CAUSE_THIRST"], "sem água, morre entre 30 e 40 min")
	_fresh()
	died = _live(8 * DAY, 0, true)
	print("       sem comer: morre no dia %.1f" % (died / float(DAY)))
	_check(died > 2 * DAY and _causes == ["CAUSE_HUNGER"], "sem comida, resiste mais de dois dias")


func _test_hunger_order() -> void:
	_fresh()
	_player.hunger._set_value(0.0)
	_step(1.0)
	_player.health._set_value(50.0, "")
	_step(60.0)
	_check(is_equal_approx(_player.health.value, 50.0) and _body.reserve < 100.0, "sem comida, gasta a reserva; a vida não cai nem se recupera")
	_body.reserve = 0.0
	_step(60.0)
	_check(_player.health.value < 46.0, "sem reserva, a vida cai")
	_check(is_equal_approx(_player.stamina.limit(), 70.0), "e o fôlego máximo é de 70%")
	_player.stamina.refill()
	_check(is_equal_approx(_player.stamina.value, 70.0), "o fôlego não passa desse limite")


func _test_venom() -> void:
	var lost: Array[float] = []
	var time: Array[int] = []
	for resting: bool in [false, true]:
		_fresh()
		_player.health.take(SNAKE, Vector3.ZERO)
		var seconds := 0
		while _player.health.is_poisoned():
			_step(1.0, false, resting)
			seconds += 1
		lost.append(100.0 - _player.health.value)
		time.append(seconds)
	_check(absf(lost[0] - 80.0) < 1.0 and absf(lost[1] - 80.0) < 1.0, "uma picada tira 80, andando ou parado (%.0f e %.0f)" % lost)
	_check(absi(time[0] - 180) < 3 and absi(time[1] - 360) < 3, "parado, o veneno leva o dobro do tempo (%d e %d s)" % time)
	_fresh()
	_player.health.take(SNAKE, Vector3.ZERO)
	_step(60.0)
	_player.health.weaken_venom(0.5)
	_step(119.0)
	_check(absf(_player.health.value - 40.0) < 2.5, "o kit no primeiro minuto poupa 20 de vida (%.0f)" % _player.health.value)


func _test_pain() -> void:
	_fresh()
	_player.health.drain(30.0, "CAUSE_THIRST")
	_check(is_zero_approx(_body.pain), "a sede não causa dor")
	_player.health.take(SPIDER, Vector3.ZERO)
	_check(is_equal_approx(_body.pain, SPIDER.pain) and _body.is_felt(Condition.Kind.PAIN), "a mordida dói")
	_check(_body.speed_factor() < 0.95 and _body.breath_factor() < 0.9, "a dor encurta o passo e o fôlego")
	var pace: Array[float] = []
	for case: Array in [[false, false], [true, false], [true, true]]:
		_body.pain = 60.0
		_body.bandage_left = 999.0 if case[1] else 0.0
		_step(60.0, false, case[0])
		pace.append(60.0 - _body.pain)
	_check(pace[0] < pace[1] and pace[1] < pace[2], "passa mais depressa em repouso, e mais ainda com curativo (%.0f, %.0f e %.0f por min)" % pace)
	_body.bandage_left = 100.0
	_player.health.take(SPIDER, Vector3.ZERO)
	_check(is_zero_approx(_body.bandage_left), "um golpe novo pede outro curativo")


func _test_warmth() -> void:
	for case: Array in [
		["seco à noite", 0.0, 1.0, 0.0, 0],
		["molhado de dia", 1.0, 0.0, 0.0, 0],
		["molhado à noite", 1.0, 1.0, 0.0, -1],
		["sob o sol do meio-dia", 0.0, 0.0, 1.0, 1],
		["na sombra", 0.0, 0.0, 0.0, 0],
	]:
		_fresh()
		_body.rain = case[1]
		_body.night = case[2]
		_body.sun = case[3]
		_step(240.0)
		var state := int(_body.is_felt(Condition.Kind.HEAT)) - int(_body.is_felt(Condition.Kind.COLD))
		_check(state == case[4], "%s: %s" % [case[0], ["frio", "normal", "calor"][case[4] + 1]])
		if state < 0:
			_check(_player.hunger.effort > 1.4, "o frio dá mais fome")
		elif state > 0:
			_check(_player.thirst.effort > 1.3, "o calor dá mais sede")
	_check(is_equal_approx(_player.health.value, 100.0), "nenhum dos dois tira vida")
	var minutes: Array[float] = []
	for covered: bool in [false, true]:
		_fresh()
		_body.wetness = 1.0
		_body.is_covered = covered
		var seconds := 0
		while _body.wetness > 0.0:
			_step(1.0)
			seconds += 1
		minutes.append(seconds / 60.0)
	_check(minutes[1] < minutes[0], "seca mais depressa sob um teto (%.0f contra %.0f min)" % [minutes[1], minutes[0]])


func _test_fatigue() -> void:
	_fresh()
	_step(26.0 * 60.0)
	_check(not _body.is_felt(Condition.Kind.FATIGUE) and is_equal_approx(_body.fatigue(), 0.0), "no fim da primeira tarde, ainda está inteiro")
	_step(2.0 * 60.0)
	_check(_body.is_felt(Condition.Kind.FATIGUE), "ao anoitecer, vem o cansaço")
	_body.awake_minutes = 500.0
	_body.reserve = 0.0
	_check(is_equal_approx(_body.stamina_factor(), 0.6), "exausto e sem reserva, resta 60% do fôlego: vale o pior, não a soma")


## O lugar decide: sol só em terreno aberto, chuva só fora do teto.
func _test_places() -> void:
	var clock: DayCycle = _main.get_node("DayCycle")
	var weather: Weather = _main.get_node("Weather")
	_calm(weather)
	clock.set_hour(12.5)
	await _place(CLEARING)
	_check(_body.sun > 0.9 and is_zero_approx(_body.night), "ao meio-dia, a clareira tem sol forte")
	await _place(FOREST)
	_check(is_zero_approx(_body.sun), "sob as copas, há sombra")
	clock.set_hour(22.0)
	await _wait(0.1)
	_check(_body.night > 0.99, "às 22 h, é noite para o corpo")
	weather.load_state({"state": 2.0, "time_left": 300.0, "strength": 1.0, "clouds": 1.0, "rain": 1.0, "wetness": 1.0})
	await _wait(5.0)
	_check(_body.wetness > 0.05, "a chuva molha a roupa (%.2f em 5 s)" % _body.wetness)
	await _place(Vector2(12, -66), 8.5)
	_check(is_zero_approx(_body.rain) and _body.is_covered, "sob o abrigo, não chove nele")
	_calm(weather)
	clock.set_hour(9.0)


func _test_kit() -> void:
	var bag := _player.inventory
	var item: PickupItem = _main.get_node("FirstArea/Items/FirstAidKit")
	var reached := 0
	for turn in 8:
		var away := Vector2.from_angle(turn * TAU / 8.0) * 1.0
		var spot := Vector2(item.global_position.x, item.global_position.z) + away
		await _place(spot, 4.6, atan2(away.x, away.y))
		reached += int(_player.interactor.target == item)
	_check(reached >= 3, "o kit da cabine está ao alcance por %d de 8 lados" % reached)
	await _place(CLEARING)
	_player.return_to(_player.global_transform)
	bag.clear()
	bag.add(ItemData.by_id("first_aid_kit"))
	bag.add(ItemData.by_id("cloth"))
	var refused := [0]
	_player.not_wounded.connect(func() -> void: refused[0] += 1)
	await _tap(&"use_kit")
	_check(refused[0] == 1 and not _player.is_occupied() and bag.kit().charge == 3, "são, ele não gasta o kit")
	_player.health.take(SNAKE, _player.global_position)
	await _wait(1.0)
	await _tap(&"use_kit")
	await _wait(1.0)
	_check(_player.hand_use.is_busy(), "2 começa a cuidar da picada")
	var body: PlayerBody = _player.get_node("Body")
	var bandage: Bandage = body.find_child("Bandage", true, false)
	var early := bandage.part
	_check(body._held == null, "o kit não aparece na mão")
	_check(bandage.visible and body._left_ik.influence > 0.9 and bandage.global_position.y > _player.global_position.y + 0.9, "o braço esquerdo se ergue para a faixa")
	var at := _player.global_position
	Input.action_press("move_back")
	await _wait(1.0)
	Input.action_release("move_back")
	_check(_player.global_position.distance_to(at) < 0.1, "parado no lugar")
	_check(bandage.part > early, "a faixa cresce (%.2f a %.2f)" % [early, bandage.part])
	var palm := (body._hand.get_node("Palm") as Node3D).global_position
	_check(palm.distance_to(bandage.hand_place(bandage.part)) < 0.06, "a mão direita acompanha a faixa (a %.0f cm)" % (palm.distance_to(bandage.hand_place(bandage.part)) * 100.0))
	_player.health.take(SPIDER, _player.global_position)
	await _wait(0.8)
	_check(bag.kit().charge == 3 and not _player.is_occupied(), "um golpe interrompe, sem gastar")
	_check(not bandage.visible and body._left_ik.influence == 0.0, "a faixa some, e o braço desce")
	var before := _player.health._venom.map(func(dose: Array) -> float: return dose[0])
	await _tap(&"use_kit")
	await _wait(bag.config.treat_time + 0.3)
	_check(bag.kit().charge == 2 and is_equal_approx(_player.health._venom[0][0], before[0] / 2.0), "com veneno, o kit corta metade do que resta")
	_player.health._clear_venom()
	_player.use(bag.find("cloth"))
	await _wait(bag.config.treat_time + 0.3)
	_check(bag.find("cloth") == null and _body.bandage_left > 200.0 and _body.pain < 45.0, "o tecido vira curativo e alivia a dor (%.0f)" % _body.pain)
	_check(_player.wounds._marks[0].w > 0.0 and _player.wounds._marks[0].w < 0.5, "o sangue some, a marca fica")
	_check(bandage.visible and bandage.part == 1.0, "a faixa fica no braço")
	_player.health.take(SPIDER, _player.global_position)
	await _wait(0.2)
	_check(not bandage.visible, "e um golpe novo a desfaz")
	_player.health._clear_venom()
	_body.bandage_left = 200.0
	await _wait(0.8)
	_check(bandage.visible, "ao continuar um jogo salvo com curativo, ela volta")
	_check(not _player.can_treat(bag.kit().data), "com curativo novo, não precisa de outro")
	bag.set_charge(bag.kit(), 1)
	_body.bandage_left = 0.0
	_player.use(bag.kit())
	await _wait(bag.config.treat_time + 0.3)
	_check(bag.kit() == null, "o kit vazio some da bolsa")


func _test_effects() -> void:
	_player.return_to(_player.global_transform)
	var speeds: Array[float] = []
	for pain: float in [0.0, 80.0]:
		await _place(Vector2(-40, 47))
		_body.pain = pain
		Input.action_press("move_forward")
		await _wait(1.0)
		var at := _player.global_position
		await _wait(1.0)
		Input.action_release("move_forward")
		speeds.append(_player.global_position.distance_to(at))
	_check(speeds[1] < speeds[0] * 0.8, "com dor, anda mais devagar (%.2f contra %.2f m/s)" % [speeds[1], speeds[0]])
	var icons := _main.get_node("Hud/Conditions")
	_check((icons.get_node("PainIcon") as Control).visible and not (icons.get_node("ColdIcon") as Control).visible, "a tela mostra só o que incomoda")
	_body.pain = 0.0
	await _wait(0.1)
	_check(not (icons.get_node("PainIcon") as Control).visible, "e o ícone some quando passa")
	# O aviso da dor vem depois do aviso do golpe.
	var warning: Label = _main.get_node("Hud/%Warning")
	_player.health.take(SPIDER, _player.global_position)
	await _wait(1.0)
	_check(warning.text == SPIDER.notice_key, "primeiro, a tela conta a mordida")
	await _wait(2.0)
	_check(warning.text == "NOTICE_PAIN", "depois, que dói e pede cuidado")
	# Curativo de tecido e, ainda com veneno, o kit.
	_player.inventory.clear()
	_player.inventory.add(ItemData.by_id("cloth"))
	_player.inventory.add(ItemData.by_id("first_aid_kit"))
	for case: Array in [["cloth", "NOTICE_BANDAGED"], ["first_aid_kit", "NOTICE_VENOM_WEAKENED"]]:
		_player.use(_player.inventory.find(case[0]))
		await _wait(_player.inventory.config.treat_time + 0.2)
		_check(warning.text == case[1], "%s: a tela diz o que ele fez" % case[0])
	# Os sons do corpo chegam à câmera mais baixos do que o chocalho.
	var fauna := (load("res://scenes/fauna/lancehead.tscn") as PackedScene).instantiate()
	var camera := root.get_camera_3d().global_position
	var signs := _player.get_node("Body/Signs") as Node3D
	var notice: float = (fauna.get("config") as AnimalConfig).notice_distance
	var rattle := _level(fauna.get_node("Rattle"), notice + camera.distance_to(_player.global_position))
	fauna.free()
	for sound: AudioStreamPlayer3D in signs.get_children():
		var level := _level(sound, camera.distance_to(signs.global_position))
		_check(level < rattle - 3.0, "%s fica abaixo do chocalho (%.1f contra %.1f dB)" % [sound.name, level, rattle])


## Nível que chega à câmera: gravação, volume e perda com a distância.
func _level(sound: AudioStreamPlayer3D, away: float) -> float:
	var bytes := FileAccess.get_file_as_bytes(sound.stream.resource_path)
	var total := 0.0
	var count := 0
	for at in range(44, bytes.size() - 1, 16):
		total += (bytes.decode_s16(at) / 32768.0) ** 2
		count += 1
	var gain := minf(sound.volume_db + linear_to_db(sound.unit_size / away), sound.max_db)
	if sound.max_distance > 0.0:
		gain += linear_to_db(1.0 - away / sound.max_distance)
	return linear_to_db(sqrt(total / count)) + gain


func _test_save() -> void:
	var game: SaveGame = _main.get_node("SaveGame")
	await _place(CLEARING)
	_player.return_to(_player.global_transform)
	_player.health.take(SPIDER, _player.global_position + Vector3.RIGHT)
	_player.health._clear_venom()
	_body.wetness = 0.6
	_body.awake_minutes = 60.0
	_body.reserve = 10.0
	await _wait(1.0)
	game.save("Teste")
	var pain := _body.pain
	var marks: Array = _player.wounds.save_state()
	_body.reset()
	_player.health._set_value(0.0, "CAUSE_SNAKE")
	await _wait(1.0)
	var frozen := _body.awake_minutes
	await _wait(1.0)
	_check(is_equal_approx(_body.awake_minutes, frozen), "morto, o corpo para")
	await _wait(Respawn.PAUSE - 1.5)
	_check(absf(_body.pain - pain) < 1.0 and _player.wounds.save_state() == marks and marks[0][3] > 0.0, "morrer não cura: a dor e a marca voltam")
	_check(_body.wetness > 0.5 and _body.awake_minutes > 59.0, "a roupa molhada e o cansaço também")
	_check(absf(_body.reserve - 30.0) < 0.5, "a reserva volta com pelo menos 30 (%.0f)" % _body.reserve)
	_check(absf(_player.stamina.value - _player.stamina.limit()) < 0.1, "e o fôlego, até o limite do corpo")
	# Pelo JSON, como no disco.
	var text := JSON.stringify(game._current)
	_check(game._is_valid(JSON.parse_string(text)), "o ponto sobrevive ao arquivo")
	var old: Dictionary = game._current.duplicate(true)
	old.player.erase("condition")
	old.player.erase("wounds")
	_check(game._is_valid(old), "um ponto antigo continua válido")
	game._current = old
	game.restore()
	_check(is_zero_approx(_body.pain) and is_equal_approx(_body.reserve, 100.0), "e volta com o corpo são")
	var broken: Dictionary = JSON.parse_string(text)
	broken.player.condition.pain = "muita"
	_check(not game._is_valid(broken), "um ponto com lixo é recusado")


func _open(path: String) -> void:
	_main = (load(path) as PackedScene).instantiate()
	root.add_child(_main)
	await physics_frame
	_player = _main.get_node("Player")
	_body = _player.condition
	_player.health.died.connect(func(cause: String) -> void: _causes.append(cause))
	await _wait(0.5)


## Começo do jogo, sem que os nós andem sozinhos.
func _fresh() -> void:
	_causes.clear()
	for node: Node in [_player, _player.health, _player.stamina, _player.thirst, _player.hunger]:
		node.set_physics_process(false)
	_player.health.revive()
	_player.thirst.reset()
	_player.hunger.reset()
	_body.reset()
	for key: String in ["rain", "night", "sun"]:
		_body.set(key, 0.0)
	_body.is_covered = false


## Avança só o corpo, em passos de um segundo.
func _step(seconds: float, running := false, resting := false) -> void:
	for i in int(seconds):
		_player.thirst.advance(1.0)
		_player.hunger.advance(1.0)
		_player.health.advance(1.0)
		_body.advance(1.0, running, resting)


## Vive alguns segundos de jogo. Devolve quando morreu, ou -1.
func _live(seconds: int, fruits: int, drinks: bool) -> int:
	var fruit := ItemData.by_id("tapereba")
	for second in seconds:
		_step(1.0)
		if _player.health.is_dead:
			return second
		if fruits > 0 and second % (DAY / fruits) == DAY / fruits / 2:
			_player.hunger.restore(fruit.nutrition)
			if drinks:
				_player.thirst.restore(fruit.hydration)
		if drinks and _player.thirst.ratio() < 0.5:
			_player.thirst.restore(36.0)
	return -1


func _calm(weather: Weather) -> void:
	weather.load_state({"state": 0.0, "time_left": 900.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})


func _place(at: Vector2, from := 40.0, yaw := 0.0) -> void:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, from, at.y), Vector3(at.x, -10, at.y), 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	_player.velocity = Vector3.ZERO
	_player.global_position = (hit.position as Vector3) + Vector3.UP * 0.05
	(_player.get_node("Body") as Node3D).rotation = Vector3(0, yaw + PI, 0)
	(_player.get_node("CameraRig") as CameraRig).yaw = yaw
	_player.reset_physics_interpolation()
	await _wait(0.6)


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
