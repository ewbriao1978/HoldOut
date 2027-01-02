extends SceneTree
## Testa a segunda missão no mapa: os cortes de facão, a tocha e a fenda.
## A ordem dos objetivos está em test_objective_events.gd.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_second_mission.gd

const LOOKOUT := Vector2(-54, 0)
const SHELTER := Vector2(12, -62)
const MOUTH := Vector2(-66, -67.3)
const INSIDE := Vector2(-65.7, -75.5)
const OPEN := Vector2(-47, 44)
## Do tronco marcado, quantos metros andar, no máximo, até ver o próximo.
const SEARCH := 9.0

var _failures := 0
var _main: Node
var _player: Player
var _bag: Inventory
var _notices: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	_bag = _player.get_node("Inventory")
	_player.notice.connect(func(key: String) -> void: _notices.append(key))
	_rain(0.0)
	await _wait(0.5)
	_test_trunks()
	_test_cuts()
	await _test_plane()
	await _test_walk()
	# O caminho até aqui leva minutos de jogo, e pode ter começado a chover.
	_rain(0.0)
	await _wait(0.5)
	await _test_making()
	await _test_burning()
	await _test_crevice()
	await _test_saving()
	_main.free()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


## As faces dos troncos olham para fora. Ao contrário, pareciam tubos ocos.
func _test_trunks() -> void:
	var hollow: Array[String] = []
	for model: String in ["angelim", "tall_tree_a", "tall_tree_b", "slender_tree", "acai_tall", "paxiuba"]:
		var source := (load("res://assets/models/environment/%s.glb" % model) as PackedScene).instantiate()
		for part: String in ["Wood", "WoodFar"]:
			var mesh := (source.find_child(part) as MeshInstance3D).mesh
			var middle := mesh.get_aabb().get_center()
			var faces := mesh.get_faces()
			var volume := 0.0
			for i in range(0, faces.size(), 3):
				volume += (faces[i] - middle).dot((faces[i + 2] - middle).cross(faces[i + 1] - middle))
			if volume <= 0.0:
				hollow.append("%s/%s" % [model, part])
		source.free()
	_check(hollow.is_empty(), "nenhum tronco está virado do avesso %s" % [hollow])


## Quem não olha para a clareira ouve o avião dar outra volta; quem olha o vê.
func _test_plane() -> void:
	var plane: SearchPlane = _main.get_node("SearchPlane")
	var manager: ObjectiveManager = _main.get_node("ObjectiveManager")
	var rig: CameraRig = _player.get_node("CameraRig")
	_main.get_node("FirstArea/Fauna").process_mode = Node.PROCESS_MODE_DISABLED
	for fact: StringName in [&"took_backpack", &"searched_suitcase", &"searched_pilot_coat", &"built_campfire", &"slept_in_shelter", &"found_shelter", &"found_stream"]:
		manager.record(fact)
	await _place(LOOKOUT)
	rig.yaw = 0.0
	rig.pitch = -0.2
	await _wait(plane.seconds + 1.0)
	_check(not manager.knows(&"saw_plane") and rig.pitch < 0.0 and "NOTICE_PLANE_MISSED" in _notices, "de costas para a clareira, a cena não se perde: o avião vai voltar")
	await _wait(SearchPlane.PAUSE)
	_check(plane.is_flying(), "e volta")
	# Só vira para a clareira; quem ergue a vista é o jogo.
	rig.yaw = atan2(-(plane.opening.x - LOOKOUT.x), -(plane.opening.y - LOOKOUT.y))
	await _wait(plane.seconds * 0.5)
	_check(plane.is_looked_at() and rig.pitch > 0.3, "virado para a clareira, a vista sobe e o avião está na tela")
	await _wait(plane.seconds * 0.5)
	_check(manager.knows(&"saw_plane") and not plane.visible, "visto o avião, a missão segue")
	_main.get_node("FirstArea/Fauna").process_mode = Node.PROCESS_MODE_INHERIT
	_check(MOUTH.distance_to(SHELTER) > 70.0, "a fenda fica longe do abrigo (%.0f m)" % MOUTH.distance_to(SHELTER))


## Cada corte está em um tronco e se vê andando um pouco a partir do anterior.
func _test_cuts() -> void:
	var from := LOOKOUT
	for cut: Node3D in _cuts():
		var face := cut.global_position
		var hit := _ray(face + cut.global_basis.z * 1.5, face - cut.global_basis.z * 0.3)
		_check(not hit.is_empty() and hit.collider.name.begins_with("Trunks") and hit.position.distance_to(face) < 0.05, "%s está na casca de uma árvore" % cut.name)
		var gap := from.distance_to(_flat(face))
		_check(gap < 20.0, "%s fica a %.0f m do anterior" % [cut.name, gap])
		var walked := -1.0
		for step in range(0, int(SEARCH) + 1):
			var at := from.move_toward(_flat(face), step)
			var eye: Vector3 = _ground(at) + Vector3.UP * 1.6
			if _ray(eye, face + (eye - face).normalized() * 0.05).is_empty() and (eye - face).normalized().dot(cut.global_basis.z) > 0.5:
				walked = step
				break
		_check(walked >= 0.0, "%s se vê depois de %.0f m de caminhada" % [cut.name, walked])
		from = _flat(face)


## A pé, da elevação à boca da fenda, passando por todos os cortes.
func _test_walk() -> void:
	_main.get_node("FirstArea/Fauna").process_mode = Node.PROCESS_MODE_DISABLED
	await _place(LOOKOUT)
	var goals: Array[Vector2] = []
	for cut: Node3D in _cuts():
		goals.append(_flat(cut.global_position + cut.global_basis.z * 1.3))
	goals.append(MOUTH)
	var late: Array[int] = []
	for index in goals.size():
		if not await _walk_to(goals[index]):
			late.append(index)
			await _place(goals[index])
	_check(late.is_empty(), "o caminho dos cortes se faz a pé, da elevação à fenda %s" % [late])
	_main.get_node("FirstArea/Fauna").process_mode = Node.PROCESS_MODE_INHERIT


func _test_making() -> void:
	await _place(OPEN)
	var camp: Camp = _main.get_node("Camp")
	var fire: Campfire = camp.build(load("res://resources/camp/campfire.tres"), Transform3D(Basis.IDENTITY, _player.global_position + Vector3(0, 0, -0.9)))
	var rig: CameraRig = _player.get_node("CameraRig")
	rig.yaw = 0.0
	rig.pitch = -0.6
	await _wait(0.5)
	_check(_player.interactor.target == fire, "a fogueira está ao alcance")
	_fill(["lighter", "palm_leaf"])
	_notices.clear()
	_player.use(_bag.find("palm_leaf"))
	_check(_notices == ["NOTICE_NEEDS_BRANCH"] and not _player.hand_use.is_busy(), "sem galho, diz o que falta")
	_fill(["lighter", "palm_leaf", "dry_branch"])
	_player.use(_bag.find("palm_leaf"))
	await _wait(1.0)
	_player.hand_use.cancel()
	await _wait(0.5)
	_check(_bag.find("palm_leaf") != null and _bag.find("dry_branch") != null and not _player.torch.is_lit, "interrompido, nada é gasto")
	while _bag.used() < _bag.capacity():
		_bag.add(ItemData.by_id("stone"))
	_player.use(_bag.find("palm_leaf"))
	await _wait(_player.building.torch.seconds + 0.5)
	var torch := _bag.find("torch")
	_check(torch != null and torch.charge == 4 and _bag.find("palm_leaf") == null and _bag.find("dry_branch") == null, "com a bolsa cheia, a tocha ocupa o lugar do que gastou")
	_check(_player.torch.is_lit and _player.building.torch.scene == null and camp.get_child_count() == 1, "nasce acesa, na mão, e nada fica no chão")
	_bag.add(ItemData.by_id("money"))
	_notices.clear()
	_player.use(_bag.find("money"))
	_check(_notices == ["NOTICE_HAS_TORCH"] or _bag.find("money") == null, "uma tocha de cada vez")
	camp.clear()


func _test_burning() -> void:
	await _place(OPEN)
	_fill(["lighter", "torch"])
	var torch := _player.torch
	torch.put_out()
	var stack := _bag.find("torch")
	_player.use(stack)
	_check(torch.is_lit, "com a tocha na roda, E a acende")
	torch.advance(61.0)
	_check(stack.charge == 3 and torch.is_lit, "um minuto aceso gasta um minuto")
	_player.use(stack)
	torch.advance(120.0)
	_check(not torch.is_lit and stack.charge == 3, "apagada, não gasta")
	_rain(1.0)
	await _wait(1.0)
	_notices.clear()
	_player.use(stack)
	_check(not torch.is_lit and _notices == ["NOTICE_TOO_WET"], "na chuva, não acende")
	_rain(0.0)
	await _wait(0.5)
	_player.use(stack)
	_rain(1.0)
	await _wait(1.0)
	_check(not torch.is_lit and stack.charge == 3, "a chuva a apaga, sem estragar")
	_rain(0.0)
	await _wait(0.5)
	_bag.remove(_bag.find("lighter"))
	_notices.clear()
	_player.use(stack)
	_check(not torch.is_lit and _notices == ["NOTICE_NEEDS_FLAME"], "sem isqueiro, não acende")
	_bag.add(ItemData.by_id("lighter"))
	_player.use(stack)
	for minute in 3:
		torch.advance(60.0)
	_check(not torch.is_lit and _bag.find("torch") == null and "NOTICE_TORCH_OUT" in _notices, "queimada até o fim, some da bolsa, com aviso")


func _test_crevice() -> void:
	_fill(["lighter", "torch"])
	_notices.clear()
	_main.get_node("FirstArea/Fauna").process_mode = Node.PROCESS_MODE_DISABLED
	await _place(MOUTH)
	_check(await _walk_to(INSIDE), "a pé, ele entra na fenda (até z = %.1f)" % _player.global_position.z)
	_check("NOTICE_TOO_DARK" in _notices, "sem tocha, diz que está escuro demais")
	_main.get_node("FirstArea/Fauna").process_mode = Node.PROCESS_MODE_INHERIT
	var spiders: Array[Goliath] = [_main.get_node("FirstArea/Fauna/Goliath4"), _main.get_node("FirstArea/Fauna/Goliath5")]
	await _place(MOUTH)
	await _wait(1.0)
	_player.torch.light()
	var before := _player.health.value
	await _place(Vector2(-65.8, -75.2), 4.0)
	_check(spiders.all(func(spider: Goliath) -> bool: return spider.state in [Goliath.State.HIDING, Goliath.State.FLEEING]), "com a tocha, as aranhas se escondem")
	_check(_player.health.value >= before and (_main.get_node("ObjectiveManager") as ObjectiveManager).knows(&"crossed_dark_passage"), "ele passa sem ser mordido")
	var bottom := _ray(_player.global_position + Vector3.UP, _player.global_position + Vector3(0.3, 1, -8))
	_check(not bottom.is_empty(), "por enquanto, a passagem é fechada no fim")
	_player.torch.put_out()


## Vai no ponto salvo com os minutos que restam; ao voltar, está apagada.
func _test_saving() -> void:
	await _place(OPEN)
	_fill(["lighter", "torch"])
	_bag.set_charge(_bag.find("torch"), 2)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_bag.save_state()))
	_player.torch.light()
	_bag.clear()
	await _wait(0.1)
	_check(not _player.torch.is_lit, "sem a tocha na bolsa, não há luz")
	_bag.load_state(saved)
	_check(_bag.find("torch").charge == 2 and not _player.torch.is_lit, "o ponto salvo guarda os minutos da tocha")
	# Quem já tinha subido à elevação em uma versão antiga ainda vê o avião.
	var manager: ObjectiveManager = _main.get_node("ObjectiveManager")
	manager._knowledge.clear()
	manager.load_state({"knowledge": {"found_lookout": 1.0, "found_shelter": 1.0, "found_stream": 1.0}, "facts": {"took_backpack": 1.0, "searched_suitcase": 1.0, "searched_pilot_coat": 1.0, "built_campfire": 1.0, "slept_in_shelter": 1.0}, "started": []})
	_check(manager.state_of(&"reach_lookout") == ObjectiveManager.State.ACTIVE, "um jogo salvo antes desta versão continua na segunda missão")


func _cuts() -> Array[Node]:
	return _main.get_node("FirstArea/Cuts").get_children()


func _fill(ids: Array) -> void:
	_bag.clear()
	_bag.add(ItemData.by_id("backpack"))
	for id: String in ids:
		_bag.add(ItemData.by_id(id))


func _rain(strength: float) -> void:
	(_main.get_node("Weather") as Weather).load_state({"state": 2.0 if strength > 0.0 else 0.0, "time_left": 9000.0, "strength": 1.0, "clouds": strength, "rain": strength, "wetness": 0.0})


## Anda até o ponto, desviando um pouco quando um tronco o segura.
func _walk_to(goal: Vector2) -> bool:
	var rig: CameraRig = _player.get_node("CameraRig")
	var nearest := INF
	var stuck := 0
	var turn := 0.0
	Input.action_press("move_forward")
	for i in 1800:
		var to := goal - _flat(_player.global_position)
		if to.length() < 0.7:
			break
		if to.length() < nearest - 0.02:
			nearest = to.length()
			stuck = 0
			turn = 0.0
		else:
			stuck += 1
			if stuck % 90 == 45:
				turn = 1.1 if (stuck / 90) % 2 == 0 else -1.1
		rig.yaw = atan2(-to.x, -to.y) + turn
		await physics_frame
	Input.action_release("move_forward")
	await _wait(0.2)
	return _flat(_player.global_position).distance_to(goal) < 1.2


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [_player.get_rid()]))


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## Dentro da fenda, o raio parte de baixo do teto.
func _ground(at: Vector2) -> Vector3:
	return _ray(Vector3(at.x, 8.6 if at.y < -70.0 else 40.0, at.y), Vector3(at.x, -10, at.y)).position


func _place(at: Vector2, pause := 0.4) -> void:
	_player.return_to(Transform3D(Basis.IDENTITY, _ground(at) + Vector3.UP * 0.05))
	await _wait(pause)


func _wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _check(passed: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if passed else "[FALHA]", description])
	if not passed:
		_failures += 1
