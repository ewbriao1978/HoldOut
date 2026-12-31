extends SceneTree
## Testa a escolha, o destaque e a coleta de itens na área de teste.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_pickup.gd

const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"run", &"jump", &"crouch", &"crawl", &"interact"]
const STONE := preload("res://scenes/items/stone.tscn")
const BOTTLE := preload("res://scenes/items/water_bottle.tscn")
const FLAT := Vector3(0, 0, 40)

var _failures := 0
var _main: Node
var _player: Player
var _hud: Hud
var _interactor: Interactor
var _picked: Array[StringName] = []
var _gave_up := 0
## Distância entre a palma e o item no instante em que a mão fecha.
var _hand_error := 0.0


func _initialize() -> void:
	_run()


func _run() -> void:
	_main = (load("res://scenes/world/test_level.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await physics_frame
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	_interactor = _player.interactor
	_interactor.picked.connect(func(data: ItemData) -> void: _picked.append(data.id))
	_interactor.gave_up.connect(func() -> void: _gave_up += 1)

	await _test_highlight()
	await _test_heights()
	await _test_choice()
	await _test_obstacles()
	await _test_interruptions()

	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	_main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


func _test_highlight() -> void:
	var stone := _spawn(STONE, FLAT + Vector3(0, 0.04, -1.0))
	await _place(FLAT + Vector3(0, 0, 2))
	_check(_interactor.target == null and not _prompt().visible, "longe, nada é destacado")
	await _place(FLAT)
	var mesh: MeshInstance3D = stone.get_node("Mesh")
	_check(_interactor.target == stone and mesh.material_overlay != null, "perto, o item é destacado")
	_check(_prompt().visible and _prompt().text == "[E] Pegar: Pedra", "mostra o comando e o nome (%s)" % _prompt().text)
	_rig().yaw = PI
	await _wait(0.2)
	_check(_interactor.target == null and mesh.material_overlay == null, "fora da tela, perde o destaque")
	stone.free()


func _test_heights() -> void:
	await _pick_at("no chão", 0.04, &"pick_low")
	await _pick_at("a 45 cm", 0.45, &"pick_low")
	await _pick_at("a 70 cm", 0.70, &"pick_low")
	await _pick_at("a 1 m", 1.0, &"pick_mid")
	await _pick_at("a 1,25 m", 1.25, &"pick_mid")
	await _pick_at("a 1,50 m", 1.5, &"pick_high")
	await _pick_at("a 1,70 m", 1.7, &"pick_high")
	await _pick_at("agachado, no chão", 0.04, &"pick_crouch", &"crouch")
	await _pick_at("agachado, a 60 cm", 0.6, &"pick_crouch", &"crouch")
	await _pick_at("rastejando", 0.06, &"pick_crawl", &"crawl")
	await _pick_at("perto demais", 0.04, &"pick_low", &"", 0.32)


func _pick_at(label: String, height: float, animation: StringName, posture: StringName = &"", distance := 1.1) -> void:
	var item := _spawn(BOTTLE, FLAT + Vector3(0.1, height, -distance))
	await _place(FLAT)
	if posture:
		await _tap(posture)
		await _wait(1.2)
	_picked.clear()
	_hand_error = 9.0
	var used := [""]
	var yaw := [0.0]
	var measure := func(taken: PickupItem) -> void:
		used[0] = _animation()
		yaw[0] = (_player.get_node("Body") as Node3D).rotation.y
		_hand_error = (_player.find_child("Palm", true, false) as Node3D).global_position.distance_to(taken.global_position)
	_interactor.grabbed.connect(measure, CONNECT_ONE_SHOT)
	await _tap(&"interact")
	for i in 200:
		await physics_frame
		if not _picked.is_empty():
			break
	_check(_picked == [&"water_bottle"] and used[0] == animation and _hand_error < 0.08,
		"%s: usa %s, com a mão a %.0f cm do item" % [label, used[0], _hand_error * 100.0])
	var turned := absf(angle_difference(yaw[0], (_player.get_node("Body") as Node3D).rotation.y))
	_check(turned < 0.1, "%s: guarda o item sem girar o corpo (%.0f°)" % [label, rad_to_deg(turned)])
	await _wait(0.3)
	if is_instance_valid(item):
		_check(false, "%s: o item sai do cenário" % label)
		item.free()
	if _interactor.is_busy():
		_interactor.cancel()


## O item destacado é sempre o que será pego, de qualquer ângulo.
func _test_choice() -> void:
	var same := 0
	var kinds := {}
	for turn in 8:
		var stone := _spawn(STONE, FLAT + Vector3(-0.35, 0.04, -0.8))
		var bottle := _spawn(BOTTLE, FLAT + Vector3(0.35, 0.1, -0.8))
		await _place(FLAT)
		_rig().yaw = -0.7 + turn * 0.2
		_rig().pitch = -0.35
		await _wait(0.3)
		var chosen := _interactor.target
		_picked.clear()
		if chosen:
			var id: StringName = (chosen as PickupItem).data.id
			kinds[id] = true
			await _tap(&"interact")
			await _wait(3.0)
			if _picked == [id] and is_instance_valid(stone) != is_instance_valid(bottle):
				same += 1
		for item in [stone, bottle]:
			if is_instance_valid(item):
				item.free()
	_check(same == 8, "o item destacado é o que foi pego (%d de 8)" % same)
	_check(kinds.size() == 2, "o olhar da câmera decide entre dois itens próximos")


func _test_obstacles() -> void:
	# Parede fina do cenário, com o item logo do outro lado.
	var hidden := _spawn(STONE, Vector3(-5, 1.0, 8.45))
	await _place(Vector3(-5, 0, 7.45), PI)
	_check(_interactor.target == null, "não destaca através de uma parede")
	hidden.free()
	# Painel de 1 m entre o personagem e um item no chão.
	var item := _spawn(STONE, FLAT + Vector3(0, 0.04, -1.1))
	var panel := _panel(FLAT + Vector3(0, 0.5, -0.8), Vector3(2, 1, 0.05))
	await _place(FLAT)
	_check(_interactor.target == null, "não destaca atrás de um painel")
	_picked.clear()
	await _tap(&"interact")
	await _wait(2.0)
	_check(_picked.is_empty() and is_instance_valid(item), "nem pega através dele")
	panel.free()
	# O obstáculo surge depois do comando, durante a aproximação.
	await _place(FLAT)
	_gave_up = 0
	await _tap(&"interact")
	panel = _panel(FLAT + Vector3(0, 0.5, -0.8), Vector3(2, 1, 0.05))
	await _wait(2.5)
	_check(_gave_up == 1 and _picked.is_empty() and not _interactor.is_busy(), "se algo entra no caminho, desiste")
	_check((_hud.get_node("%Warning") as Label).text == "WARNING_OUT_OF_REACH", "e avisa que está fora de alcance")
	panel.free()
	item.free()
	# Item no fundo de uma bancada: visível, mas longe demais para o braço.
	var bench := _panel(FLAT + Vector3(0, 0.45, -1.1), Vector3(2, 0.9, 1.4))
	item = _spawn(STONE, FLAT + Vector3(0, 0.95, -1.2))
	await _place(FLAT)
	_gave_up = 0
	await _tap(&"interact")
	await _wait(2.5)
	_check(_gave_up <= 1 and is_instance_valid(item) and not _interactor.is_busy(), "não estica o braço além do possível")
	bench.free()
	item.free()
	# Dentro da passagem de 70 cm, rastejando.
	await _place(Vector3(8.5, 0, 8.0))
	await _tap(&"crawl")
	await _wait(1.0)
	Input.action_press("move_forward")
	for i in 300:
		await physics_frame
		if _interactor.target:
			break
	_release()
	_picked.clear()
	await _tap(&"interact")
	await _wait(4.0)
	_check(_picked == [&"water_bottle"], "pega a garrafa dentro da passagem baixa")


func _test_interruptions() -> void:
	var item := _spawn(STONE, FLAT + Vector3(0, 0.04, -1.0))
	await _place(FLAT)
	await _tap(&"interact")
	while not _interactor.is_reaching():
		await physics_frame
	await _wait(0.1)
	var before := _player.global_position
	Input.action_press("move_forward")
	Input.action_press("run")
	await _tap(&"jump")
	await _tap(&"crouch")
	await _wait(0.5)
	_check(_player.global_position.distance_to(before) < 0.05 and not _player.posture.is_low(), "durante a coleta, outros comandos esperam")
	await _wait(1.6)
	_check(_speed() > 2.0, "depois, o movimento volta")
	_release()
	await _wait(0.6)
	var ik: TwoBoneIK3D = _player.find_children("*", "TwoBoneIK3D", true, false)[0]
	_check(not ik.active and ik.influence < 0.01, "o braço volta à animação normal")
	_check(not is_instance_valid(item), "o item não fica na mão")


func _spawn(scene: PackedScene, position: Vector3) -> PickupItem:
	# A bolsa cheia recusaria os itens seguintes; isso é do test_inventory.
	_player.inventory.clear()
	var item: PickupItem = scene.instantiate()
	item.position = position
	_main.add_child(item)
	return item


func _panel(position: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	body.position = position
	_main.add_child(body)
	return body


func _place(position: Vector3, yaw := 0.0) -> void:
	_release()
	if _interactor.is_busy():
		_interactor.cancel()
	if _player.posture.is_low():
		_player.posture._set_kind(Posture.Kind.STANDING)
		_player.posture.transition_left = 0.0
	_player.global_position = position + Vector3.UP * 0.01
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	(_player.get_node("Body") as Node3D).rotation = Vector3(0, yaw + PI, 0)
	_rig().yaw = yaw
	_rig().pitch = -0.2
	await _wait(1.0)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame


func _release() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await physics_frame


func _rig() -> CameraRig:
	return _player.get_node("CameraRig")


func _prompt() -> Label:
	return _hud.get_node("%Prompt")


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _animation() -> String:
	return (_player.get_node("Body/Model").find_child("AnimationPlayer") as AnimationPlayer).current_animation


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
