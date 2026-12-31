extends SceneTree
## Joga na área de teste com comandos simulados e mede o resultado.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_player.gd

const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"crouch", &"crawl"]

var _failures := 0
var _player: Player
var _denied := 0
var _jumped := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main := (load("res://scenes/world/test_level.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	_player = main.get_node("Player")
	_player.jump_denied.connect(func() -> void: _denied += 1)
	_player.jumped.connect(func() -> void: _jumped += 1)

	_test_arms()
	await _test_speeds()
	await _test_jump()
	await _test_denied_jump(main.get_node("Hud"))
	await _test_steps()
	await _test_tree()
	await _test_slopes()
	await _test_camera()

	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	for sound: AudioStreamPlayer3D in _player.find_children("*", "AudioStreamPlayer3D"):
		sound.stop()
	OS.delay_msec(100)
	await process_frame
	main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


## Mede a dobra dos cotovelos ao longo de cada passada.
func _test_arms() -> void:
	var walk := _elbow_range("walk")
	var run := _elbow_range("run")
	_check(walk.y - walk.x > 15.0 and walk.y < 45.0, "andando, o cotovelo abre e fecha (%d° a %d°)" % [walk.x, walk.y])
	_check(run.y - run.x > 15.0 and run.x > 60.0, "correndo, o cotovelo fica dobrado (%d° a %d°)" % [run.x, run.y])


func _elbow_range(animation: String) -> Vector2:
	var skeleton: Skeleton3D = _player.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = _player.get_node("Body/Model").find_child("AnimationPlayer")
	var point := func(bone: String) -> Vector3: return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	var limits := Vector2(180.0, 0.0)
	player.play(animation)
	for i in 24:
		player.seek(player.current_animation_length * i / 24.0, true)
		var upper: Vector3 = point.call("LeftLowerArm") - point.call("LeftUpperArm")
		var lower: Vector3 = point.call("LeftHand") - point.call("LeftLowerArm")
		var bend := rad_to_deg(upper.angle_to(lower))
		limits = Vector2(minf(limits.x, bend), maxf(limits.y, bend))
	return limits


func _test_speeds() -> void:
	await _place(Vector3(0, 0, 40))
	Input.action_press("move_forward")
	await _wait(1.5)
	_check_near(_speed(), _player.config.walk_speed, 0.05, "anda na velocidade definida")
	_check(_animation() == "walk", "usa a animação de andar")
	Input.action_press("run")
	await _wait(1.5)
	_check_near(_speed(), _player.config.run_speed, 0.05, "corre na velocidade definida")
	_check(_animation() == "run", "usa a animação de correr")
	_check(_player.stamina.value < 100.0, "a corrida gasta stamina")
	# Encurta a corrida: com fôlego cheio, ela sairia da área de teste.
	_player.stamina._set_value(30.0)
	await _wait(6.0)
	_check_near(_speed(), _player.config.walk_speed, 0.05, "sem fôlego, volta a andar")
	_release()
	await _wait(0.6)
	_check(_speed() < 0.01, "para ao soltar o comando")
	_check(_animation() == "idle_tired", "parado e cansado, muda a postura")
	_check(_player.get_node("Body/Breath").playing, "cansado, respira ofegante")
	await _wait(6.0)
	_check(_animation() == "idle", "recuperado, volta à postura normal")
	# O áudio corre em tempo real, mesmo com a simulação acelerada.
	var breath: AudioStreamPlayer3D = _player.get_node("Body/Breath")
	var limit := Time.get_ticks_msec() + 3000
	while breath.playing and Time.get_ticks_msec() < limit:
		await process_frame
	_check(not breath.playing, "recuperado, para de ofegar")


func _test_jump() -> void:
	await _place(Vector3(0, 0, 40))
	_jumped = 0
	var top := 0.0
	var tuck_standing := _foot_to_hips()
	var tuck_highest := tuck_standing
	Input.action_press("jump")
	for i in 60:
		await physics_frame
		top = maxf(top, _player.global_position.y)
		tuck_highest = minf(tuck_highest, _foot_to_hips())
		# Insiste no comando durante o pulo.
		if i % 8 == 4:
			Input.action_release("jump")
		elif i % 8 == 0 and i < 25:
			Input.action_press("jump")
	_release()
	_check_near(top, _player.config.jump_height, 0.06, "pula na altura definida")
	_check(tuck_highest < tuck_standing * 0.65, "encolhe as pernas no ar (de %.2f m para %.2f m)" % [tuck_standing, tuck_highest])
	_check(_jumped == 1, "não pula de novo no ar")
	_check(_player.is_on_floor(), "volta ao chão")


func _test_denied_jump(hud: Hud) -> void:
	await _place(Vector3(0, 0, 40))
	_player.stamina._set_value(10.0)
	_denied = 0
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	await process_frame
	_check(_denied == 1, "sem força, o pulo é negado")
	_check(_player.global_position.y < 0.05 and _player.stamina.value >= 10.0, "não sai do chão nem gasta stamina")
	_check((hud.get_node("%Warning") as Label).modulate.a > 0.9, "mostra o aviso na tela")
	_check(_player.get_node("Body/DeniedSound").playing, "toca o som de esforço")
	_check(_animation() == "jump_denied", "mostra a tentativa no corpo")
	_release()
	await _wait(3.0)
	_check((hud.get_node("%Warning") as Label).modulate.a < 0.1, "o aviso desaparece")


func _test_steps() -> void:
	for step: Array in [[-3.0, 0.1], [-5.0, 0.2], [-7.0, 0.3]]:
		await _place(Vector3(step[0], 0, 2.5))
		Input.action_press("move_forward")
		var highest := 0.0
		for i in 260:
			await physics_frame
			highest = maxf(highest, _player.global_position.y)
		_release()
		_check(_player.global_position.z < -1.0 and highest > step[1] - 0.02, "atravessa um degrau de %d cm" % roundi(step[1] * 100))
	await _place(Vector3(-9, 0, 2.5))
	Input.action_press("move_forward")
	await _wait(3.0)
	_release()
	_check(_player.global_position.z > 1.0, "um bloco de 45 cm barra a caminhada")
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _wait(1.2)
	_release()
	_check(_player.global_position.y > 0.4, "o mesmo bloco é vencido com um pulo")
	await _place(Vector3(3, 0, 0.5))
	Input.action_press("move_forward")
	await _wait(3.2)
	_release()
	_check(_player.global_position.y > 1.0, "sobe a escada")
	await _place(Vector3(-0.4, 0, -2.5))
	Input.action_press("move_forward")
	await _wait(3.5)
	_release()
	_check(_player.global_position.z < -6.2, "passa pelas raízes")


## Anda contra a árvore grande: o tronco barra e as raízes não viram escada.
func _test_tree() -> void:
	await _place(Vector3(-0.5, 0, -9.5))
	Input.action_press("move_forward")
	await _wait(3.0)
	_release()
	var place := _player.global_position
	_check(place.z < -10.5 and place.z > -13.0 and place.y < 0.35, "o tronco da árvore grande barra a caminhada (z = %.2f, altura %.2f m)" % [place.z, place.y])


func _test_slopes() -> void:
	await _place(Vector3(9, 0, 0.6))
	Input.action_press("move_forward")
	await _wait(2.0)
	_check(_player.global_position.y > 0.4, "sobe uma rampa de 30°")
	_check(_speed() < _player.config.walk_speed * 0.8, "a subida reduz a velocidade")
	# Cada degrau aceito desloca o corpo de repente; na rampa não há nenhum.
	var hops := 0
	await _place(Vector3(9, 0, 0.6))
	Input.action_press("move_forward")
	for i in 90:
		var before: float = _player.get_node("Body")._step_offset
		await physics_frame
		hops += int(_player.get_node("Body")._step_offset < before - 0.005)
	_check(hops == 0, "e é contínua, sem saltinhos (%d)" % hops)
	_release()
	await _place(Vector3(12, 0, 0.6))
	Input.action_press("move_forward")
	await _wait(3.0)
	_release()
	_check(_player.global_position.y < 0.5, "não sobe uma rampa de 55°")


func _test_camera() -> void:
	var rig: CameraRig = _player.get_node("CameraRig")
	var camera: Camera3D = rig.get_node("Pitch/Arm/Camera")
	var space := _player.get_world_3d().direct_space_state
	var bad := 0
	var shortened := false
	# Ao lado das paredes, no canto, no corredor e junto a um tronco.
	for place: Vector3 in [Vector3(-9.5, 0, 5), Vector3(-9.5, 0, 7.5), Vector3(-8.0, 0, 6), Vector3(-3, 0, -8.35), Vector3(-0.5, 0, -11.0), Vector3(0, 0, 40)]:
		await _place(place)
		for turn in 12:
			for tilt: float in [-60.0, -10.0, 45.0]:
				rig.yaw = turn * TAU / 12.0
				rig.pitch = deg_to_rad(tilt)
				for i in 4:
					await physics_frame
				await process_frame
				var point := PhysicsPointQueryParameters3D.new()
				point.position = camera.global_position
				point.collision_mask = 1
				var ray := PhysicsRayQueryParameters3D.create(rig.global_position, camera.global_position, 1)
				if camera.global_position.y < 0.05 or space.intersect_point(point) or space.intersect_ray(ray):
					bad += 1
				if camera.global_position.distance_to(rig.global_position) < 2.0:
					shortened = true
	_check(bad == 0, "a câmera não atravessa paredes nem o chão (216 posições, %d falhas)" % bad)
	_check(shortened, "a câmera se aproxima quando há obstáculo")


## Distância vertical média entre o quadril e os pés.
func _foot_to_hips() -> float:
	var skeleton: Skeleton3D = _player.find_children("*", "Skeleton3D", true, false)[0]
	var height := func(bone: String) -> float: return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin.y
	return height.call("Hips") - (height.call("LeftFoot") + height.call("RightFoot")) / 2.0


func _place(position: Vector3) -> void:
	_release()
	_player.global_position = position + Vector3.UP * 0.01
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_player.stamina._set_value(100.0)
	var rig: CameraRig = _player.get_node("CameraRig")
	rig.yaw = 0.0
	rig.pitch = 0.0
	rig.global_position = position + Vector3.UP * rig.config.height
	await _wait(1.0)


func _release() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await physics_frame


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _animation() -> String:
	return (_player.get_node("Body/Model").find_child("AnimationPlayer") as AnimationPlayer).current_animation


func _check_near(value: float, expected: float, tolerance: float, description: String) -> void:
	_check(absf(value - expected) <= tolerance, "%s (%.2f)" % [description, value])


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
