extends SceneTree
## Mede o desempenho da primeira área em pontos fixos.
## Confira o tamanho impresso: o sistema reduz janelas maiores que a tela.
## Uso: godot --path . --resolution 1280x720 --script res://tools/benchmark.gd -- 3 noite chuva
##
## O número no fim é a quantidade de rodadas (1, se omitido). Depois dele vêm,
## se quiser, a hora ("manha", "dia", "tarde" ou "noite") e "chuva". A hora e o tempo
## ficam parados durante a medida. Rode com o
## notebook na tomada e sem outros programas pesados. Uma rodada leva cerca
## de 80 segundos. Sai com código 1 se algum ponto ficar abaixo da meta.

## Meta do 1% de quadros mais lento, em FPS, com reserva para clima e fauna.
const TARGET := 35.0
const SECONDS := 10.0
## Fôlego cheio dura cerca de 17 s de corrida.
const RUN_SECONDS := 8.0
const WARM_UP := 1.0
## Nome, posição (x, z), giro e inclinação da câmera, em graus.
const SPOTS: Array[Array] = [
	["Igarapé", Vector2(-20, 26), -60.0, -14.0],
	["Mata alta", Vector2(30, -20), 40.0, -4.0],
	["Açaizal", Vector2(22, 0), 120.0, -4.0],
	["Abrigo", Vector2(10, -50), 0.0, 4.0],
	["Mirante", Vector2(-54, 0), -30.0, -6.0],
	["Clareira", Vector2(-42, 46), 164.0, -10.0],
]
const RUN_START := Vector2(-9, 21)
const RUN_YAW := -60.0

## "manha" é o momento mais caro: sombras completas com o sol mais baixo.
const HOURS := {"manha": 9.1, "dia": 12.0, "tarde": 17.3, "noite": 0.0}

var _player: Player
var _rig: CameraRig
var _passed := true


func _initialize() -> void:
	_run()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("O benchmark precisa de janela: rode sem --headless.")
		quit(1)
		return
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_player = main.get_node("Player")
	_rig = _player.get_node("CameraRig")

	var arguments := OS.get_cmdline_user_args()
	var rounds := maxi(1, int(arguments[0])) if arguments.size() > 0 else 1
	var label := _freeze_weather(main, arguments)
	print("%s, %s, Godot %s" % [RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), Engine.get_version_info().string])
	for index in rounds:
		print("Rodada %d, %s: média / 1%% mais lento, em FPS" % [index + 1, label])
		for spot in SPOTS:
			await _go(spot[1], spot[2], spot[3])
			await _measure(spot[0], SECONDS)
		await _go(RUN_START, RUN_YAW, -6.0)
		Input.action_press("move_forward")
		Input.action_press("run")
		await _measure("Correndo", RUN_SECONDS)
		Input.action_release("move_forward")
		Input.action_release("run")
	print("Resultado: %s (meta: %.0f FPS no 1%% mais lento)" % ["APROVADO" if _passed else "ABAIXO DA META", TARGET])
	# Dá tempo de o áudio soltar os sons antes de fechar.
	OS.delay_msec(100)
	main.free()
	await process_frame
	quit(0 if _passed else 1)


## Para o relógio e o tempo nas condições pedidas.
func _freeze_weather(main: Node, arguments: PackedStringArray) -> String:
	var clock: DayCycle = main.get_node("DayCycle")
	var weather: Weather = main.get_node("Weather")
	var hour := "dia"
	for name: String in HOURS:
		if name in arguments:
			hour = name
	var rain := 1.0 if "chuva" in arguments else 0.0
	clock.set_physics_process(false)
	weather.set_physics_process(false)
	clock.set_hour(HOURS[hour])
	weather.clouds = rain
	weather.rain = rain
	weather.wetness = rain
	(main.get_node("Atmosphere") as Atmosphere).refresh()
	return hour + (" com chuva" if rain > 0.0 else "")


func _go(place: Vector2, yaw: float, pitch: float) -> void:
	var from := Vector3(place.x, 60.0, place.y)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 90.0, 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	_player.global_position = hit.position + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_rig.yaw = deg_to_rad(yaw)
	_rig.pitch = deg_to_rad(pitch)
	await create_timer(WARM_UP).timeout


## O "1% mais lento" é o percentil 99 do tempo de quadro, convertido em FPS.
func _measure(label: String, seconds: float) -> void:
	var times := PackedInt64Array()
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < seconds * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now - last)
		last = now
	var average := times.size() * 1e6 / (last - start)
	times.sort()
	var low := 1e6 / times[int(times.size() * 0.99)]
	_passed = _passed and low >= TARGET
	print("  %-10s %3.0f / %3.0f" % [label, average, low])
