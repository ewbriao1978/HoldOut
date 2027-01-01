extends SceneTree
## Testa os bichos: aviso antes do ataque, fuga e lugar no mapa.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_fauna.gd

const CLEARING := Vector2(-42, 46)
const ROUTE: Array[Vector2] = [Vector2(-31, 36), Vector2(-20, 27), Vector2(-9, 21), Vector2(2, 12), Vector2(8, -6), Vector2(4, -26), Vector2(10, -46), Vector2(12, -60)]

var _failures := 0
var _main: Node
var _player: Player
var _fauna: Node
var _hurts := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(0.5)
	_player = _main.get_node("Player")
	_player.health.hurt.connect(func(_attack: Attack, _from: Vector3) -> void: _hurts += 1)
	_fauna = _main.get_node("FirstArea/Fauna")
	_set_time(9.0, 0.0)
	await _wait(12.0)
	_test_places()
	await _test_walk()
	await _test_dangerous("Lancehead1", "a jararaca", Lancehead.State.FLEEING)
	await _test_dangerous("Goliath2", "a aranha", Goliath.State.FLEEING)
	await _test_strike_reach()
	await _test_far_snake()
	await _test_caninana()
	await _test_capuchin()
	await _test_macaw()
	await _test_habits()
	await _test_insects()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	_main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


## Na chuva, aves somem, macacos sobem e cobras rastejam. No seco, voltam.
func _test_habits() -> void:
	# De longe, ninguém processa; perto, tudo acontece à vista.
	var bird: Macaw = _fauna.get_node("Macaw1")
	var monkey: Capuchin = _fauna.get_node("Capuchin4")
	var snake: Lancehead = _fauna.get_node("Lancehead4")
	_player.health.revive()
	_player.global_position = Vector3(-42, 3.1, 47)
	_player.velocity = Vector3.ZERO
	await _wait(3.0)
	_check(_near_start() >= 4, "da clareira, há bichos por perto de dia (%d)" % _near_start())
	_check(bird.visible and monkey.state <= Capuchin.State.WALKING, "no seco, arara e macaco estão à vista")
	_check(snake.state == Lancehead.State.RESTING, "e a cobra descansa")
	await _test_swoop()
	_set_time(9.0, 1.0)
	await _wait(1.5)
	var farthest := 0.0
	var moved := 0.0
	var closest := INF
	for i in 60 * 22:
		await physics_frame
		farthest = maxf(farthest, snake._trail[0].distance_to(snake._home))
		moved = maxf(moved, snake._travelled)
		for other in _animals():
			if other is Lancehead and other.is_in_group(Animal.DANGER_GROUP):
				closest = minf(closest, _to_route(_flat(other._trail[0])))
	var hidden := _animals().filter(func(animal: Animal) -> bool: return animal is Macaw and not animal.visible).size()
	_check(hidden == 6, "na chuva, as aves se escondem (%d de 6)" % hidden)
	_check(monkey.state == Capuchin.State.ALOFT, "o macaco espera na árvore")
	_check(moved > 1.0 and farthest < snake.prowl_reach + 1.5, "a cobra rasteja (%.1f m), sem ir longe (%.1f m)" % [moved, farthest])
	_check(closest > 1.05, "e não alcança a trilha (%.1f m)" % closest)
	_set_time(9.0, 0.0)
	await _wait(30.0)
	var back := _animals().filter(func(animal: Animal) -> bool: return animal is Macaw and animal.visible and animal.perch != null).size()
	_check(back == 6, "quando a chuva para, elas voltam (%d de 6)" % back)
	_check(bird._place.distance_to(bird.perch.global_position) < 0.1, "e pousam no galho")
	_check(monkey.state <= Capuchin.State.WALKING or monkey.state == Capuchin.State.DESCENDING, "o macaco desce")
	_set_time(22.0, 0.0)
	await _wait(20.0)
	_check(not bird.visible and snake.state == Lancehead.State.PROWLING, "à noite, as aves dormem e a cobra sai")


## Alguma arara consegue dar o rasante em algum lugar da clareira.
func _test_swoop() -> void:
	var before := _hurts
	for at: Vector3 in [Vector3(-42, 3.1, 47), Vector3(-39, 3.1, 44), Vector3(-44, 3.1, 48), Vector3(-37, 3.1, 47)]:
		_player.global_position = at
		await _wait(1.0)
		for other in _animals():
			var bird := other as Macaw
			if bird == null or bird.state != Macaw.State.PERCHED or bird.player == null or not bird._swoop():
				continue
			var nearest := INF
			for i in 60 * 15:
				await physics_frame
				nearest = minf(nearest, bird._place.distance_to(_player.global_position + Vector3.UP * 1.6))
				if bird.state == Macaw.State.PERCHED:
					break
			_check(nearest > 1.0 and nearest < 3.5, "no rasante, a arara passa perto, sem tocar (%.1f m)" % nearest)
			_check(bird.state == Macaw.State.PERCHED and _hurts == before, "pousa em seguida, sem ferir")
			return
	_check(false, "nenhuma arara achou caminho para o rasante")


func _near_start() -> int:
	return _animals().filter(func(animal: Animal) -> bool: return animal.visible and _flat(animal.global_position).distance_to(CLEARING) < 25.0).size()


func _set_time(hour: float, rain: float) -> void:
	(_main.get_node("DayCycle") as DayCycle).set_hour(hour)
	(_main.get_node("Weather") as Weather).load_state({"state": 2.0 if rain > 0.0 else 0.0, "time_left": 900.0, "strength": 1.0, "clouds": rain, "rain": rain, "wetness": rain})


func _test_places() -> void:
	var kinds := {}
	var floating := 0.0
	for animal in _animals():
		if animal is InsectSwarm:
			kinds[animal.config.resource_path] = true
			continue
		kinds[animal.get_script().get_global_name()] = true
		if not animal is Macaw:
			floating = maxf(floating, absf(animal.global_position.y - animal._ground(animal.global_position).y))
			var at := _flat(animal.global_position)
			_check(at.distance_to(CLEARING) > 12.0, "%s fica longe do ponto de partida (%.0f m)" % [animal.name, at.distance_to(CLEARING)])
			if animal.is_in_group(Animal.DANGER_GROUP):
				# Nem quem anda no meio da trilha nem quem pega um item leva bote.
				var reach: float = animal.config.attack_distance + (Goliath.ROAM if animal is Goliath else 0.3)
				_check(_to_route(at) > reach, "%s não alcança a trilha (%.1f m)" % [animal.name, _to_route(at)])
				# Senão, o jogo não salvaria ali.
				for point: Node3D in _main.get_node("FirstArea/SavePoints").get_children():
					var gap := at.distance_to(_flat(point.global_position))
					_check(gap > 6.5, "%s fica longe do ponto que salva em %s (%.0f m)" % [animal.name, point.name, gap])
				for item: Node3D in _main.get_node("FirstArea/Items").get_children():
					_check(at.distance_to(_flat(item.global_position)) > reach + 1.0, "%s fica longe de %s" % [animal.name, item.name])
		else:
			_check(animal.perch != null and animal._place.distance_to(animal.perch.global_position) < 0.01, "%s começa num poleiro" % animal.name)
		if animal is Capuchin:
			_check(animal._has_tree, "%s tem uma árvore para fugir" % animal.name)
	_check(kinds.size() == 9, "há cinco espécies de bichos e quatro de insetos na área (%d)" % kinds.size())
	_check(floating < 0.1, "os bichos do chão foram postos no chão (%.2f m)" % floating)


## A trilha inteira a pé: avisos podem acontecer, ferimentos não.
func _test_walk() -> void:
	var warnings := [0]
	var seen := {"snakes": {}, "monkeys": {}}
	for animal in _animals():
		animal.warned.connect(func() -> void: warnings[0] += 1)
	var arrived := 0
	Input.action_press("move_forward")
	for goal in ROUTE:
		for i in 1500:
			var to := goal - _flat(_player.global_position)
			if to.length() < 1.0:
				arrived += 1
				break
			(_player.get_node("CameraRig") as CameraRig).yaw = atan2(-to.x, -to.y)
			await physics_frame
			if i % 15 == 0:
				for animal in _animals():
					var away: float = animal.global_position.distance_to(_player.global_position)
					if animal is Lancehead and away < 4.0:
						seen.snakes[animal] = true
					elif animal is Capuchin and away < 14.0:
						seen.monkeys[animal] = true
	Input.action_release("move_forward")
	_check(arrived == ROUTE.size(), "a trilha continua livre (%d de %d trechos)" % [arrived, ROUTE.size()])
	_check(_hurts == 0, "quem segue a trilha não é ferido")
	_check(warnings[0] > 0, "no caminho, bichos reagem à passagem (%d vezes)" % warnings[0])
	_check(seen.snakes.size() >= 6, "quem segue a trilha passa perto de cobras (%d)" % seen.snakes.size())
	_check(seen.monkeys.size() >= 8, "e de macacos (%d)" % seen.monkeys.size())


func _test_dangerous(node: String, label: String, fleeing: int) -> void:
	var animal: Animal = _fauna.get_node(node)
	var log := {}
	animal.warned.connect(func() -> void: log.get_or_add("warned", _now()))
	animal.attacked.connect(func() -> void: log.get_or_add("attacked", _now()))
	_player.health.revive()
	_hurts = 0
	# Perto o bastante para incomodar, longe demais para o bote.
	await _stand_from(animal, (animal.config.attack_distance + animal.config.notice_distance) / 2.0)
	await _wait(5.0)
	_check(log.has("warned"), "%s avisa quem chega perto" % label)
	_check(not log.has("attacked") and _hurts == 0, "%s não ataca quem mantém distância" % label)
	await _stand_from(animal, 60.0)
	await _wait(6.0)
	log.clear()
	await _stand_from(animal, animal.config.attack_distance * 0.6)
	await _wait(5.0)
	_check(log.has("warned") and log.has("attacked"), "%s avisa e depois ataca quem insiste" % label)
	var warning: float = log.get("attacked", 0.0) - log.get("warned", 0.0)
	_check(warning >= animal.config.warning_seconds, "o aviso dura pelo menos %.1f s (%.2f s)" % [animal.config.warning_seconds, warning])
	_check(_hurts == 1, "%s fere uma vez só (%d)" % [label, _hurts])
	_check(_player.health.value <= 100.0 - animal.config.attack.damage, "o ataque tira vida (%.0f)" % _player.health.value)
	_check(animal.state >= fleeing, "%s foge depois do ataque" % label)
	_player.health.revive()


## Várias fugas seguidas: o som e a visibilidade precisam acompanhar o corpo.
func _test_far_snake() -> void:
	var snake: Lancehead = _fauna.get_node("Lancehead2")
	var mesh: MeshInstance3D = snake.find_child("Skin", true, false)
	var apart := 0.0
	var outside := 0
	var farthest := 0.0
	await _stand_from(snake, 6.0)
	await _wait(0.5)
	for escape in 3:
		snake._start_fleeing()
		for i in 60 * 7:
			if i % 30 == 0:
				# Vai atrás dela, sem chegar ao alcance do bote.
				await _stand_from(snake, 2.5)
			await physics_frame
			_player.health.revive()
			var head := snake._head_position()
			apart = maxf(apart, snake.get_node("Rattle").global_position.distance_to(head))
			farthest = maxf(farthest, head.distance_to(snake._home))
			for point in 6:
				if not (mesh.global_transform * mesh.custom_aabb).has_point(snake._on_trail(point * 0.29)):
					outside += 1
	_check(farthest > 2.0, "a jararaca se afasta ao ser seguida (%.1f m)" % farthest)
	_check(farthest < Lancehead.TERRITORY + 2.0, "mas não sai do seu território")
	_check(apart < 1.0, "o aviso sonoro sai de onde ela está (%.2f m)" % apart)
	_check(outside == 0, "o corpo nunca sai da área em que é desenhado")
	await _stand_from(snake, 9.0)
	await _wait(35.0)
	_check(snake._trail[0].distance_to(snake._home) < 1.2, "em paz, ela volta ao seu canto (%.1f m)" % snake._trail[0].distance_to(snake._home))


## A caninana foge; quem a persegue e a alcança leva uma mordida, sem veneno.
func _test_caninana() -> void:
	var snake: Caninana = _fauna.get_node("Caninana1")
	_player.health.revive()
	_hurts = 0
	await _stand_from(snake, 7.0)
	await _wait(8.0)
	_check(snake.state == Lancehead.State.PROWLING, "de dia, a caninana passeia (estado %d)" % snake.state)
	var fled := [0]
	snake.fled.connect(func() -> void: fled[0] += 1)
	await _stand_from(snake, 2.4)
	var at := _place_of(snake)
	await _wait(2.5)
	_check(fled[0] > 0 and _place_of(snake).distance_to(at) > 1.0, "foge de quem chega perto (%.1f m)" % _place_of(snake).distance_to(at))
	_check(_hurts == 0 and not snake.is_in_group(Animal.DANGER_GROUP), "e não fere quem a deixa ir")
	await _stand_from(snake, 0.9)
	await _wait(3.0)
	_check(_hurts == 1 and not _player.health.is_poisoned(), "alcançada, dá o bote uma vez, sem veneno (%d)" % _hurts)
	_check(_player.health.value <= 75.0, "e a mordida tira um quarto da vida (%.0f)" % _player.health.value)
	_player.health.revive()


## Quem passa correndo de lado escapa; quem para ao alcance, não.
func _test_strike_reach() -> void:
	var snake: Lancehead = _fauna.get_node("Lancehead1")
	var far := 0.0
	var hits := 0
	for turn in 3:
		await _stand_from(snake, 60.0)
		await _wait(1.0)
		_player.health.revive()
		_hurts = 0
		await _stand_from(snake, 1.45)
		for i in 60 * 3:
			await physics_frame
			if snake.state == Lancehead.State.STRIKING and absf(snake._strike_time - Lancehead.STRIKE_SECONDS) < 0.02:
				far = maxf(far, _flat(snake._head_position()).distance_to(_flat(_player.global_position)))
		hits += _hurts
	_check(hits == 3, "a 1,45 m, o bote alcança (%d de 3)" % hits)
	_check(far < 0.3, "e a boca chega mesmo à perna (%.2f m)" % far)
	_player.health.revive()


## Libélulas e borboletas de dia, vaga-lumes à noite, ninguém na chuva.
func _test_insects() -> void:
	var day: InsectSwarm = _fauna.get_node("Sulphurs1")
	var night: InsectSwarm = _fauna.get_node("Fireflies1")
	_set_time(9.0, 0.0)
	_player.global_position = Vector3(-42, 3.1, 47)
	_player.velocity = Vector3.ZERO
	await _wait(4.0)
	_check(day._drawing.visible and not night._drawing.visible, "de dia voam borboletas, e não vaga-lumes")
	var before := day._places.duplicate()
	var strayed := 0.0
	var buried := 0
	for i in 60 * 6:
		await physics_frame
		for place in day._places:
			strayed = maxf(strayed, _flat(place).distance_to(_flat(day.global_position)))
			buried += int(place.y < day._ground(place).y)
	var moved := 0
	for i in before.size():
		moved += int(before[i].distance_to(day._places[i]) > 0.1)
	_check(moved == day.count and strayed <= day.radius + 0.1 and buried == 0, "todas se mexem, sem sair do lugar nem entrar no chão (%d, %.1f m)" % [moved, strayed])
	_set_time(22.0, 0.0)
	await _wait(4.0)
	_check(night._drawing.visible and not day._drawing.visible, "à noite, trocam de turno")
	_set_time(22.0, 1.0)
	await _wait(4.0)
	_check(not night._drawing.visible, "na chuva, os vaga-lumes somem")
	_set_time(9.0, 0.0)
	await _wait(4.0)


func _test_capuchin() -> void:
	var monkey: Capuchin = _fauna.get_node("Capuchin1")
	_hurts = 0
	await _stand_from(monkey, 60.0)
	await _wait(1.0)
	await _stand_from(monkey, 4.0)
	await _wait(9.0)
	_check(monkey.state == Capuchin.State.ALOFT, "o macaco sobe na árvore (estado %d)" % monkey.state)
	_check(monkey._place.y - monkey._home.y > monkey.safe_height - 1.5, "fica fora de alcance (%.1f m)" % (monkey._place.y - monkey._home.y))
	_check(_hurts == 0, "o macaco não fere")
	await _stand_from(monkey, 22.0)
	await _wait(22.0)
	_check(monkey.state <= Capuchin.State.WALKING, "sem perigo, ele desce (estado %d)" % monkey.state)


func _test_macaw() -> void:
	var macaw: Macaw = _fauna.get_node("Macaw3")
	var first := macaw.perch
	_hurts = 0
	# O poleiro pode ter uma cobra por perto: chega pelo lado mais longe dela.
	var from_danger := func(side: Vector3) -> float:
		return get_nodes_in_group(Animal.DANGER_GROUP).map(func(other: Animal) -> float: return _place_of(other).distance_to(macaw._place + side)).min()
	var sides := [Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2)]
	sides.sort_custom(func(a: Vector3, b: Vector3) -> bool: return from_danger.call(a) > from_danger.call(b))
	_player.global_position = macaw._ground(macaw._place + sides[0]) + Vector3.UP * 0.2
	await _wait(1.5)
	_check(macaw.state == Macaw.State.FLYING, "a arara levanta voo (estado %d)" % macaw.state)
	for i in 25 * 60:
		if macaw.state == Macaw.State.PERCHED:
			break
		await physics_frame
	_check(macaw.state == Macaw.State.PERCHED and macaw.perch != first, "pousa em outro poleiro (estado %d, %.0f de %.0f m)" % [macaw.state, macaw._travelled, macaw._path.get_baked_length()])
	_check(macaw._place.distance_to(macaw.perch.global_position) < 0.05, "os pés ficam no galho")
	_check(macaw.get_node("Call").global_position.distance_to(macaw._place) < 0.1, "o grito sai de onde ela está")
	_check(_hurts == 0, "a arara não fere")
	var taken := {}
	for bird in _animals():
		if bird is Macaw:
			taken[bird.perch] = true
	_check(taken.size() == 6, "cada arara tem o seu poleiro")


func _animals() -> Array:
	return _fauna.get_children().filter(func(node: Node) -> bool: return node is Animal)


## Lugar atual do bicho: a raiz da cena não anda, só o corpo.
func _place_of(animal: Animal) -> Vector3:
	return (animal as Lancehead)._trail[0] if animal is Lancehead else animal.get("_place")


func _stand_from(animal: Animal, distance: float) -> void:
	var at := _place_of(animal)
	for turn in 16:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 16.0) * distance
		var spot := animal._ground(at + out)
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.9, at + Vector3.UP * 0.9, 1)
		var body := PhysicsShapeQueryParameters3D.new()
		body.shape = CapsuleShape3D.new()
		(body.shape as CapsuleShape3D).radius = 0.3
		body.transform.origin = spot + Vector3.UP * 1.25
		body.collision_mask = 1
		if distance > 10.0 or (animal._space.intersect_shape(body, 1).is_empty() and absf(spot.y - at.y) < 1.2 and animal._space.intersect_ray(query).is_empty()):
			_player.global_position = spot + Vector3.UP * 0.1
			_player.velocity = Vector3.ZERO
			break
	await physics_frame


func _to_route(at: Vector2) -> float:
	var nearest := at.distance_to(Geometry2D.get_closest_point_to_segment(at, CLEARING, ROUTE[0]))
	for i in ROUTE.size() - 1:
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, ROUTE[i], ROUTE[i + 1])))
	return nearest


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _now() -> float:
	return Engine.get_physics_frames() / 60.0


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _check(ok: bool, text: String) -> void:
	print(("ok     " if ok else "FALHA  ") + text)
	_failures += 0 if ok else 1
