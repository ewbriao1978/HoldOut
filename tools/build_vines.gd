extends SceneTree
## Põe cipós nas árvores já plantadas e grava assets/forest/vines.scn.
## Uso: godot --headless --path . --script res://tools/build_vines.gd
##
## Rode depois de build_forest.gd. Não muda a floresta: lê onde cada árvore
## está, acha a casca na malha do tronco e molda o cipó sobre ela. São três
## jeitos: o que sobe enrolado, o que pende e o que passa de uma árvore a outra.

const Terrain := preload("res://tools/build_terrain.gd")
const OUT := "res://assets/forest/vines.scn"
const FOREST := "res://assets/forest/forest.scn"
## Só onde o jogador chega perto.
const EDGE := 82.0
const BLOCK := 25.0
## Os blocos somem depois do fim gradual de vine.tres.
const SEEN_UNTIL := 62.0
## Parte das árvores de cada tipo que recebe um cipó enrolado e um pendente.
const SHARES := {"Angelim": Vector2(1.0, 1.0), "TallA": Vector2(0.34, 0.30), "TallB": Vector2(0.26, 0.22)}
const BRIDGES := 150
## Altura livre sob os cipós que cruzam o caminho.
const HEADROOM := 2.7
## Daqui se vê o avião de busca: nada pode cruzar o céu. Raio em metros.
const LOOKOUT := Vector3(-54, 0, 13)

var _random := RandomNumberGenerator.new()
var _heights: PackedFloat32Array
## Cada árvore: {place: Transform3D, mesh: TriangleMesh, kind: String}.
var _trees: Array[Dictionary] = []
var _cuts: Array[Vector2] = []
## Bloco: {"stems": SurfaceTool, "leaves": SurfaceTool, "count": vértices}.
var _blocks := {}


func _initialize() -> void:
	_random.seed = 21
	var terrain := (load("res://assets/terrain/terrain.scn") as PackedScene).instantiate()
	_heights = (terrain.get_node("Ground/Collision") as CollisionShape3D).shape.map_data
	terrain.free()
	_read_cuts()
	_read_trees()

	var made := Vector3i.ZERO
	for tree in _trees:
		var share: Vector2 = SHARES[tree.kind]
		if _random.randf() < share.x and _climb(tree):
			made.x += 1
		if _random.randf() < share.y and _is_sky_free(tree) and _hang(tree):
			made.y += 1
	var tries := 0
	while made.z < BRIDGES and tries < 80000:
		tries += 1
		if _bridge(_trees[_random.randi() % _trees.size()], _trees[_random.randi() % _trees.size()]):
			made.z += 1
	print("Enrolados %d, pendentes %d, entre árvores %d" % [made.x, made.y, made.z])
	quit(_save())


# --- Leitura da floresta -----------------------------------------------------

## As árvores marcadas a facão ficam sem cipó, para o corte se ver.
func _read_cuts() -> void:
	var state := (load("res://scenes/world/first_area.tscn") as PackedScene).get_state()
	for i in state.get_node_count():
		if not String(state.get_node_path(i)).begins_with("./Cuts/Cut") or state.get_node_instance(i) == null:
			continue
		for k in state.get_node_property_count(i):
			if state.get_node_property_name(i, k) == &"transform":
				var at: Vector3 = state.get_node_property_value(i, k).origin
				_cuts.append(Vector2(at.x, at.z))
	assert(_cuts.size() == 7)


func _read_trees() -> void:
	var forest := (load(FOREST) as PackedScene).instantiate()
	for kind: String in SHARES:
		var solid: TriangleMesh
		for block: MultiMeshInstance3D in forest.get_node(kind + "Wood").get_children():
			if solid == null:
				solid = block.multimesh.mesh.generate_triangle_mesh()
			# Sem janela, get_instance_transform não devolve nada; o buffer, sim.
			var b := block.multimesh.buffer
			for i in range(0, b.size(), 16):
				var turn := Basis(Vector3(b[i], b[i + 4], b[i + 8]), Vector3(b[i + 1], b[i + 5], b[i + 9]), Vector3(b[i + 2], b[i + 6], b[i + 10]))
				var at := Vector3(b[i + 3], b[i + 7], b[i + 11]) + block.position
				var flat := Vector2(at.x, at.z)
				if maxf(absf(at.x), absf(at.z)) > EDGE or flat.distance_to(Terrain.CREVICE) < 5.0 or Terrain._is_over_passage(flat, 1.0):
					continue
				if _cuts.any(func(cut: Vector2) -> bool: return cut.distance_to(flat) < 2.5):
					continue
				_trees.append({"place": Transform3D(turn, at), "mesh": solid, "kind": kind})
	forest.free()


func _is_sky_free(tree: Dictionary) -> bool:
	var at: Vector3 = tree.place.origin
	return Vector2(at.x, at.z).distance_to(Vector2(LOOKOUT.x, LOOKOUT.y)) > LOOKOUT.z


## Ponto na casca, na altura e na direção dadas. O raio sai do meio do tronco,
## que acima de 5 m se entorta: por isso o meio é achado aos poucos.
## Devolve {} se não houver casca por perto.
func _bark(tree: Dictionary, height: float, angle: float) -> Dictionary:
	var place: Transform3D = tree.place
	var size := place.basis.get_scale().x
	var middle := Vector3(0, minf(height / size, 4.0), 0)
	while true:
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var a: Dictionary = tree.mesh.intersect_ray(middle, axis)
			var b: Dictionary = tree.mesh.intersect_ray(middle, -axis)
			if a.is_empty() or b.is_empty() or a.position.distance_to(b.position) > 5.0:
				return {}
			middle = (a.position + b.position) / 2.0
		if middle.y >= height / size - 0.01:
			break
		middle.y = minf(middle.y + 1.0, height / size)
	var out := Vector3(cos(angle), 0, sin(angle))
	var hit: Dictionary = tree.mesh.intersect_ray(middle, out)
	if hit.is_empty():
		return {}
	return {"at": place * (hit.position as Vector3), "out": (place.basis * out).normalized()}


# --- Os três jeitos ----------------------------------------------------------

## Sobe enrolado no tronco, com folhas que aumentam para o alto.
func _climb(tree: Dictionary) -> bool:
	var giant: bool = tree.kind == "Angelim"
	var top := _random.randf_range(7.0, 11.0) if giant else _random.randf_range(4.5, 8.0)
	var radius := _random.randf_range(0.035, 0.06) if giant else _random.randf_range(0.018, 0.034)
	var start := _random.randf() * TAU
	if giant:
		start = _between_roots(tree)
	var turns := _random.randf_range(0.5, 1.3) * (1.0 if _random.randf() < 0.5 else -1.0) * (0.45 if giant else 1.0)
	var path: Array[Vector3] = []
	var steps := int(top / 0.22)
	for i in steps + 1:
		var height := top * i / steps
		# Entre as sapopemas do angelim, sobe reto.
		var turned := maxf(0.0, height - 3.4) / (top - 3.4) if giant else float(i) / steps
		var spot := _bark(tree, height, start + turned * turns * TAU + sin(height * 2.1 + start) * 0.18)
		if spot.is_empty():
			break
		path.append(spot.at + spot.out * radius * 0.75)
	if path.size() < 10:
		return false
	# Na encosta, a base acompanha o chão: nem flutua, nem some fundo na terra.
	while path.size() > 10 and path[0].y < _ground(path[0]):
		path.pop_front()
	path.push_front(Vector3(path[0].x, minf(path[0].y, _ground(path[0])) - 0.3, path[0].z))
	var block := _block(path[0])
	_tube(block, path, radius, 0.45)
	for i in range(8, path.size()):
		if _random.randf() < 0.16 + 0.4 * i / path.size():
			_leaf(block, path[i], _random.randf_range(0.3, 0.55))
	return true


## Sai do tronco, faz uma barriga no ar e cai quase até o chão.
func _hang(tree: Dictionary) -> bool:
	var from := _bark(tree, _random.randf_range(6.0, 9.0), _random.randf() * TAU)
	if from.is_empty():
		return false
	var block := _block(from.at)
	var radius := _random.randf_range(0.014, 0.03)
	for strand in _random.randi_range(1, 3):
		var out: Vector3 = (from.out as Vector3).rotated(Vector3.UP, _random.randf_range(-0.7, 0.7))
		var away := _random.randf_range(0.5, 1.5)
		var foot: Vector3 = from.at + out * away
		var end := _ground(foot) + _random.randf_range(0.5, 2.6)
		var fall: float = from.at.y - end
		if fall < 2.0:
			continue
		var phase := _random.randf() * TAU
		var path: Array[Vector3] = []
		for i in 25:
			var t := i / 24.0
			# Afasta-se depressa e depois só pende.
			var point: Vector3 = from.at - from.out * 0.05 + out * away * (1.0 - pow(1.0 - t, 4.0)) + Vector3.DOWN * fall * pow(t, 1.25)
			point += Vector3(sin(t * 8.0 + phase), 0, cos(t * 6.5 + phase)) * 0.09 * sin(PI * minf(1.0, t * 1.1))
			path.append(point)
		_tube(block, path, radius, 0.3)
		if _random.randf() < 0.5:
			for i in range(6, 24, 4):
				_leaf(block, path[i], _random.randf_range(0.22, 0.4))
	return true


## Passa de uma árvore a outra, com a curva de uma corda frouxa.
func _bridge(a: Dictionary, b: Dictionary) -> bool:
	var between: Vector3 = b.place.origin - a.place.origin
	var gap := Vector2(between.x, between.z).length()
	if gap < 3.0 or gap > 8.5 or not _is_sky_free(a) or not _is_sky_free(b):
		return false
	var from := _bark_towards(a, _random.randf_range(5.0, 9.0), between)
	var to := _bark_towards(b, _random.randf_range(4.5, 9.0), -between)
	if from.is_empty() or to.is_empty():
		return false
	var sag := gap * _random.randf_range(0.14, 0.38)
	var radius := _random.randf_range(0.016, 0.042)
	var path: Array[Vector3] = []
	for i in 25:
		var t := i / 24.0
		var point: Vector3 = (from.at - from.out * 0.05).lerp(to.at - to.out * 0.05, t)
		point.y -= sag * 4.0 * t * (1.0 - t)
		point += Vector3(sin(t * 9.0 + gap), cos(t * 7.0 + gap), cos(t * 8.0)) * 0.08 * sin(PI * t)
		if point.y < _ground(point) + HEADROOM:
			return false
		path.append(point)
	var block := _block(path[12])
	_tube(block, path, radius, 0.0)
	# Fios que caem da curva.
	for k in _random.randi_range(0, 3):
		var top := path[_random.randi_range(5, 19)]
		var length := minf(_random.randf_range(0.6, 2.6), top.y - _ground(top) - 1.6)
		if length < 0.5:
			continue
		var strand: Array[Vector3] = []
		for i in 9:
			strand.append(top + Vector3.DOWN * length * i / 8.0 + Vector3(sin(i * 0.9 + k), 0, cos(i * 0.8)) * 0.05 * i / 8.0)
		_tube(block, strand, radius * 0.45, 0.4)
		_leaf(block, strand[8], _random.randf_range(0.25, 0.4))
	for i in range(3, 23, 4):
		if _random.randf() < 0.45:
			_leaf(block, path[i], _random.randf_range(0.3, 0.55))
	return true


func _bark_towards(tree: Dictionary, height: float, way: Vector3) -> Dictionary:
	var local: Vector3 = tree.place.basis.inverse() * way
	return _bark(tree, height, atan2(local.z, local.x))


## O lado do angelim em que a casca fica mais para dentro, rente ao chão.
func _between_roots(tree: Dictionary) -> float:
	var best := 0.0
	var least := INF
	for k in 36:
		var spot := _bark(tree, 0.6, TAU * k / 36.0)
		if spot.is_empty():
			continue
		var reach: float = Vector2(spot.at.x, spot.at.z).distance_to(Vector2(tree.place.origin.x, tree.place.origin.z))
		if reach < least:
			least = reach
			best = TAU * k / 36.0
	return best


func _ground(at: Vector3) -> float:
	return Terrain._height_on(_heights, Vector2(at.x, at.z))


# --- Malha -------------------------------------------------------------------

func _block(at: Vector3) -> Dictionary:
	var key := Vector2i(floori(at.x / BLOCK), floori(at.z / BLOCK))
	if not _blocks.has(key):
		var stems := SurfaceTool.new()
		var leaves := SurfaceTool.new()
		stems.begin(Mesh.PRIMITIVE_TRIANGLES)
		leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
		var center := Vector3((key.x + 0.5) * BLOCK, 0.0, (key.y + 0.5) * BLOCK)
		_blocks[key] = {"stems": stems, "leaves": leaves, "count": 0, "leaf_count": 0, "center": center}
	return _blocks[key]


## taper: quanto afina até a ponta, de 0 a 1.
func _tube(block: Dictionary, path: Array[Vector3], radius: float, taper: float) -> void:
	const SIDES := 6
	var tool: SurfaceTool = block.stems
	var first: int = block.count
	var shade := _random.randf_range(0.7, 1.15)
	var color := Color(shade * 1.02, shade * 0.95, shade * 0.78)
	var side := Vector3.ZERO
	var along := 0.0
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		# O lado acompanha o do anel anterior: assim o tubo não se torce.
		side = (axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.BACK) if i == 0 else side - axis * side.dot(axis)).normalized()
		var front := axis.cross(side)
		if i > 0:
			along += path[i].distance_to(path[i - 1])
		var thick := radius * (1.0 - taper * i / path.size()) * (1.0 + 0.16 * sin(along * 5.0 + first))
		for k in SIDES + 1:
			var way := side * cos(TAU * k / SIDES) + front * sin(TAU * k / SIDES)
			tool.set_color(color)
			tool.set_normal(way)
			tool.set_tangent(Plane(axis, 1.0))
			tool.set_uv(Vector2(float(k) / SIDES, along * 1.4))
			tool.add_vertex(path[i] + way * thick - block.center)
	for i in path.size() - 1:
		for k in SIDES:
			var a := first + i * (SIDES + 1) + k
			var c := a + SIDES + 1
			# No Godot, a frente da face é a do sentido horário.
			for index in [a, c, a + 1, a + 1, c, c + 1]:
				tool.add_index(index)
	block.count += path.size() * (SIDES + 1)


## Dois planos cruzados, como nas copas.
func _leaf(block: Dictionary, at: Vector3, size: float) -> void:
	var tool: SurfaceTool = block.leaves
	var along := Vector3(_random.randf_range(-1, 1), _random.randf_range(-0.9, 0.5), _random.randf_range(-1, 1)).normalized()
	var across := along.cross(Vector3(_random.randf_range(-1, 1), 1.3, _random.randf_range(-1, 1))).normalized()
	var shade := _random.randf_range(0.7, 1.1)
	for way: Vector3 in [across, along.cross(across)]:
		var first: int = block.leaf_count
		for corner: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
			tool.set_color(Color(shade, shade, shade * 0.9))
			tool.set_normal(Vector3.UP)
			tool.set_uv(corner)
			tool.add_vertex(at + (way * (corner.x - 0.5) + along * (0.85 - corner.y)) * size - block.center)
		for index in [0, 1, 2, 0, 2, 3]:
			tool.add_index(first + index)
		block.leaf_count += 4


func _save() -> Error:
	var scene := Node3D.new()
	scene.name = "Vines"
	var triangles := 0
	for key: Vector2i in _blocks:
		var block: Dictionary = _blocks[key]
		var mesh: ArrayMesh = block.stems.commit()
		mesh.surface_set_material(0, load("res://resources/materials/vine.tres"))
		if block.leaf_count > 0:
			block.leaves.commit(mesh)
			mesh.surface_set_material(1, load("res://resources/materials/vine_leaf.tres"))
		var node := MeshInstance3D.new()
		node.name = "Block_%d_%d" % [key.x, key.y]
		node.mesh = mesh
		node.position = block.center
		node.visibility_range_end = SEEN_UNTIL
		# Fios finos quase não fazem sombra, e sombras custam caro.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scene.add_child(node)
		node.owner = scene
		triangles += mesh.get_faces().size() / 3
	var packed := PackedScene.new()
	packed.pack(scene)
	var error := ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)
	print("Cipós salvos: %s, %d blocos, %d triângulos, %d KB" % [error_string(error), _blocks.size(), triangles, FileAccess.get_file_as_bytes(OUT).size() / 1024])
	scene.free()
	return error
