extends SceneTree
## Testa o relógio, a chuva, a luz e o que eles guardam em um ponto salvo.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_weather.gd

const CLEARING := Vector2(-40, 48)
const SHELTER := Vector2(12, -65)

var _failures := 0
var _main: Node
var _player: Player
var _clock: DayCycle
var _weather: Weather
var _atmosphere: Atmosphere
var _rain: Rain


func _initialize() -> void:
	_run()


func _run() -> void:
	_test_clock()
	_test_weather()
	await _open()
	await _test_scene()
	_test_dial()
	_test_light()
	await _test_rain()
	await _test_warnings_heard()
	await _test_save()
	await _test_fresh_start()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	_main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


func _test_clock() -> void:
	var clock := DayCycle.new()
	clock.config = load("res://resources/weather/day.tres")
	clock.elapsed = 0.0
	_check(is_equal_approx(clock.hour(), 6.0) and clock.day() == 1 and not clock.is_night(), "o tempo começa no nascer do sol do dia 1")
	var changes: Array[bool] = []
	clock.night_changed.connect(func(is_night: bool) -> void: changes.append(is_night))
	clock.advance(16.0 * 60.0)
	_check(is_equal_approx(clock.hour(), 12.0), "16 minutos depois, é meio-dia")
	clock.advance(16.0 * 60.0)
	_check(is_equal_approx(clock.hour(), 18.0) and clock.is_night() and changes == [true], "aos 32 minutos, anoitece, com um só aviso")
	clock.advance(8.0 * 60.0)
	_check(is_zero_approx(clock.hour()) or is_equal_approx(clock.hour(), 24.0), "a meia-noite fica no meio da noite")
	clock.advance(8.0 * 60.0)
	_check(is_equal_approx(clock.hour(), 6.0) and clock.day() == 2 and changes == [true, false], "aos 48 minutos, amanhece o dia 2")
	for hour: float in [0.0, 3.5, 5.99, 6.0, 12.0, 17.99, 18.0, 23.5]:
		clock.set_hour(hour)
		_check(absf(clock.hour() - hour) < 0.001 and clock.day() == 2, "ir para as %.2f h funciona" % hour)
	clock.set_hour(9.0)
	_check(is_equal_approx(clock.part(), 0.25), "às 9 h, passou um quarto do dia")
	clock.set_hour(0.0)
	_check(is_equal_approx(clock.part(), 0.5), "à meia-noite, metade da noite")
	clock.free()


## Vinte vidas de jogo longas: nenhuma chuva pode fugir dos limites.
func _test_weather() -> void:
	var shortest := {}
	var longest := {}
	var smooth := true
	var count := 0
	for number in 20:
		var weather := Weather.new()
		weather.config = load("res://resources/weather/weather.tres")
		weather._ready()
		weather._random.seed = number
		var length := 0.0
		var state := weather.state
		var is_first := true
		for second in 6 * 3600:
			var before := weather.rain
			weather.advance(1.0)
			smooth = smooth and absf(weather.rain - before) < 0.1
			length += 1.0
			if weather.state != state:
				if not is_first:
					shortest[state] = minf(shortest.get(state, INF), length)
					longest[state] = maxf(longest.get(state, 0.0), length)
					count += 1
				is_first = false
				state = weather.state
				length = 0.0
		weather.free()
	var limits := {Weather.State.CLEAR: [15, 28], Weather.State.WARNING: [1, 2], Weather.State.RAINING: [3, 8]}
	for state: int in limits:
		var least: float = shortest[state] / 60.0
		var most: float = longest[state] / 60.0
		_check(least >= limits[state][0] - 0.05 and most <= limits[state][1] + 0.05, "%s dura de %.1f a %.1f min" % [Weather.State.find_key(state), least, most])
	_check(count > 500 and smooth, "%d mudanças sorteadas, sempre graduais" % count)


func _test_scene() -> void:
	_check(_weather.is_raining() and _clock.hour() > 7.9 and _clock.hour() < 8.2, "o jogo começa às 8 h, sob a chuva fraca do acidente")
	_check(_weather.rain < 0.5, "ela é fraca (%.2f)" % _weather.rain)
	_weather.advance(_weather.config.opening_seconds)
	_weather.advance(60.0)
	_check(not _weather.is_raining() and _weather.time_left > 13.0 * 60.0, "e logo para, por um bom tempo")
	_check(_weather.wetness > 0.5, "o chão continua molhado")
	_weather.advance(_weather.config.dry_seconds)
	_check(is_zero_approx(_weather.wetness), "e seca depois")
	for key: String in ["NOTICE_RAIN_COMING", "NOTICE_NIGHT", "NOTICE_MORNING"]:
		_check(tr(key) != key, "%s tem tradução" % key)
	var warning: Label = _main.get_node("Hud/%Warning")
	_weather.advance(_weather.time_left)
	_check(warning.text == "NOTICE_RAIN_COMING" and not _weather.is_raining(), "o aviso vem antes da chuva")
	_check(_weather.time_left >= 59.0, "com pelo menos um minuto de folga")
	_check((_rain.get_node("Thunder") as AudioStreamPlayer).playing, "um trovão distante também avisa")
	_clock.set_hour(17.99)
	_clock.advance(5.0)
	_check(warning.text == "NOTICE_NIGHT", "o anoitecer é avisado")
	await _wait(0.1)
	paused = true
	var before := _clock.elapsed
	await _wait(0.5)
	_check(is_equal_approx(_clock.elapsed, before), "com o jogo pausado, o tempo para")
	paused = false


## O sol, e depois a lua, cruzam o arco da esquerda para a direita.
func _test_dial() -> void:
	var dial: DayDial = _main.get_node("Hud/%DayDial")
	var middle := dial.size.x / 2.0
	_check(dial.visible and dial.mouse_filter == Control.MOUSE_FILTER_IGNORE, "o relógio aparece e não prende o mouse")
	for start: float in [6.0, 18.0]:
		var places: Array[Vector2] = []
		for hours: float in [0.1, 6.0, 11.9]:
			_clock.set_hour(fposmod(start + hours, 24.0))
			places.append(dial.disc_place())
		_check(places[0].x < middle and absf(places[1].x - middle) < 0.5 and places[2].x > middle and places[1].y < places[0].y and places[1].y < places[2].y, "%s nasce à esquerda, sobe e desce à direita" % ("o sol" if start == 6.0 else "a lua"))
	_clock.set_hour(14.0)
	var day_color := dial.disc_color()
	_clock.set_hour(17.5)
	_check(day_color == dial.sun_color and dial.disc_color().g < day_color.g - 0.2, "perto da noite, o sol fica laranja")
	_clock.set_hour(20.0)
	_check(dial.disc_color() == dial.moon_color, "à noite, é a lua")
	var hud := load("res://scenes/ui/hud.tscn").instantiate() as Hud
	_check(hud.clock == null, "o HUD sozinho não tem relógio")
	hud.free()


func _test_light() -> void:
	var sun: DirectionalLight3D = _main.get_node("Sun")
	var environment: Environment = (_main.get_node("WorldEnvironment") as WorldEnvironment).environment
	_calm()
	_set_hour(12.0)
	var noon := sun.light_energy
	_check(is_equal_approx(noon, 1.0) and is_equal_approx(environment.fog_density, 0.01), "ao meio-dia limpo, a luz é a de antes")
	_set_hour(0.0)
	_check(sun.light_energy < noon * 0.6 and sun.light_energy > 0.2, "à meia-noite, há luar")
	_check(environment.ambient_light_energy > 0.4 and environment.ambient_light_sky_contribution < 0.05, "e luz bastante para andar")
	# Um dia inteiro, minuto a minuto: nada pode saltar.
	var largest := 0.0
	var turn := 0.0
	var lowest := 90.0
	_set_hour(0.0)
	var last := sun.light_energy
	var last_basis := sun.basis
	for step in 1440:
		_set_hour(fposmod((step + 1) / 60.0, 24.0))
		largest = maxf(largest, absf(sun.light_energy - last))
		if sun.light_energy > 0.03:
			turn = maxf(turn, sun.basis.z.angle_to(last_basis.z))
		lowest = minf(lowest, rad_to_deg(asin(sun.basis.z.y)))
		last = sun.light_energy
		last_basis = sun.basis
	_check(largest < 0.03, "a força da luz muda aos poucos (%.3f por minuto do jogo)" % largest)
	_check(rad_to_deg(turn) < 2.0, "a troca entre sol e lua não aparece (%.1f grau)" % rad_to_deg(turn))
	_check(lowest > 9.0, "a luz nunca fica rente ao chão (%.0f graus)" % lowest)
	_set_hour(12.0)
	_check(_atmosphere._shadow_size == 2048, "ao meio-dia, as sombras são nítidas")
	_set_hour(17.3)
	_check(_atmosphere._shadow_size == 1024, "com o sol baixo, são mais leves para a placa")
	_set_hour(12.0)
	_weather.clouds = 1.0
	_weather.rain = 1.0
	_atmosphere.refresh()
	_check(sun.light_energy < 0.2 and environment.fog_density > 0.02, "na chuva, o sol some e a névoa fecha")


func _test_rain() -> void:
	var drops: GPUParticles3D = _rain.get_node("Drops")
	var sound: AudioStreamPlayer = _rain.get_node("RainSound")
	var insects: AudioStreamPlayer = _rain.get_node("NightSound")
	_storm()
	await _place(CLEARING)
	await _wait(1.0)
	_check(drops.emitting and sound.playing, "na chuva, há gotas e som")
	_check(not _rain.is_covered(_player.global_position), "na clareira, ele está a céu aberto")
	var outside := sound.volume_db
	await _place(SHELTER)
	await _wait(1.0)
	_check(_rain.is_covered(_player.global_position), "no abrigo, há um teto")
	_check(sound.volume_db < outside - 6.0, "e a chuva soa mais longe (%.0f dB)" % (sound.volume_db - outside))
	var dry: GPUParticlesCollisionBox3D = _main.get_node("FirstArea/CrashSite/RockShelter/Dry")
	var inside := dry.to_local(_player.global_position + Vector3.UP * 3.4).abs()
	_check(inside.x < dry.size.x / 2.0 and inside.z < dry.size.z / 2.0, "a caixa que barra as gotas cobre quem está dentro")
	_calm()
	_set_hour(0.0)
	await _wait(0.2)
	_check(not drops.emitting and not sound.playing and insects.playing, "sem chuva, à noite, ouvem-se os insetos")
	_set_hour(12.0)
	await _wait(0.2)
	_check(not insects.playing, "de dia, não")


## A chuva abafa o ambiente, mas não pode esconder um bote. Compara o que
## chega à câmera: nível da gravação, volume e perda com a distância.
func _test_warnings_heard() -> void:
	_storm()
	await _place(CLEARING)
	await _wait(1.0)
	var camera := root.get_camera_3d()
	var behind := camera.global_position.distance_to(_player.global_position)
	var noise := 0.0
	for sound: AudioStreamPlayer in [_rain.get_node("RainSound"), _rain.get_node("WindSound")]:
		noise += db_to_linear(2.0 * (_loudness(sound.stream) + sound.volume_db))
	var storm := linear_to_db(noise) / 2.0
	for path: String in ["Lancehead1/Rattle", "Goliath1/Hiss"]:
		var warning: AudioStreamPlayer3D = _main.get_node("FirstArea/Fauna/" + path)
		var animal: Animal = warning.owner
		var away := animal.config.notice_distance + behind
		var gain := minf(warning.volume_db + linear_to_db(warning.unit_size / away), warning.max_db)
		var level := _loudness(warning.stream) + gain + linear_to_db(1.0 - away / warning.max_distance)
		_check(level > storm + 5.0, "%s, a %.1f m da câmera, soa acima da tempestade (%.1f contra %.1f dB)" % [path, away, level, storm])


## Nível médio de uma gravação de 16 bits, em decibéis. Lê o arquivo
## original: a versão importada é comprimida.
func _loudness(stream: AudioStream) -> float:
	var bytes := FileAccess.get_file_as_bytes(stream.resource_path)
	var total := 0.0
	var count := 0
	for at in range(44, bytes.size() - 1, 16):
		total += (bytes.decode_s16(at) / 32768.0) ** 2
		count += 1
	return linear_to_db(sqrt(total / count))


func _test_save() -> void:
	var game: SaveGame = _main.get_node("SaveGame")
	_storm()
	_weather.time_left = 100.0
	_set_hour(21.0)
	var day := _clock.day()
	game.save("Teste")
	_clock.advance(3000.0)
	_calm()
	_player.health._set_value(0.0, "CAUSE_SNAKE")
	await _wait(Respawn.PAUSE + 0.2)
	_check(absf(_clock.hour() - 21.0) < 0.1 and _clock.day() == day, "a morte volta à hora do ponto (%.2f h)" % _clock.hour())
	_check(_weather.is_raining() and _weather.time_left < 101.0 and _weather.time_left > 98.0, "e à mesma chuva")
	var sun: DirectionalLight3D = _main.get_node("Sun")
	_check(sun.light_energy < 0.6, "a luz acompanha na hora")

	var state: Dictionary = JSON.parse_string(JSON.stringify(game._current))
	_check(game._is_valid(state), "o tempo passa inteiro pelo arquivo")
	for damage: Array in [["clock", -5.0], ["clock", "9"], ["weather", {}], ["weather", null]]:
		var broken := state.duplicate(true)
		broken[damage[0]] = damage[1]
		_check(not game._is_valid(broken), "%s com valor errado é recusado (%s)" % [damage[0], damage[1]])
	# Um ponto gravado pela versão 0.11.0, sem hora nem chuva.
	var old: Dictionary = JSON.parse_string('{"player":{"facing":6.0,"health":100.0,"hunger":44.0,"look":[2.86,-0.17],"position":[12.0,6.634,-62.0],"thirst":65.0},"point":"Shelter","taken":[]}')
	_check(game._is_valid(old), "um ponto salvo da versão anterior continua valendo")
	var hour := _clock.hour()
	game._found = old
	game.resume()
	_check(absf(_clock.hour() - hour) < 0.01 and _player.global_position.z < -60.0, "e abre, mantendo a hora atual")


func _test_fresh_start() -> void:
	_set_hour(0.0)
	_main.free()
	await _open()
	var environment: Environment = (_main.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(environment.ambient_light_sky_contribution > 0.95, "um novo jogo não herda a noite do anterior")


func _open() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	_clock = _main.get_node("DayCycle")
	_weather = _main.get_node("Weather")
	_atmosphere = _main.get_node("Atmosphere")
	_rain = _main.get_node("Rain")
	await _wait(0.5)


func _set_hour(hour: float) -> void:
	_clock.set_hour(hour)
	_atmosphere.refresh()


func _calm() -> void:
	_weather.load_state({"state": 0.0, "time_left": 900.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})


func _storm() -> void:
	_weather.load_state({"state": 2.0, "time_left": 300.0, "strength": 1.0, "clouds": 1.0, "rain": 1.0, "wetness": 1.0})


func _place(at: Vector2) -> void:
	var from := Vector3(at.x, 8.5 if at == SHELTER else 40.0, at.y)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 50.0, 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	_player.velocity = Vector3.ZERO
	_player.global_position = (hit.position as Vector3) + Vector3.UP * 0.05
	_player.reset_physics_interpolation()
	await _wait(0.5)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _check(ok: bool, text: String) -> void:
	print(("ok     " if ok else "FALHA  ") + text)
	_failures += 0 if ok else 1
