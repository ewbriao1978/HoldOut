extends SceneTree
## Testa agachar e rastejar na área de teste, com comandos simulados.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_posture.gd

const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"crouch", &"crawl"]
const FLAT := Vector3(0, 0, 40)
## Entrada das passagens baixas da área de teste (z = 6, 2,4 m de extensão).
const CROUCH_PASSAGE := Vector3(5, 0, 8.6)
const CRAWL_PASSAGE := Vector3(8.5, 0, 9.0)

var _failures := 0
var _player: Player
var _posture: Posture
var _blocked := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main := (load("res://scenes/world/test_level.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	_player = main.get_node("Player")
	_posture = _player.posture
	_posture.blocked.connect(func() -> void: _blocked += 1)

	_test_crawl_technique()
	await _test_crouch()
	await _test_crawl()
	await _test_crouch_passage(main.get_node("Hud"))
	await _test_crawl_passage()
	await _test_walls()
	await _test_legs()
	await _test_terrain()

	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


## Rastejar como gente: apoio nos antebraços e uma perna de cada vez.
func _test_crawl_technique() -> void:
	var skeleton := _skeleton()
	var player: AnimationPlayer = _player.get_node("Body/Model").find_child("AnimationPlayer")
	var point := func(bone: String) -> Vector3: return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	var bend := func(side: String) -> float:
		var thigh: Vector3 = point.call(side + "LowerLeg") - point.call(side + "UpperLeg")
		return rad_to_deg(thigh.angle_to(point.call(side + "Foot") - point.call(side + "LowerLeg")))
	var both := 0.0
	var most := 0.0
	var elbow := 0.0
	var opposite := true
	player.play("crawl")
	for i in 32:
		player.seek(player.current_animation_length * i / 32.0, true)
		var left: float = bend.call("Left")
		var right: float = bend.call("Right")
		both = maxf(both, minf(left, right))
		most = maxf(most, maxf(left, right))
		elbow = maxf(elbow, maxf(point.call("LeftLowerArm").y, point.call("RightLowerArm").y))
		# Com uma perna bem recolhida, o cotovelo do outro lado está à frente.
		var ahead: float = point.call("LeftLowerArm").z - point.call("RightLowerArm").z
		if left > 60.0 and ahead > 0.0 or right > 60.0 and ahead < 0.0:
			opposite = false
	_check(most > 60.0 and both < 45.0, "ao rastejar, só uma perna se recolhe por vez (%d° e no máximo %d° nas duas)" % [most, both])
	_check(elbow < 0.13, "ao rastejar, os cotovelos ficam perto do chão (até %.2f m)" % elbow)
	_check(opposite, "ao rastejar, o cotovelo avança com o joelho oposto")


func _test_crouch() -> void:
	await _place(FLAT)
	await _tap("crouch")
	var dip := await _lowest_during(0.8)
	_check(_posture.kind == Posture.Kind.CROUCHING, "agacha com o comando")
	_check(dip > 0.0, "ao agachar, nenhuma junta entra no chão (menor altura: %.2f m)" % dip)
	_check_near(_camera_height(), 1.0, 0.05, "a câmera desce ao agachar")
	_check(_animation() == "crouch_idle", "usa a pose agachada")
	_check(_top_bone() < _posture.config.crouch_height, "agachado, a cabeça cabe no colisor (%.2f m)" % _top_bone())
	Input.action_press("move_forward")
	Input.action_press("run")
	await _wait(1.5)
	_check_near(_speed(), _posture.config.crouch_speed, 0.05, "agachado, anda devagar e não corre")
	_check(_animation() == "crouch_walk", "usa a animação de andar agachado")
	_release()
	await _wait(0.5)
	_player.stamina._set_value(50.0)
	await _tap("jump")
	_check(_posture.kind == Posture.Kind.STANDING, "o botão de pulo levanta")
	_check(_player.stamina.value >= 50.0 and _player.global_position.y < 0.05, "levantar não gasta stamina nem pula")
	await _wait(1.2)
	_check_near(_camera_height(), 1.55, 0.05, "a câmera sobe ao levantar")


## Mede um ciclo: cada apoio finca no chão, sem deslizar, e depois se ergue.
func _check_grip(label: String) -> void:
	var skeleton := _skeleton()
	var bones: Array[String] = ["LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "LeftToes", "RightToes"]
	var paths: Dictionary[String, PackedVector3Array] = {}
	var animation: AnimationPlayer = _player.get_node("Body/Model").find_child("AnimationPlayer")
	var frames := roundi(animation.current_animation_length / absf(animation.speed_scale) * 60.0)
	for i in frames + 1:
		await physics_frame
		await process_frame
		for bone in bones:
			var point := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
			paths.get_or_add(bone, PackedVector3Array()).append(point)
	var worst := 0.0
	var least := 1.0
	var most := 0.0
	for bone in bones:
		var lowest := INF
		for point in paths[bone]:
			lowest = minf(lowest, point.y)
		var slip := 0.0
		var contact := 0
		for i in range(1, frames + 1):
			if paths[bone][i].y < lowest + 0.012:
				slip += paths[bone][i].distance_to(paths[bone][i - 1])
				contact += 1
		worst = maxf(worst, slip)
		least = minf(least, float(contact) / frames)
		most = maxf(most, float(contact) / frames)
	_check(worst < 0.08, "%s, nenhum apoio desliza no chão (no máximo %.1f cm por ciclo)" % [label, worst * 100.0])
	_check(least > 0.4 and most < 0.8, "%s, cada apoio finca e depois se ergue (no chão de %d%% a %d%% do ciclo)" % [label, least * 100, most * 100])


func _test_crawl() -> void:
	await _place(FLAT)
	await _tap("crawl")
	_check(_posture.is_crawling() and _animation() == "lie_down", "deita com o comando")
	Input.action_press("move_forward")
	await _wait(0.5)
	_check(_speed() < 0.05, "parado, não anda enquanto deita")
	_release()
	await _place(FLAT)
	await _tap("crawl")
	var dip := await _lowest_during(0.9)
	_check(dip > 0.0, "ao deitar, nenhuma junta entra no chão (menor altura: %.2f m)" % dip)
	Input.action_press("move_forward")
	await _wait(1.6)
	_check_near(_speed(), _posture.config.crawl_speed, 0.05, "rasteja na velocidade definida")
	_check(_animation() == "crawl", "usa a animação de rastejar")
	await _check_grip("ao rastejar")
	_check(_top_bone() < 0.6, "deitado, a cabeça fica baixa (%.2f m)" % _top_bone())
	var lowest := 1.0
	for i in 90:
		await physics_frame
		lowest = minf(lowest, _lowest_bone())
	_check(lowest > 0.0, "nenhuma junta entra no chão (menor altura: %.2f m)" % lowest)
	_check_near(_camera_height(), 0.42, 0.05, "a câmera acompanha até o chão")
	_release()
	await _wait(0.5)
	var facing := _body().rotation.y
	Input.action_press("move_back")
	await _wait(1.5)
	await _check_grip("ao recuar")
	_check(_player.velocity.z > 0.4 and absf(angle_difference(facing, _body().rotation.y)) < 0.1, "recua sem se virar")
	_release()
	_player.stamina._set_value(40.0)
	await _wait(2.0)
	var before := _player.stamina.value
	await _wait(1.0)
	_check_near(_player.stamina.value - before, 7.5, 0.5, "rastejando, recupera a metade da stamina por segundo")
	await _tap("crawl")
	_check(_posture.kind == Posture.Kind.STANDING and _animation() == "get_up", "levanta com o mesmo comando")
	dip = await _lowest_during(0.9)
	_check(dip > 0.0, "ao levantar, nenhuma junta entra no chão (menor altura: %.2f m)" % dip)
	await _wait(0.6)
	_check(_animation() == "idle", "termina em pé")


func _test_crouch_passage(hud: Hud) -> void:
	await _place(CROUCH_PASSAGE)
	Input.action_press("move_forward")
	await _wait(2.5)
	_check(_player.global_position.z > 7.2, "em pé, não entra na passagem de 1,30 m")
	_release()
	await _tap("crouch")
	Input.action_press("move_forward")
	await _wait(2.0)
	_release()
	await _wait(0.4)
	_check(absf(_player.global_position.z - 6.0) < 1.0, "agachado, entra nela (z = %.2f)" % _player.global_position.z)
	_blocked = 0
	await _tap("jump")
	await process_frame
	var warning: Label = hud.get_node("%Warning")
	_check(_blocked == 1 and _posture.kind == Posture.Kind.CROUCHING, "não se levanta contra o teto")
	_check(warning.modulate.a > 0.9 and warning.text == "WARNING_NO_ROOM", "avisa que falta espaço")
	await _tap("crouch")
	_check(_posture.kind == Posture.Kind.CROUCHING, "o comando de agachar também respeita o teto")
	await _tap("crawl")
	await _wait(1.2)
	await _tap("crawl")
	_check(_posture.kind == Posture.Kind.CROUCHING, "deitado sob o teto, ergue-se só até agachar")
	await _wait(1.2)
	Input.action_press("move_forward")
	await _wait(3.0)
	_release()
	await _tap("jump")
	_check(_player.global_position.z < 4.6 and _posture.kind == Posture.Kind.STANDING, "do outro lado, volta a ficar em pé")


func _test_crawl_passage() -> void:
	await _place(CRAWL_PASSAGE)
	await _tap("crouch")
	Input.action_press("move_forward")
	await _wait(3.0)
	_release()
	_check(_player.global_position.z > 7.2, "agachado, não entra na passagem de 70 cm")
	await _place(CRAWL_PASSAGE)
	await _tap("crawl")
	await _wait(1.0)
	Input.action_press("move_forward")
	await _wait(5.5)
	_release()
	await _wait(0.3)
	_check(absf(_player.global_position.z - 6.0) < 0.9, "rastejando, entra nela (z = %.2f)" % _player.global_position.z)
	_blocked = 0
	for action: StringName in [&"jump", &"crouch", &"crawl"]:
		await _tap(action)
		await _wait(0.1)
	_check(_blocked == 3 and _posture.is_crawling(), "lá dentro, nenhum comando o levanta")
	var bad := 0
	var camera: Camera3D = _player.get_node("CameraRig/Pitch/Arm/Camera")
	var rig: CameraRig = _player.get_node("CameraRig")
	for turn in 12:
		rig.yaw = turn * TAU / 12.0
		await _wait(0.1)
		await process_frame
		var point := PhysicsPointQueryParameters3D.new()
		point.position = camera.global_position
		point.collision_mask = 1
		if camera.global_position.y < 0.05 or _space().intersect_point(point):
			bad += 1
	_check(bad == 0, "lá dentro, a câmera não atravessa a pedra")
	rig.yaw = 0.0
	Input.action_press("move_back")
	await _wait(5.5)
	_release()
	_check(_player.global_position.z > 7.6, "sai de ré (z = %.2f)" % _player.global_position.z)
	Input.action_press("move_forward")
	await _wait(12.0)
	_release()
	_check(_player.global_position.z < 4.6, "atravessa até o outro lado")


func _test_walls() -> void:
	# De frente para a parede do fundo, a 30 cm: não há onde pôr a cabeça.
	await _place(Vector3(-5, 0, 7.4))
	_body().rotation.y = 0.0
	_blocked = 0
	await _tap("crawl")
	_check(_blocked == 1 and _posture.kind == Posture.Kind.STANDING, "não deita com a cabeça dentro da parede")
	# Deitado ao lado da parede, tenta girar e avançar contra ela.
	await _place(Vector3(-5, 0, 7.4))
	_body().rotation.y = PI / 2.0
	await _tap("crawl")
	await _wait(1.0)
	Input.action_press("move_back")
	await _wait(3.0)
	_release()
	var head := _player.global_position + _body().basis * Vector3(0, 0.38, 0.52)
	_check(_posture.is_crawling() and head.z < 7.85 - 0.15, "ao girar, a cabeça não atravessa a parede (z = %.2f)" % head.z)


## As pernas não têm colisor: quem deita, recua ou gira verifica o espaço.
func _test_legs() -> void:
	const FACE := 7.85
	# De costas para a parede, as pernas não cabem.
	await _place(Vector3(-5, 0, FACE - 0.9))
	_blocked = 0
	await _tap("crawl")
	_check(_blocked == 1 and _posture.kind == Posture.Kind.STANDING, "não deita com as pernas dentro da parede")
	# Com espaço, deita e recua até quase encostar.
	await _place(Vector3(-5, 0, FACE - 2.0))
	await _tap("crawl")
	await _wait(1.0)
	var start := _player.global_position.z
	Input.action_press("move_back")
	var deepest := await _feet_during(4.0)
	_release()
	_check(_player.global_position.z > start + 0.5 and deepest < FACE, "ao recuar, os pés param antes da parede (a %.0f cm)" % ((FACE - deepest) * 100.0))
	# Deitado ao longo da parede, vira-se para longe dela.
	for side: float in [-1.0, 1.0]:
		await _place(Vector3(-5 - side, 0, FACE - 0.35))
		_body().rotation.y = side * PI / 2.0
		await _tap("crawl")
		await _wait(1.0)
		Input.action_press("move_forward")
		deepest = await _feet_during(6.0)
		_release()
		var turned := _body().forward().dot(Vector3.FORWARD)
		_check(turned > 0.95 and deepest < FACE, "ao sair de perto da parede, gira sem atravessá-la com os pés (a %.0f cm)" % ((FACE - deepest) * 100.0))


## Maior z alcançado pelos pés durante um tempo.
func _feet_during(seconds: float) -> float:
	var skeleton := _skeleton()
	var deepest := -INF
	for i in roundi(seconds * 60.0):
		await physics_frame
		for bone: String in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
			deepest = maxf(deepest, (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin.z)
	return deepest


func _test_terrain() -> void:
	await _place(Vector3(-3, 0, 2.5))
	await _tap("crawl")
	await _wait(1.0)
	Input.action_press("move_forward")
	await _wait(6.0)
	_release()
	_check(_player.global_position.z < 0.2 and _player.global_position.y > 0.08, "rasteja sobre um degrau de 10 cm")
	await _place(Vector3(9, 0, 1.4))
	await _tap("crawl")
	await _wait(1.0)
	Input.action_press("move_forward")
	await _wait(6.0)
	_check(_player.global_position.y > 0.3, "rasteja rampa de 30° acima (altura %.2f m)" % _player.global_position.y)
	_check_near(rad_to_deg(-_body().rotation.x), 30.0, 4.0, "o corpo acompanha a inclinação")
	_release()
	for side: Array in [["para cima", PI], ["para baixo", 0.0], ["de lado", PI / 2.0]]:
		await _place(Vector3(9, 1.4, -1.8))
		_body().rotation.y = side[1]
		_blocked = 0
		await _tap("crawl")
		_check(_posture.is_crawling() and _blocked == 0, "deita na rampa de 30°, virado %s" % side[0])
	await _place(Vector3(3, 1.08, -3.5))
	await _tap("crawl")
	await _wait(1.0)
	Input.action_press("move_forward")
	await _wait(5.0)
	_release()
	_check(_player.global_position.y < 0.05 and not _posture.is_crawling(), "ao cair de uma borda, deixa de rastejar")


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame


func _body() -> PlayerBody:
	return _player.get_node("Body")


func _space() -> PhysicsDirectSpaceState3D:
	return _player.get_world_3d().direct_space_state


func _camera_height() -> float:
	return (_player.get_node("CameraRig") as Node3D).global_position.y - _player.global_position.y


## Altura do topo do crânio, estimada pela ponta do osso da cabeça.
func _top_bone() -> float:
	var skeleton := _skeleton()
	if skeleton.find_bone("Head") < 0:
		return INF
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	return (head * Vector3(0, 0.22, 0)).y - _player.global_position.y


func _lowest_during(seconds: float) -> float:
	var lowest := 10.0
	for i in roundi(seconds * 60.0):
		await physics_frame
		lowest = minf(lowest, _lowest_bone())
	return lowest


func _lowest_bone() -> float:
	var skeleton := _skeleton()
	var lowest := 10.0
	for i in skeleton.get_bone_count():
		lowest = minf(lowest, (skeleton.global_transform * skeleton.get_bone_global_pose(i)).origin.y)
	return lowest - _player.global_position.y


func _skeleton() -> Skeleton3D:
	return _player.find_children("*", "Skeleton3D", true, false)[0]


func _place(position: Vector3) -> void:
	_release()
	_player.global_position = position + Vector3.UP * 0.01
	_player.velocity = Vector3.ZERO
	_body().rotation = Vector3(0, PI, 0)
	_player.reset_physics_interpolation()
	_player.stamina._set_value(100.0)
	if _player.posture.is_low():
		_player.posture._set_kind(Posture.Kind.STANDING)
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
