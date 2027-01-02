extends SceneTree
## Testa a travessia para a região 2: o túnel, a troca de região e os pontos
## salvos dos dois lados.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_crossing.gd
##
## Usa uma pasta só dele; os pontos do jogador não são tocados.

const FOLDER := "user://test_crossing"
const MOUTH := Vector2(-66, -67.3)

var _failures := 0
var _main: Node
var _player: Player
var _bag: Inventory
var _regions: Regions
var _passage: Passage
var _game: SaveGame
var _manager: ObjectiveManager
var _notices: Array[String] = []
var _saves := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	_clean()
	await _open_game()
	_test_shape()
	await _test_barrier()
	await _test_rain()
	await _test_crossing()
	await _test_one_way()
	await _test_second_region()
	await _test_death_there()
	await _test_reopen()
	await _test_death_in_passage()
	await _test_old_points()
	_main.free()
	_clean()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


## De uma ponta não se vê a outra, e todo o túnel tem chão, teto e altura livre.
func _test_shape() -> void:
	var seen := 0
	for height: float in [0.5, 1.2, 1.8, 2.4]:
		for side: float in [-0.7, 0.0, 0.7]:
			# A câmera fica atrás dele: conta desde 2,5 m antes da troca.
			for target: float in [-0.8, 0.0, 0.8]:
				seen += int(_ray(_inside(Passage.TURN - 2.5, side, height), _passage.to_global(Vector3(target, height, 0.5))).is_empty())
				seen += int(_ray(_inside(Passage.TURN + 0.5, side, height), _passage.to_global(Vector3(target, height, -Passage.LENGTH - 0.5))).is_empty())
	_check(seen == 0, "de onde as regiões trocam não se vê nenhuma das pontas (%d frestas)" % seen)
	var holes := 0
	var low := 0
	var path := 0.0
	for step in range(2, int(Passage.LENGTH * 2.0) - 1):
		var at := _inside(step / 2.0, 0.0, 1.0)
		path += at.distance_to(_inside((step + 1) / 2.0, 0.0, 1.0))
		var floor_hit := _ray(at, at + Vector3.DOWN * 1.3)
		holes += int(floor_hit.is_empty() or absf(_passage.to_local(floor_hit.position).y) > 0.12)
		holes += int(_ray(at, at + Vector3.UP * 5.0).is_empty())
		low += int(not _ray(at, at + Vector3.UP * 1.3).is_empty())
	_check(holes == 0 and low == 0, "o túnel tem chão e teto do começo ao fim (%d buracos, %d apertos)" % [holes, low])
	_check(path > 95.0, "são %.0f m de caminho, com cinco curvas" % path)


## Sem fogo ele não avança, nem na entrada, nem se a tocha se apagar no meio.
func _test_barrier() -> void:
	await _place(MOUTH)
	_notices.clear()
	_check(not await _walk_in(14.0, 8.0) and _passage.depth_of(_player) < 8.5, "sem tocha, ele para no escuro (a %.1f m da boca)" % _passage.depth_of(_player))
	_check("NOTICE_BLIND" in _notices, "e diz por quê")
	_check(_regions.id == &"first_area" and _main.get_node("FirstArea").visible, "e continua na região 1")
	_fill(["lighter", "torch"])
	_player.torch.light()
	_check(await _walk_in(24.0), "com a tocha, a mesma passagem se abre")
	_player.torch.put_out()
	var at := _passage.depth_of(_player)
	_check(not await _walk_in(30.0, 4.0) and _passage.depth_of(_player) < at + 1.2, "apagada no meio, ele não dá mais que um passo (andou %.1f m)" % (_passage.depth_of(_player) - at))
	_check(await _walk_in(20.0, 8.0), "mas consegue voltar")
	_player.torch.toggle()
	_check(_player.torch.is_lit and await _walk_in(30.0), "e, com o isqueiro, acende de novo e segue")
	_player.torch.put_out()


## Chuva forte lá fora: sob a pedra, em todo o túnel, a tocha não se apaga.
func _test_rain() -> void:
	var weather: Weather = _main.get_node("Weather")
	var before := weather.save_state()
	weather.load_state({"state": float(Weather.State.RAINING), "time_left": 5000.0, "strength": 1.0, "clouds": 1.0, "rain": 1.0, "wetness": 1.0})
	await _place(MOUTH)
	_check(_player.condition.rain > 0.5, "lá fora, a chuva o molha")
	_player.return_to(Transform3D(Basis.IDENTITY, _inside(3.0, 0.0, 0.1)))
	await _wait(0.3)
	_fill(["lighter", "torch"])
	_player.torch.light()
	var wet: Array[float] = []
	var watch := func() -> void:
		if _player.condition.rain > Torch.RAIN_FELT:
			wet.append(snappedf(_passage.depth_of(_player), 0.1))
	physics_frame.connect(watch)
	var arrived := await _walk_in(77.0, 90.0)
	physics_frame.disconnect(watch)
	_check(arrived and _player.torch.is_lit and wet.is_empty(), "chovendo, ele atravessa com a tocha acesa (a %.0f m; molhado em %s)" % [_passage.depth_of(_player), wet.slice(0, 5)])
	_player.torch.put_out()
	weather.load_state(before)
	await _place(MOUTH)


## A travessia inteira, a pé, com a tocha.
func _test_crossing() -> void:
	_fill(["lighter", "torch", "dry_branch", "dry_branch"])
	_learn_all()
	# Um objetivo por fazer não pode seguir pedindo algo que ficou para trás.
	_manager._knowledge.erase(&"saw_plane")
	_game.open(FOLDER)
	await _place(MOUTH)
	_player.torch.light()
	_check(await _walk_in(13.0), "com a tocha, ele passa")
	_check(_regions._loaded.has(&"second_area") or _regions._coming == &"second_area", "a região 2 já está a caminho")
	_player.item_dropped.emit(ItemData.by_id("dry_branch"), 0, _player.global_position)
	_check(_dropped(_main.get_node("FirstArea")) == 1 and (not _main.has_node("SecondArea") or _dropped(_main.get_node("SecondArea")) == 0), "o que ele larga no túnel vira um item só")
	_check(await _walk_in(Passage.TURN + 1.5), "ele faz a primeira curva")
	await _wait(0.1)
	_check(not _main.get_node("FirstArea").visible and _main.get_node("SecondArea").visible and _regions.id == &"first_area", "depois dela, uma região some e a outra aparece")
	_check(await _walk_in(13.0), "ele ainda pode voltar")
	await _wait(0.1)
	_check(_main.get_node("FirstArea").visible and not _main.get_node("SecondArea").visible, "e a região 1 reaparece")
	_notices.clear()
	_saves = 0
	_check(await _walk_in(77.0, 60.0), "ele chega ao fim do túnel")
	await _wait(0.5)
	_check("NOTICE_NO_WAY_BACK" in _notices and _saves == 1 and _game._current.region == "first_area", "antes do degrau, ele avisa que não há volta, e o jogo salva")
	var camp: Camp = _main.get_node("Camp")
	camp.build(load("res://resources/camp/campfire.tres"), Transform3D(Basis.IDENTITY, Vector3(-64, 7, -60)))
	await _walk_in(83.0, 5.0)
	await _wait(1.0)
	_check(_regions.id == &"second_area" and _player.is_on_floor(), "ele desce o degrau e está na região 2")
	_check(_regions.is_asleep(_main.get_node("FirstArea")) and camp.get_child_count() == 0, "a região 1 dorme, e o acampamento ficou para trás")
	_check(_saves == 2 and _game._current.region == "second_area", "a chegada salva o jogo")
	_check(_manager.state_of(&"find_way_out") == ObjectiveManager.State.COMPLETED, "achar a saída está concluído")
	var hud: Hud = _main.get_node("Hud")
	_check(_manager.state_of(&"reach_lookout") == ObjectiveManager.State.ACTIVE and hud._current_objective() == null and hud._is_finished(), "a tela não pede nada que ficou para trás")


func _test_one_way() -> void:
	var highest := -INF
	for side: float in [-3.2, -2.2, -1.2, 0.0, 1.2, 2.2, 3.2]:
		_player.return_to(Transform3D(Basis.IDENTITY, _passage.to_global(Vector3(side, -1.9, -Passage.LENGTH - 2.0))))
		_rig().yaw = PI
		await _wait(0.3)
		Input.action_press("move_forward")
		for i in 5:
			Input.action_press("jump")
			await _wait(0.15)
			Input.action_release("jump")
			await _wait(0.6)
			highest = maxf(highest, _passage.to_local(_player.global_position).y)
		Input.action_release("move_forward")
	_check(highest < -0.8, "aos saltos, ele não sobe de volta (chegou a %.1f m do túnel)" % -highest)


## O que depende da região passa a valer na nova.
func _test_second_region() -> void:
	var area := _main.get_node("SecondArea")
	_player.item_dropped.emit(ItemData.by_id("dry_branch"), 0, _player.global_position)
	_check(_dropped(area) == 1 and _dropped(_main.get_node("FirstArea")) == 1, "o que ele larga fica na região 2")
	var item: PickupItem = area.get_node("Items/PalmLeaf1")
	_check(not _main.get_node("FirstArea").is_ancestor_of(item) and _regions.items().has_node("PalmLeaf1"), "os itens são os dela")
	var buried := 0
	for thing: PickupItem in area.get_node("Items").get_children():
		if thing.name.begins_with("Dropped"):
			continue
		var at := thing.global_position
		var hit := _ray(at + Vector3.UP * 3.0, at + Vector3.DOWN * 3.0)
		buried += int(hit.is_empty() or absf(at.y - hit.position.y - 0.05) > 0.08)
	_check(buried == 0, "e estão apoiados no chão")
	_check(_game._stashes().is_empty(), "os esconderijos da região 1 não entram no ponto")
	await _wait(1.0)
	_check(not (_main.get_node("SearchPlane") as SearchPlane).is_flying(), "o avião da região 1 não passa aqui")


func _test_death_there() -> void:
	_regions.items().take_away("PalmLeaf2")
	_game.save("second_area")
	_regions.items().take_away("PalmLeaf3")
	await _die()
	_check(_regions.id == &"second_area" and _player.global_position.z < -100.0, "morto na região 2, ele volta à região 2")
	_check(not _regions.items().has_node("PalmLeaf2") and _regions.items().has_node("PalmLeaf3"), "com os itens do ponto salvo")


## Abre o jogo de novo, direto na região 2.
func _test_reopen() -> void:
	_main.free()
	await _open_game()
	_check(_regions.id == &"first_area", "o jogo sempre abre com a região 1")
	_game.open(FOLDER)
	_game.resume()
	await _wait(1.0)
	_check(_regions.id == &"second_area" and _main.get_node("SecondArea").visible and not _main.get_node("FirstArea").visible, "continuar leva à região 2")
	_check(_player.is_on_floor() and _passage.to_local(_player.global_position).z < -Passage.LENGTH and not _regions.items().has_node("PalmLeaf2"), "com chão sob os pés e os itens do ponto")
	_check(_manager.has_fact(&"reached_second_area"), "e os fatos")


## Entre descer o degrau e salvar, a morte leva de volta à região 1.
func _test_death_in_passage() -> void:
	_main.free()
	_clean()
	await _open_game()
	_fill(["lighter", "torch"])
	_learn_all()
	await _place(MOUTH)
	_game.save("SpringCrevice")
	_player.torch.light()
	_player.return_to(Transform3D(Basis.IDENTITY, _inside(50.0, 0.0, 0.1)))
	await _wait(0.3)
	_check(_main.get_node("SecondArea").visible, "quem é posto além da curva já encontra a região 2")
	await _die()
	_check(_regions.id == &"first_area" and _main.get_node("FirstArea").visible and not _main.get_node("SecondArea").visible and _player.global_position.z > -70.0, "morto no túnel, ele volta à boca da fenda")
	_regions.go_to(&"second_area")
	_player.return_to(Transform3D(Basis.IDENTITY, _passage.to_global(Vector3(0.0, -2.0, -84.0))))
	await _die()
	await _wait(0.5)
	_check(_regions.id == &"first_area" and _main.get_node("FirstArea/Terrain").can_process() and _regions.is_asleep(_main.get_node("SecondArea")), "morto antes de salvar do outro lado, a região 1 acorda")
	_check(_player.is_on_floor() and _player.global_position.y > 5.0, "e o chão dela também")
	_fill(["lighter", "torch"])
	_player.torch.light()
	_check(await _walk_in(83.0, 80.0) or _regions.id == &"second_area", "e ele consegue atravessar outra vez")


func _test_old_points() -> void:
	_game.save("x")
	var state: Dictionary = JSON.parse_string(JSON.stringify(_game._current))
	_check(_game._is_valid(state), "o ponto sobrevive ao arquivo")
	state.region = "lost_area"
	_check(not _game._is_valid(state), "uma região desconhecida invalida o ponto")
	state.region = 2.0
	_check(not _game._is_valid(state), "e um tipo errado também")
	state.erase("region")
	_check(_game._is_valid(state), "um ponto antigo, sem região, continua a valer")
	_regions.go_to(&"second_area")
	state.player.position = [-42.0, 3.1, 46.0]
	_game._current = state
	_game.restore()
	await _wait(0.5)
	_check(_regions.id == &"first_area" and _player.is_on_floor(), "e abre na região 1")


func _open_game() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	_bag = _player.get_node("Inventory")
	_regions = _main.get_node("Regions")
	_passage = _main.get_node("Crevice")
	_game = _main.get_node("SaveGame")
	_manager = _main.get_node("ObjectiveManager")
	_main.get_node("FirstArea/Fauna").process_mode = Node.PROCESS_MODE_DISABLED
	_player.notice.connect(func(key: String) -> void: _notices.append(key))
	_game.saved.connect(func() -> void: _saves += 1)
	(_main.get_node("Weather") as Weather).load_state({"state": 0.0, "time_left": 9000.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})
	await _wait(0.5)


func _learn_all() -> void:
	for objective in _manager.objectives:
		for fact in objective.goal_facts:
			if fact not in [&"reached_second_area", &"crossed_dark_passage"]:
				_manager.learn(fact)


func _die() -> void:
	_player.health.drain(1000.0, "DEATH_THIRST")
	await _wait(0.5)
	_game.restore()
	await _wait(0.5)


func _dropped(area: Node) -> int:
	return (area.get_node("Items") as ItemArea).save_dropped().size()


func _fill(ids: Array) -> void:
	_bag.clear()
	_bag.add(ItemData.by_id("backpack"))
	for item: String in ids:
		_bag.add(ItemData.by_id(item))


## Ponto do túnel a tantos metros da boca.
func _inside(depth: float, side: float, height: float) -> Vector3:
	return _passage.to_global(Vector3(Passage.bend(depth) + side, height, -depth))


## Anda pelo meio do túnel, para dentro ou para fora, até a distância dada.
func _walk_in(goal: float, seconds := 30.0) -> bool:
	var forward := goal > _passage.depth_of(_player)
	Input.action_press("move_forward")
	var arrived := false
	for i in int(seconds * 60.0):
		var depth := maxf(_passage.depth_of(_player), 0.0)
		if depth >= goal if forward else depth <= goal:
			arrived = true
			break
		var to := _inside(depth + (1.5 if forward else -1.5), 0.0, 0.0) - _player.global_position
		_rig().yaw = atan2(-to.x, -to.z)
		await physics_frame
	Input.action_release("move_forward")
	await _wait(0.2)
	return arrived


func _rig() -> CameraRig:
	return _player.get_node("CameraRig")


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [_player.get_rid()]))


func _place(at: Vector2) -> void:
	_player.return_to(Transform3D(Basis.IDENTITY, _ray(Vector3(at.x, 8.6, at.y), Vector3(at.x, -10, at.y)).position + Vector3.UP * 0.05))
	await _wait(0.4)


func _wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _clean() -> void:
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(file))


func _check(passed: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if passed else "[FALHA]", description])
	if not passed:
		_failures += 1
