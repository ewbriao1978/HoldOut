extends SceneTree
## Testa a primeira área: caminhos, limites, ladeiras e apoio dos objetos.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_place.gd

const STONE := preload("res://scenes/items/stone.tscn")
const CELL := 0.5
## Alcance vertical generoso, em metros: pulo e degrau somados.
const CLIMB := 0.85
const HALF := 100.0
const CLEARING := Vector2(-42, 46)
const STREAM := Vector2(-14, 24)
const SHELTER := Vector2(12, -60)
const LOOKOUT := Vector2(-54, 0)
## Dentro do abrigo, sob a laje.
const UNDER_ROCK := Vector2(12, -66)
const ROUTE: Array[Vector2] = [Vector2(-31, 36), Vector2(-20, 27), Vector2(-9, 21), Vector2(2, 12), Vector2(8, -6), Vector2(4, -26), Vector2(10, -46), SHELTER]

var _failures := 0
var _main: Node
var _player: Player
var _space: PhysicsDirectSpaceState3D
var _reached := {}
var _floors := {}
var _fits := {}
var _probe := CapsuleShape3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await physics_frame
	await physics_frame
	_player = _main.get_node("Player")
	_space = _player.get_world_3d().direct_space_state

	var looking := Vector3.FORWARD.rotated(Vector3.UP, _rig().yaw)
	_check((_player.get_node("Body") as PlayerBody).forward().dot(looking) > 0.99, "o jogo começa com o corpo e a câmera na mesma direção")
	_test_surface()
	_test_objects()
	_test_forest()
	_test_vines()
	_test_crash_site()
	_probe.radius = 0.25
	_probe.height = 1.2
	_test_reach("com a floresta")
	await _test_walk()
	await _test_shelter()
	await _test_woods()
	_test_water()
	await _test_wading()
	# Os limites são testados sem a floresta: um tronco no caminho poderia
	# segurar o personagem e esconder uma falha do relevo.
	_main.get_node("FirstArea/Forest").free()
	await physics_frame
	await physics_frame
	for known: Dictionary in [_reached, _floors, _fits]:
		known.clear()
	_test_steepness()
	_test_reach("sem a floresta")
	await _test_edges()
	await _test_slopes()
	await _test_notch()

	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	_main.free()
	await process_frame
	quit(0 if _failures == 0 else 1)


## A malha visível e a colisão precisam coincidir.
func _test_surface() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var worst := 0.0
	var chunks := {}
	for i in 1500:
		var p := Vector2(random.randf_range(-99, 99), random.randf_range(-99, 99))
		var hit := _ground_hit(p, "Ground")
		var column := floori((p.x + HALF) / 40.0)
		var row := floori((p.y + HALF) / 40.0)
		var chunk: MeshInstance3D = _main.get_node("FirstArea/Terrain/Chunk_%d_%d" % [column, row])
		if not chunks.has(chunk):
			chunks[chunk] = (chunk.mesh as ArrayMesh).surface_get_arrays(0)
		worst = maxf(worst, absf(_mesh_height(chunks[chunk], p - Vector2(chunk.position.x, chunk.position.z)) - hit.position.y))
	_check(worst < 0.01, "o chão visível coincide com a colisão (erro máximo de %.1f cm)" % (worst * 100.0))


func _mesh_height(arrays: Array, local: Vector2) -> float:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var x := clampi(floori(local.x), 0, 39)
	var z := clampi(floori(local.y), 0, 39)
	var f := local - Vector2(x, z)
	var a := vertices[z * 41 + x].y
	var b := vertices[z * 41 + x + 1].y
	var c := vertices[(z + 1) * 41 + x].y
	var d := vertices[(z + 1) * 41 + x + 1].y
	return a + (b - a) * f.x + (c - a) * f.y if f.x + f.y < 1.0 else d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y)


func _test_objects() -> void:
	var worst := 0.0
	for item: Node3D in _main.get_node("FirstArea/Items").get_children():
		worst = maxf(worst, absf(item.position.y - _ground_hit(_flat(item.position)).position.y - 0.05))
	_check(worst < 0.08, "os itens estão apoiados no chão")


## Confere a cena gerada: plantas no chão, colisões nos troncos e áreas livres.
func _test_forest() -> void:
	var forest := _main.get_node("FirstArea/Forest")
	var worst := 0.0
	var trunks := 0
	var hollow := 0
	var blocking := 0
	var plants := 0
	var trail := PackedVector2Array(ROUTE)
	trail.insert(0, CLEARING)
	for group: Node in forest.get_children():
		if group is StaticBody3D or group.name.ends_with("Leaves") or group.name.ends_with("Far"):
			continue
		var is_tree := group.name.ends_with("Wood")
		for block: MultiMeshInstance3D in group.get_children():
			for i in block.multimesh.instance_count:
				var at := block.position + _origin(block.multimesh, i)
				if is_tree or i % 7 == 0:
					worst = maxf(worst, absf(at.y - _ground_hit(_flat(at), "Ground").position.y))
				if not is_tree:
					plants += 1
					continue
				trunks += 1
				# A 1,5 m do chão precisa haver algo sólido. O açaí é uma touceira:
				# o centro é vazio, e os estipes ficam em volta.
				var ball := SphereShape3D.new()
				ball.radius = 0.6 if group.name.begins_with("Acai") else 0.02
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = ball
				query.transform.origin = at + Vector3.UP * 1.5
				hollow += int(_space.intersect_shape(query).filter(func(hit: Dictionary) -> bool: return hit.collider.name.begins_with("Trunks")).is_empty())
				for part in trail.size() - 1:
					blocking += int(Geometry2D.get_closest_point_to_segment(_flat(at), trail[part], trail[part + 1]).distance_to(_flat(at)) < 1.5)
	_check(trunks > 500 and plants > 5000, "a floresta é densa (%d árvores e %d plantas baixas)" % [trunks, plants])
	_check(worst < 0.02, "toda planta nasce no chão (erro máximo de %.1f cm)" % (worst * 100.0))
	_check(hollow == 0, "todo tronco tem colisão")
	_check(blocking == 0, "nenhum tronco fecha a trilha")
	# As roupas espalhadas guiam da clareira ao abrigo.
	var stray := 0
	var gap := 0.0
	var last := CLEARING
	for clothes: Node3D in _main.get_node("FirstArea/Luggage").get_children():
		var at := _flat(clothes.global_position)
		var near := INF
		for part in trail.size() - 1:
			near = minf(near, Geometry2D.get_closest_point_to_segment(at, trail[part], trail[part + 1]).distance_to(at))
		stray += int(near > 1.5)
		gap = maxf(gap, at.distance_to(last))
		last = at
	_check(stray == 0 and gap < 23.0 and last.distance_to(SHELTER) < 20.0, "roupas da mala marcam a trilha até o abrigo, a no máximo %.0f m uma da outra" % gap)


## Cipós: virados para fora, sem colisão, acima do chão e longe dos cortes.
func _test_vines() -> void:
	var vines := _main.get_node("FirstArea/Vines")
	var inverted := 0
	var hiding := 0
	var tips := 0
	var buried := 0
	for block: MeshInstance3D in vines.get_children():
		var points: PackedVector3Array = block.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = block.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var normals: PackedVector3Array = block.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		# A frente da face, no sentido horário, precisa olhar para fora do cipó.
		for i in range(0, faces.size(), 3):
			var a := points[faces[i]]
			var front := (points[faces[i + 2]] - a).cross(points[faces[i + 1]] - a)
			inverted += int(front.dot(normals[faces[i]]) < 0.0)
		for i in range(0, points.size(), 35):
			var at := block.position + points[i]
			tips += 1
			buried += int(at.y < _ground_hit(_flat(at), "Ground").position.y - 0.7)
			for cut: Node3D in _main.get_node("FirstArea/Cuts").get_children():
				hiding += int(at.distance_to(cut.global_position) < 0.7)
	_check(vines.get_child_count() > 40 and inverted == 0, "há cipós em toda a mata, desenhados do lado certo (%d blocos, %d faces do avesso)" % [vines.get_child_count(), inverted])
	_check(vines.find_children("*", "CollisionObject3D", true, false).is_empty(), "cipós não prendem o jogador")
	_check(buried == 0, "nenhum cipó some fundo na terra (%d pontos, %d enterrados)" % [tips, buried])
	_check(hiding == 0, "nenhum cipó cobre um corte de facão")


## O jogo começa na clareira, com os destroços à vista e nada enterrado ou no ar.
func _test_crash_site() -> void:
	var site := _main.get_node("FirstArea/CrashSite")
	var start := _player.global_position
	_check(_flat(start).distance_to(CLEARING) < 2.0, "o jogo começa na clareira do acidente")
	var cabin: Node3D = site.get_node("Cabin")
	var looking := Vector2(0, -1).rotated(-_rig().yaw)
	var side := rad_to_deg(absf(looking.angle_to(_flat(cabin.global_position - start))))
	_check(side < 30.0, "o avião aparece na primeira imagem (a %.0f° do centro)" % side)
	var lowest := INF
	var highest := -INF
	var wrong := ""
	for piece: Node in site.get_children():
		if piece is Decal or piece is GPUParticles3D:
			continue
		var gap := INF
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D"):
			for surface in mesh.mesh.get_surface_count():
				var points: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				# Nas malhas pequenas, todos os pontos: a ordem deles pode mudar.
				for i in range(0, points.size(), 5 if points.size() > 4000 else 1):
					var at := mesh.global_transform * points[i]
					gap = minf(gap, at.y - _ground_hit(_flat(at), "Ground").position.y)
		lowest = minf(lowest, gap)
		highest = maxf(highest, gap)
		if gap > 0.05:
			wrong += " %s (%.0f cm)" % [piece.name, gap * 100.0]
	_check(wrong.is_empty(), "todo destroço toca o chão%s" % wrong)

	# Do mirante, a linha de visão até a cauda e a cabine precisa estar livre.
	var eye: Vector3 = _ground_hit(LOOKOUT).position + Vector3.UP * 1.9
	for target: Array in [["a cabine", "Cabin", Vector3(0, 1.3, 0)], ["a deriva", "Tail", Vector3(0, 1.9, 4.7)]]:
		var node: Node3D = site.get_node(target[1])
		var query := PhysicsRayQueryParameters3D.create(eye, node.global_transform * (target[2] as Vector3), 1)
		var hit := _space.intersect_ray(query)
		_check(hit.is_empty() or site.is_ancestor_of(hit.collider), "do mirante, nada esconde %s%s" % [target[0], "" if hit.is_empty() else " (%s)" % hit.collider.get_path()])


## Entra sob a laje a pé, fica em pé e sai.
func _test_shelter() -> void:
	await _place(SHELTER)
	for goal: Vector2 in [UNDER_ROCK, SHELTER]:
		Input.action_press("move_forward")
		for i in 420:
			var to := goal - _flat(_player.global_position)
			if to.length() < 0.4:
				break
			_rig().yaw = atan2(-to.x, -to.y)
			await physics_frame
		_release()
		await _wait(0.4)
		var short := _flat(_player.global_position).distance_to(goal)
		_check(short < 1.0, "a pé, %s abrigo de pedra (a %.1f m do ponto)" % ["entra no" if goal == UNDER_ROCK else "sai do", short])
		if goal == UNDER_ROCK:
			var feet := _player.global_position
			var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.5, feet + Vector3.UP * 6.0, 1))
			_check(not hit.is_empty() and hit.position.y - feet.y > 1.9, "há teto, e cabe uma pessoa em pé (%s)" % ("sem teto" if hit.is_empty() else "%.1f m" % (hit.position.y - feet.y)))


## Sem janela, get_instance_transform não funciona; a posição sai do buffer.
func _origin(multimesh: MultiMesh, index: int) -> Vector3:
	var stride := multimesh.buffer.size() / multimesh.instance_count
	var buffer := multimesh.buffer
	return Vector3(buffer[index * stride + 3], buffer[index * stride + 7], buffer[index * stride + 11])


## Percorre o mapa inteiro a partir da queda. Perto dos limites, além de
## andar, tenta saltos com corrida para todos os lados, inclusive de uma
## rocha para outra. O alcance usado é maior que o do personagem.
func _test_reach(label: String) -> void:
	var start := Vector2i((CLEARING / CELL).round())
	var queue: Array[Vector2i] = [start]
	_reached[start] = _floor(start).position.y
	var leap := ceili(_player.config.run_speed * _player.jump_duration() / CELL) + 1
	var escaped := Vector2.INF
	var leaps := 0
	var from := {}
	while not queue.is_empty() and escaped == Vector2.INF:
		var cell: Vector2i = queue.pop_back()
		var height: float = _reached[cell]
		var found: Array[Vector2i] = []
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if _can_stand(cell + step, height):
				found.append(cell + step)
		var p := Vector2(cell) * CELL
		if absf(p.x) > 62.0 or p.y < -58.0 or p.y > 62.0:
			for i in 16:
				var direction := Vector2.from_angle(i * TAU / 16.0)
				for distance in range(1, leap + 1):
					var landing := cell + Vector2i((direction * distance).round())
					var hit := _floor(landing)
					if hit.is_empty() or hit.position.y - height > CLIMB:
						break
					if _can_stand(landing, height):
						found.append(landing)
						leaps += 1
		for next in found:
			if _reached.has(next):
				continue
			_reached[next] = _floor(next).position.y
			from[next] = cell
			queue.append(next)
			var at := Vector2(next) * CELL
			if absf(at.x) > 82.0 or at.y < -78.0 or at.y > 80.0:
				escaped = at
				# Mostra as subidas do trajeto, para localizar a falha no terreno.
				print("    saída em %s" % at)
				while from.has(next):
					var rise: float = _reached[next] - _reached[from[next]]
					if absf((Vector2(next) * CELL).y) > 62.0 and rise > 0.3:
						print("    de %s sobe %.2f m até %s (%s)" % [Vector2(from[next]) * CELL, rise, Vector2(next) * CELL, _floor(next).collider.name])
					next = from[next]
				break
	_check(escaped == Vector2.INF, "%s, nenhuma borda deixa sair do mapa, nem com saltos (%d pousos testados)" % [label, leaps])
	for place: Array in [["ao igarapé", STREAM], ["ao abrigo", SHELTER], ["ao mirante", LOOKOUT]]:
		_check(_reached.has(Vector2i((place[1] / CELL).round())), "%s, há caminho da queda %s" % [label, place[0]])
	var area := _reached.size() * CELL * CELL
	_check(area > 15000.0, "%s, a área livre é ampla (%.0f m²)" % [label, area])


func _floor(cell: Vector2i) -> Dictionary:
	if not _floors.has(cell):
		_floors[cell] = _ground_hit(Vector2(cell) * CELL)
	return _floors[cell]


## Há piso firme ali, ao alcance de um pulo, e o corpo cabe em cima dele?
func _can_stand(cell: Vector2i, from_height: float) -> bool:
	if _reached.has(cell):
		return false
	var hit := _floor(cell)
	if hit.is_empty() or hit.position.y - from_height > CLIMB:
		return false
	if not _fits.has(cell):
		var fits: bool = hit.normal.angle_to(Vector3.UP) <= deg_to_rad(46.0)
		if fits:
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = _probe
			query.collision_mask = 1
			query.transform.origin = hit.position + Vector3.UP * (_probe.height / 2.0 + 0.35)
			fits = _space.intersect_shape(query, 1).is_empty()
		_fits[cell] = fits
	return _fits[cell]


## Cada limite tem, em toda a extensão, um trecho com mais de 60 graus.
func _test_steepness() -> void:
	for side: Array in [
		["norte", Vector2(0, -1), 60.0, 85.0], ["leste", Vector2(1, 0), 62.0, 85.0],
		["oeste", Vector2(-1, 0), 62.0, 85.0], ["sul", Vector2(0, 1), 66.0, 79.0],
	]:
		var lowest := 90.0
		var where := 0.0
		for along in range(-70, 71):
			# A passagem para a região 2, coberta pelo túnel. Veja test_crossing.gd.
			if side[0] == "norte" and absf(along + 66.0) < 5.0:
				continue
			var steepest := 0.0
			var distance: float = side[2]
			while distance < side[3]:
				var p: Vector2 = side[1] * distance + (side[1] as Vector2).orthogonal().abs() * (along + 0.3)
				steepest = maxf(steepest, rad_to_deg(_ground_hit(p, "Ground").normal.angle_to(Vector3.UP)))
				distance += 0.2
			if steepest < lowest:
				lowest = steepest
				where = along
		_check(lowest > 60.0, "o limite %s tem mais de 60° (mínimo de %.0f°, na posição %.0f)" % [side[0], lowest, where])


## Anda de verdade, só com o comando de avançar, da queda ao abrigo.
func _test_walk() -> void:
	await _place(CLEARING)
	var steepest := 0.0
	var arrived := 0
	var clipped := 0
	Input.action_press("move_forward")
	Input.action_press("run")
	for goal in ROUTE:
		for i in 1500:
			var to := goal - _flat(_player.global_position)
			if to.length() < 1.0:
				arrived += 1
				break
			_rig().yaw = atan2(-to.x, -to.y)
			await physics_frame
			if _player.is_on_floor():
				steepest = maxf(steepest, rad_to_deg(_player.get_floor_normal().angle_to(Vector3.UP)))
			var camera := (_rig().get_node("Pitch/Arm/Camera") as Node3D).global_position
			if camera.y < _ground_hit(_flat(camera), "Ground").position.y:
				clipped += 1
	_release()
	_check(arrived == ROUTE.size(), "o personagem vai a pé da queda ao abrigo (%d de %d trechos)" % [arrived, ROUTE.size()])
	_check(steepest <= 30.0, "o caminho tem no máximo 30° (%.0f°)" % steepest)
	_check(clipped == 0, "a câmera nunca entra no chão")


## Atravessa a mata fechada, fora da trilha, com a câmera entre os troncos.
func _test_woods() -> void:
	var arm: SpringArm3D = _rig().get_node("Pitch/Arm")
	var inside := 0
	var jump := 0.0
	var moved := 0.0
	var shortened := 0
	for leg: Array in [[Vector2(20, -10), Vector2(50, -30)], [Vector2(50, -30), Vector2(40, 30)], [Vector2(-30, -30), Vector2(-60, -45)], [Vector2(-10, 60), Vector2(-60, 60)], [Vector2(55, 50), Vector2(50, 0)]]:
		await _place(leg[0])
		var from := _player.global_position
		var last: float = _rig()._length
		Input.action_press("move_forward")
		Input.action_press("run")
		for i in 420:
			var to: Vector2 = leg[1] - _flat(_player.global_position)
			_rig().yaw = atan2(-to.x, -to.y) + sin(i * 0.02) * 0.9
			await physics_frame
			await process_frame
			# O sinal sai antes do _process; por isso, lê a distância já corrigida.
			var length: float = _rig()._length
			jump = maxf(jump, length - last)
			shortened += int(length < last - 0.05)
			last = length
			var query := PhysicsPointQueryParameters3D.new()
			query.position = arm.global_transform * Vector3(0.0, 0.0, length)
			query.collision_mask = 1
			inside += int(not _space.intersect_point(query, 1).is_empty())
		_release()
		moved += from.distance_to(_player.global_position)
	_check(moved > 20.0, "anda pela mata fora da trilha (%.0f m)" % moved)
	_check(inside == 0 and shortened > 0, "a câmera desvia dos troncos e nunca fica dentro de um (encurtou %d vezes)" % shortened)
	_check(jump < 0.25, "a câmera se afasta aos poucos, sem saltos (até %.0f cm por quadro)" % (jump * 100.0))


## A água acompanha o leito: há fundo em todo o curso e margem dos dois lados.
func _test_water() -> void:
	var terrain := load("res://tools/build_terrain.gd")
	var line: PackedVector2Array = terrain._smooth(terrain.STREAM)
	var dry := 0
	var open := 0
	var shallowest := INF
	var deepest := 0.0
	var widest := 0.0
	var samples := 0
	for i in line.size() - 1:
		# Fora a nascente, sob o paredão, e a foz, dentro do dique.
		if line[i].y < -66.0 or line[i].y > 68.0:
			continue
		samples += 1
		var across := (line[i + 1] - line[i]).normalized().orthogonal()
		var middle := _water_depth(line[i])
		dry += int(middle <= 0.0)
		shallowest = minf(shallowest, middle)
		deepest = maxf(deepest, middle)
		var width := 0.0
		for side: float in [-1.0, 1.0]:
			var reach := 0.0
			while reach < 6.0 and _water_depth(line[i] + across * side * reach) > 0.0:
				reach += 0.1
			# Ali a fita precisa continuar, já sob o chão; se acabasse, haveria um vão.
			open += int(reach >= 6.0 or _water_depth(line[i] + across * side * reach) == -INF)
			width += reach
		widest = maxf(widest, width)
	_check(samples > 60 and dry == 0, "há água em todo o curso (de %.0f a %.0f cm no meio, em %d pontos)" % [shallowest * 100.0, deepest * 100.0, samples])
	_check(open == 0, "a água encosta nas duas margens, sem vãos (até %.1f m de largura)" % widest)
	var floating := 0
	for x in range(0, 51):
		for z in range(70, 96):
			floating += int(_water_depth(Vector2(x, z)) > 1.0)
	_check(floating == 0, "na foz, a água some no dique, sem sobrar no ar")


## Profundidade da água; negativa sob o chão e -INF onde não há superfície.
func _water_depth(p: Vector2) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 60, p.y), Vector3(p.x, -30, p.y), Wading.WATER_MASK)
	var hit := _space.intersect_ray(query)
	return -INF if hit.is_empty() else hit.position.y - _ground_hit(p, "Ground").position.y


## Atravessa o igarapé a pé, mais devagar, e tenta rastejar nele.
func _test_wading() -> void:
	var denied := [0]
	var count := func() -> void: denied[0] += 1
	_player.wading.crawl_denied.connect(count)
	var middle := Vector2(-8.5, 23.0)
	var across := Vector2(0.874, -0.485)
	var bank := middle - across * 6.0
	var yaw := atan2(-across.x, -across.y)
	await _place(bank, yaw)
	var fastest := 0.0
	var slowest := INF
	var deepest := 0.0
	var below := 0
	_rig().pitch = 0.6
	Input.action_press("move_forward")
	for i in 900:
		await physics_frame
		var speed := _flat(_player.velocity).length()
		if i > 60:
			fastest = maxf(fastest, speed)
			slowest = minf(slowest, speed)
		deepest = maxf(deepest, _player.wading.depth)
		var camera := (_rig().get_node("Pitch/Arm/Camera") as Node3D).global_position
		below += int(_water_depth(_flat(camera)) > 0.0 and camera.y < _ground_hit(_flat(camera), "Ground").position.y + _water_depth(_flat(camera)))
		if _flat(_player.global_position).distance_to(bank) > 12.0:
			break
	_release()
	_check(_flat(_player.global_position).distance_to(bank) > 12.0, "atravessa o igarapé a pé (até %.0f cm de água)" % (deepest * 100.0))
	_check(slowest < 1.0 and fastest > 1.4, "a água reduz a velocidade (de %.2f para %.2f m/s)" % [fastest, slowest])
	_check(below == 0, "a câmera não mergulha")

	await _place(middle, yaw)
	await _tap(&"crawl")
	_check(_player.posture.kind == Posture.Kind.STANDING and denied[0] == 1, "na água, não deita e avisa")

	# Rasteja da margem para a água.
	await _place(middle - across * 5.0, yaw)
	denied[0] = 0
	await _tap(&"crawl")
	await _wait(1.0)
	var lying := _player.posture.is_crawling()
	var wettest := 0.0
	Input.action_press("move_forward")
	for i in 1200:
		await physics_frame
		if not _player.posture.is_crawling():
			break
		var head := _player.global_position + (_player.get_node("Body") as PlayerBody).forward() * 0.52
		wettest = maxf(wettest, _water_depth(_flat(head)))
	_release()
	_check(lying and denied[0] == 1 and _player.posture.kind == Posture.Kind.STANDING and wettest < 0.12, "ao rastejar até a água, levanta-se antes de molhar o rosto (até %.0f cm)" % (wettest * 100.0))
	await _wait(1.5)
	_player.wading.crawl_denied.disconnect(count)


## Corre e pula contra os limites, com fôlego cheio, ao longo de cada um.
func _test_edges() -> void:
	var pushes: Array[Array] = []
	for along in range(-64, 69, 22):
		pushes.append(["norte", Vector2(along, -61), Vector2(0, -1)])
		pushes.append(["leste", Vector2(64, along * 0.85), Vector2(1, 0)])
		pushes.append(["oeste", Vector2(-65, along * 0.85), Vector2(-1, 0)])
	for along in range(-66, 69, 6):
		pushes.append(["sul", Vector2(along, 66), Vector2(0, 1)])
	for i in 5:
		pushes.append(["foz", Vector2(18.0 + i * 3.0, 67), Vector2(0, 1)])
	var jumps := [0]
	var count := func() -> void: jumps[0] += 1
	_player.jumped.connect(count)
	var held := 0
	var weak := 0
	for push in pushes:
		await _place(push[1])
		jumps[0] = 0
		_rig().yaw = atan2(-push[2].x, -push[2].y)
		Input.action_press("move_forward")
		Input.action_press("run")
		for i in 240:
			if i % 50 < 2:
				_player.stamina.value = _player.stamina.config.maximum
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			await physics_frame
		_release()
		held += int(_is_inside(push[0]))
		weak += int(jumps[0] < 3)
	_player.jumped.disconnect(count)
	_check(held == pushes.size(), "correr e pular não atravessa nenhum limite (%d de %d tentativas)" % [held, pushes.size()])
	_check(weak == 0, "em cada tentativa houve pulos de verdade")

	held = 0
	for i in 7:
		await _place(Vector2(17.0 + i * 2.2, 69.5), PI)
		await _tap(&"crawl")
		await _wait(1.0)
		Input.action_press("move_forward")
		await _wait(9.0)
		_release()
		held += int(_is_inside("foz, rastejando"))
	_check(held == 7, "rastejar entre as pedras da foz também não leva ao rio (%d de 7)" % held)


func _is_inside(side: String) -> bool:
	var p := _player.global_position
	if absf(p.x) > 80.0 or p.z < -77.0 or p.z > 78.0 or p.y < -3.0:
		print("    passou pelo limite %s, em %s" % [side, p])
		return false
	return true


func _test_slopes() -> void:
	for wanted: float in [15.0, 28.0]:
		var spot := _find_slope(wanted)
		if spot == Vector2.INF:
			_check(false, "existe uma ladeira de %d° para testar" % wanted)
			continue
		var uphill := -_flat(_ground_hit(spot).normal).normalized()
		await _place(spot)
		var before := _player.global_position
		await _wait(2.0)
		_check(_player.global_position.distance_to(before) < 0.03, "parado em %d°, não escorrega" % wanted)
		for side: Array in [["acima", uphill], ["abaixo", -uphill], ["ao lado", uphill.orthogonal()]]:
			await _pick(spot, side[1], "%s em %d°" % [side[0], wanted], &"")
		await _pick(spot, -uphill, "agachado, abaixo em %d°" % wanted, &"crouch")
		await _pick(spot, uphill, "rastejando para cima em %d°" % wanted, &"crawl")
		await _pick(spot, -uphill, "rastejando para baixo em %d°" % wanted, &"crawl")
		await _crawl(spot, uphill, wanted)


func _pick(spot: Vector2, direction: Vector2, label: String, posture: StringName) -> void:
	var at := spot + direction * 1.0
	_player.inventory.clear()
	var item: PickupItem = STONE.instantiate()
	item.position = _ground_hit(at).position + Vector3.UP * 0.04
	_main.add_child(item)
	await _place(spot, atan2(-direction.x, -direction.y))
	if posture:
		await _tap(posture)
		await _wait(1.2)
	var error := [9.0]
	var measure := func(taken: PickupItem) -> void:
		error[0] = (_player.find_child("Palm", true, false) as Node3D).global_position.distance_to(taken.global_position)
	_player.interactor.grabbed.connect(measure)
	await _tap(&"interact")
	await _wait(3.2)
	_player.interactor.grabbed.disconnect(measure)
	_check(not is_instance_valid(item) and error[0] < 0.08, "pega um item %s (mão a %.0f cm)" % [label, error[0] * 100.0])
	if is_instance_valid(item):
		item.free()


## Entre um tronco e uma pedra do igarapé, ele já ficou subindo e caindo sem parar.
func _test_notch() -> void:
	var way := Vector2(0.683941, -0.729537)
	await _place(Vector2(-6.898, 38.94), atan2(-way.x, -way.y))
	var rig: CameraRig = _player.get_node("CameraRig")
	var steps := 0
	Input.action_press("move_forward")
	for i in 420:
		var before := rig._step_offset
		await physics_frame
		steps += int(rig._step_offset < before - 0.005)
	_release()
	_check(steps <= 3, "contra o barranco e as pedras, não sobe e cai sem parar (%d degraus)" % steps)


func _crawl(spot: Vector2, direction: Vector2, slope: float) -> void:
	await _place(spot, atan2(-direction.x, -direction.y))
	await _tap(&"crawl")
	await _wait(1.2)
	var before := _player.global_position
	Input.action_press("move_forward")
	await _wait(2.0)
	_release()
	var moved := _player.global_position.distance_to(before)
	# A 30°, a velocidade projetada é de 0,27 m/s, menos a arrancada.
	_check(_player.posture.is_crawling() and moved > 0.4, "rasteja ladeira acima em %d° (%.2f m em 2 s, a partir de %s)" % [slope, moved, spot])


## Procura, na área alcançável, um trecho de inclinação regular.
func _find_slope(degrees: float) -> Vector2:
	for cell: Vector2i in _reached:
		var p := Vector2(cell) * CELL
		if absf(p.x) > 62.0 or absf(p.y) > 58.0:
			continue
		var even := true
		for offset: Vector2 in [Vector2.ZERO, Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:
			var hit := _ground_hit(p + offset)
			if absf(rad_to_deg(hit.normal.angle_to(Vector3.UP)) - degrees) > 3.5 or hit.collider.name != "Ground":
				even = false
				break
		if even:
			return p
	return Vector2.INF


## O primeiro sólido de cima para baixo; com only, ignora os outros corpos.
func _ground_hit(p: Vector2, only := "") -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80, p.y), Vector3(p.x, -30, p.y), 1)
	var hit := _space.intersect_ray(query)
	while only and not hit.is_empty() and hit.collider.name != only:
		query.exclude = query.exclude + [hit.rid]
		hit = _space.intersect_ray(query)
	return hit


func _place(p: Vector2, yaw := 0.0) -> void:
	_release()
	if _player.interactor.is_busy():
		_player.interactor.cancel()
	if _player.posture.is_low():
		_player.posture._set_kind(Posture.Kind.STANDING)
		_player.posture.transition_left = 0.0
	_player.global_position = _ground_hit(p).position + Vector3.UP * 0.02
	_player.velocity = Vector3.ZERO
	_player.stamina.value = _player.stamina.config.maximum
	_player.reset_physics_interpolation()
	(_player.get_node("Body") as Node3D).rotation = Vector3(0, yaw + PI - _player.rotation.y, 0)
	_rig().yaw = yaw
	_rig().pitch = -0.3
	await _wait(0.6)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame


func _release() -> void:
	for action: StringName in [&"move_forward", &"run", &"jump", &"crawl", &"interact"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await physics_frame


func _rig() -> CameraRig:
	return _player.get_node("CameraRig")


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
