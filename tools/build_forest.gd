extends SceneTree
## Distribui a floresta sobre o terreno e grava assets/forest/forest.scn.
## Uso: godot --headless --path . --script res://tools/build_forest.gd
##
## Rode depois de mudar o terreno (build_terrain.gd) ou os modelos
## (build_forest_models.py): as malhas ficam copiadas dentro da cena gerada.

const Terrain := preload("res://tools/build_terrain.gd")
const OUT := "res://assets/forest/forest.scn"
const MODELS := "res://assets/models/environment/%s.glb"
const MATERIALS := "res://resources/materials/%s.tres"
## A floresta passa da área de jogo, para esconder o fim do mapa.
const EDGE := 98.0
## Distâncias de troca; precisam combinar com os materiais *_near e *_far.
const NEAR_END := 44.0
const FAR_START := 36.0
const TREE_BLOCK := 25.0
const PLANT_BLOCK := 12.5
## Pontos que ficam livres, com o raio em metros. Os três últimos são itens.
const OPEN: Array[Vector3] = [
	Vector3(-42, 46, 11), Vector3(-45, 52, 9), Vector3(12, -62, 8), Vector3(12, -67, 7.5), Vector3(-54, 0, 6),
	Vector3(-39.5, 44, 1.2), Vector3(-14.5, 24.5, 1.2), Vector3(13, -61, 1.2),
]
const ITEMS_FROM := 5

var _random := RandomNumberGenerator.new()
var _patches := FastNoiseLite.new()
var _heights: PackedFloat32Array
var _stream: PackedVector2Array
var _trail: PackedVector2Array
## Troncos já plantados, em células de 4 m: Vector3(x, z, raio livre).
var _taken := {}
var _bodies := {}
var _shapes := {}
var _scene := Node3D.new()


func _initialize() -> void:
	_random.seed = 77
	_patches.seed = 3
	_patches.frequency = 1.0 / 14.0
	_stream = Terrain._smooth(Terrain.STREAM)
	_trail = Terrain._smooth(Terrain.TRAIL)
	var terrain := (load("res://assets/terrain/terrain.scn") as PackedScene).instantiate()
	_heights = (terrain.get_node("Ground/Collision") as CollisionShape3D).shape.map_data
	for index: int in terrain.get_meta(&"wild_heights"):
		_heights[index] = terrain.get_meta(&"wild_heights")[index]
	terrain.free()

	_scene.name = "Forest"
	# Das maiores para as menores: cada uma ocupa o espaço que sobrou.
	_plant("Angelim", "angelim", 28, 14.0, _giant_chance, Vector2(1.0, 1.0), Color(1.05, 0.80, 0.66), "canopy", 0.0)
	_plant("TallA", "tall_tree_a", 440, 3.1, _tree_chance, Vector2(0.85, 1.25), Color(1.0, 0.96, 0.88), "canopy")
	_plant("TallB", "tall_tree_b", 430, 2.6, _tree_chance, Vector2(0.8, 1.2), Color(1.25, 1.2, 1.08), "canopy")
	_plant("Crest", "tall_tree_b", 34, 3.4, _crest_chance, Vector2(0.7, 1.0), Color(1.25, 1.2, 1.08), "canopy", 0.12, Vector2(70, 82))
	_plant("Acai", "acai_tall", 85, 2.8, _acai_chance, Vector2(0.85, 1.15), Color(1.1, 1.08, 1.0), "palm")
	_plant("Paxiuba", "paxiuba", 75, 2.3, _paxiuba_chance, Vector2(0.85, 1.2), Color(0.95, 0.9, 0.82), "palm")
	_plant("Slender", "slender_tree", 560, 1.5, _slender_chance, Vector2(0.7, 1.3), Color(1.15, 1.1, 1.0), "canopy")
	_scatter("Shrubs", "shrub", 3500, _shrub_chance, Vector2(0.6, 1.25), 52.0, "shrub", 0.2)
	_scatter("BroadPlants", "broad_plant", 4900, _damp_chance, Vector2(0.6, 1.2), 42.0, "broad_leaf", 0.35)
	_scatter("Ferns", "fern", 7500, _damp_chance, Vector2(0.55, 1.15), 36.0, "fern", 0.6)
	_scatter("Seedlings", "seedling", 16200, _seedling_chance, Vector2(0.6, 1.6), 30.0, "seedling", 0.5)

	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var packed := PackedScene.new()
	packed.pack(_scene)
	var error := ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)
	print("Floresta salva: %s, %d KB" % [error_string(error), FileAccess.get_file_as_bytes(OUT).size() / 1024])
	_scene.free()
	quit(error)


# --- Onde cada planta cresce -------------------------------------------------
# Cada regra devolve a chance, de 0 a 1, de a planta vingar naquele ponto.

func _giant_chance(p: Vector2) -> float:
	if _slope(p) > 24.0 or _distance_to_trail(p) < 4.5 or _to_stream(p) < 9.0 or not _is_open(p, 6.0):
		return 0.0
	# A mata alta do mapa: a leste do igarapé e ao norte.
	return 1.0 if p.x > 0.0 and p.y < 30.0 else 0.35


## Fileira no alto do dique, fora do alcance do jogador.
func _crest_chance(p: Vector2) -> float:
	var behind := p.y - Terrain.PLAY_HALF
	return 1.0 if behind > -4.0 and _slope(p) < 35.0 and _height(p) > _height(Vector2(p.x, 66.0)) + 2.0 else 0.0


func _tree_chance(p: Vector2) -> float:
	if _slope(p) > 34.0 or _distance_to_trail(p) < 2.2 or _to_stream(p) < 4.0 or not _is_open(p, 1.5):
		return 0.0
	return clampf(0.75 + _patches.get_noise_2dv(p) * 0.8, 0.1, 1.0)


func _slender_chance(p: Vector2) -> float:
	if _slope(p) > 36.0 or _distance_to_trail(p) < 1.6 or _to_stream(p) < 3.0 or not _is_open(p, 0.5):
		return 0.0
	# O alto do dique recebe mais, para quebrar a linha de pedra.
	return 1.0 if _on_levee(p) else 0.45


func _acai_chance(p: Vector2) -> float:
	var stream := _to_stream(p)
	if _slope(p) > 26.0 or _distance_to_trail(p) < 2.6 or stream < 3.2 or not _is_open(p, 1.5):
		return 0.0
	var grove := 1.0 - smoothstep(10.0, 24.0, p.distance_to(Vector2(24, 4)))
	return maxf(grove, 1.0 - smoothstep(5.0, 13.0, stream))


func _paxiuba_chance(p: Vector2) -> float:
	var stream := _to_stream(p)
	if _slope(p) > 28.0 or _distance_to_trail(p) < 2.2 or stream < 3.2 or not _is_open(p, 1.0):
		return 0.0
	return 1.0 - smoothstep(6.0, 26.0, stream) * 0.9


func _shrub_chance(p: Vector2) -> float:
	if _on_levee(p):
		return 1.0
	if _slope(p) > 45.0 or _distance_to_trail(p) < 1.7 or _to_stream(p) < 2.8 or not _is_open(p, 0.0):
		return 0.0
	return clampf(0.35 + _patches.get_noise_2dv(p) * 1.5, 0.03, 1.0)


func _damp_chance(p: Vector2) -> float:
	if _on_levee(p):
		return 1.0
	if _slope(p) > 50.0 or _distance_to_trail(p) < 1.0 or _to_stream(p) < 1.7 or not _is_open(p, -3.0):
		return 0.0
	var damp := 1.0 - smoothstep(3.0, 20.0, _to_stream(p))
	return clampf(damp * 0.8 + 0.12 + _patches.get_noise_2dv(p + Vector2(300, 0)) * 1.3, 0.02, 1.0)


func _seedling_chance(p: Vector2) -> float:
	if _slope(p) > 45.0 or _distance_to_trail(p) < 0.6 or _to_stream(p) < 1.6 or not _is_open(p, -5.0):
		return 0.0
	return clampf(0.55 + _patches.get_noise_2dv(p + Vector2(0, 300)) * 1.2, 0.05, 1.0)


## Longe das áreas abertas e, para as árvores, do rasgo do avião? extra soma folga; os itens mantêm a deles.
func _is_open(p: Vector2, extra: float) -> bool:
	if extra > 0.0 and Terrain._along(PackedVector2Array(Terrain.CRASH), p).x < 4.0 + extra * 0.5:
		return false
	for i in OPEN.size():
		var free := OPEN[i].z + (maxf(extra, 0.0) if i >= ITEMS_FROM else extra)
		if p.distance_to(Vector2(OPEN[i].x, OPEN[i].y)) < free:
			return false
	return true


## A face e o alto do dique do sul, que lembram um muro sem plantas.
func _on_levee(p: Vector2) -> bool:
	return p.y > 68.0 and p.y < 80.0 and _height(p) > Terrain.RIVER_LEVEL + 1.0 and (_slope(p) > 45.0 or _slope(p + Vector2(0, -1.5)) > 45.0)


func _to_stream(p: Vector2) -> float:
	return Terrain._along(_stream, p).x


## A trilha desenhada é curva; quem anda corta em linha reta entre os pontos.
func _distance_to_trail(p: Vector2) -> float:
	var straight := Terrain._along(PackedVector2Array(Terrain.TRAIL), p).x
	return minf(Terrain._along(_trail, p).x, straight)


# --- Terreno -----------------------------------------------------------------

func _height(p: Vector2) -> float:
	return Terrain._height_on(_heights, p)


func _normal(p: Vector2) -> Vector3:
	return Vector3(_height(p - Vector2(0.5, 0)) - _height(p + Vector2(0.5, 0)), 1.0, _height(p - Vector2(0, 0.5)) - _height(p + Vector2(0, 0.5))).normalized()


func _slope(p: Vector2) -> float:
	return rad_to_deg(_normal(p).angle_to(Vector3.UP))


# --- Plantio -----------------------------------------------------------------

func _random_point() -> Vector2:
	return Vector2(_random.randf_range(-EDGE, EDGE), _random.randf_range(-EDGE, EDGE))


func _is_under_water(p: Vector2) -> bool:
	var stream := Terrain._along(_stream, p)
	if stream.x < 6.0 and _height(p) < Terrain._stream_level(stream.y) + 0.03:
		return true
	return _height(p) < Terrain.RIVER_LEVEL + 0.3


## Árvores: guardam distância umas das outras e têm colisão no tronco.
func _plant(label: String, model: String, count: int, gap: float, chance: Callable, sizes: Vector2, tint: Color, foliage: String, variation := 0.12, rows := Vector2(-EDGE, EDGE)) -> void:
	var places: Array[Transform3D] = []
	var tries := 0
	while places.size() < count and tries < count * 60:
		tries += 1
		var p := Vector2(_random.randf_range(-EDGE, EDGE), _random.randf_range(rows.x, rows.y))
		if _is_under_water(p) or _random.randf() > chance.call(p) or _is_crowded(p, gap):
			continue
		var cell := Vector2i((p / 4.0).floor())
		_taken.get_or_add(cell, []).append(Vector3(p.x, p.y, gap))
		# Tamanhos em passos, para árvores iguais dividirem a mesma colisão.
		var size := snappedf(_random.randf_range(sizes.x, sizes.y), 0.05)
		var turn := Basis(Vector3.UP, _random.randf() * TAU)
		places.append(Transform3D(turn.scaled(Vector3.ONE * size), Vector3(p.x, _height(p), p.y)))
	print("%-12s %d de %d" % [label, places.size(), count])

	var source := (load(MODELS % model) as PackedScene).instantiate()
	var colors := _tints(places.size(), tint, variation)
	var greens := _tints(places.size(), Color.WHITE, 0.22)
	var far_from := FAR_START - TREE_BLOCK * 0.75
	for i in range(places.size() - 1, -1, -1):
		if _in_crevice(places[i].origin):
			places.remove_at(i)
			colors.remove_at(i)
			greens.remove_at(i)
	_blocks(label + "Wood", _mesh(source, "Wood"), "trunk_near", places, colors, TREE_BLOCK, 0.0, NEAR_END + 22.0, true)
	_blocks(label + "Leaves", _mesh(source, "Leaves"), foliage + "_near", places, greens, TREE_BLOCK, 0.0, NEAR_END + 22.0, true)
	_blocks(label + "WoodFar", _mesh(source, "WoodFar"), "trunk_far", places, colors, TREE_BLOCK, far_from, 0.0, false)
	_blocks(label + "LeavesFar", _mesh(source, "LeavesFar"), foliage + "_far", places, greens, TREE_BLOCK, far_from, 0.0, true)
	for place in places:
		_add_collision(model, source, place)
	source.free()


## Plantas baixas: sem colisão, e algumas podem nascer juntas.
func _scatter(label: String, model: String, count: int, chance: Callable, sizes: Vector2, seen_until: float, material: String, lean: float) -> void:
	var places: Array[Transform3D] = []
	var tries := 0
	while places.size() < count and tries < count * 40:
		tries += 1
		var p := _random_point()
		# Um quarto das tentativas vai para o dique, que é estreito.
		if tries % 4 == 0:
			p.y = _random.randf_range(68.0, 80.0)
		if _is_under_water(p) or _random.randf() > chance.call(p) or _is_crowded(p, 0.2):
			continue
		var up := Vector3.UP.lerp(_normal(p), lean).normalized()
		var turn := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _random.randf() * TAU)
		places.append(Transform3D(turn.scaled(Vector3.ONE * _random.randf_range(sizes.x, sizes.y)), Vector3(p.x, _height(p), p.y)))
	print("%-12s %d de %d" % [label, places.size(), count])

	var source := (load(MODELS % model) as PackedScene).instantiate()
	var greens := _tints(places.size(), Color.WHITE, 0.25)
	# Dentro da fenda não há luz para planta nenhuma. Tira depois do sorteio,
	# para o resto da mata não mudar.
	for i in range(places.size() - 1, -1, -1):
		var at := places[i].origin
		if _in_crevice(at):
			places.remove_at(i)
			greens.remove_at(i)
	_blocks(label, _mesh(source, "Leaves"), material, places, greens, PLANT_BLOCK, 0.0, seen_until + 10.0, false)
	source.free()


## Na passagem e no chão que ela mudou.
func _in_crevice(at: Vector3) -> bool:
	return absf(at.x - Terrain.CREVICE.x) < 4.2 and at.z < Terrain.CREVICE.y + 3.0


func _is_crowded(p: Vector2, gap: float) -> bool:
	var cell := Vector2i((p / 4.0).floor())
	var reach := 4
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			for other: Vector3 in _taken.get(cell + Vector2i(x, y), []):
				var both := maxf(gap, other.z) if gap > 0.5 and other.z < 5.0 else (gap if other.z < 5.0 else 2.6)
				if p.distance_to(Vector2(other.x, other.y)) < both:
					return true
	return false


func _tints(count: int, base: Color, variation: float) -> PackedColorArray:
	var colors := PackedColorArray()
	for i in count:
		var light := _random.randf_range(1.0 - variation, 1.0 + variation)
		# Do verde-azulado ao amarelado.
		var warm := _random.randf_range(-variation, variation) * 0.6
		colors.append(Color(base.r * (light + warm), base.g * light, base.b * (light - warm)))
	return colors


func _mesh(source: Node, part: String) -> Mesh:
	return (source.get_node(part) as MeshInstance3D).mesh


## Agrupa as plantas em quadrados: o Godot só desenha os que aparecem.
func _blocks(label: String, mesh: Mesh, material: String, places: Array[Transform3D], colors: PackedColorArray, size: float, from: float, to: float, shadow: bool) -> void:
	var groups := {}
	for i in places.size():
		var key := Vector2i(floori(places[i].origin.x / size), floori(places[i].origin.z / size))
		groups.get_or_add(key, []).append(i)
	var parent := Node3D.new()
	parent.name = label
	_add(parent, _scene)
	for key: Vector2i in groups:
		var members: Array = groups[key]
		var center := Vector3((key.x + 0.5) * size, places[members[0]].origin.y, (key.y + 0.5) * size)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = mesh
		multi.instance_count = members.size()
		# Sem janela, set_instance_transform não grava nada; o buffer, sim.
		var buffer := PackedFloat32Array()
		for i: int in members:
			var b := places[i].basis
			var o := places[i].origin - center
			var c := colors[i]
			buffer.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, c.r, c.g, c.b, 1.0])
		multi.buffer = buffer
		var node := MultiMeshInstance3D.new()
		node.name = "Block_%d_%d" % [key.x, key.y]
		node.multimesh = multi
		node.material_override = load(MATERIALS % material)
		node.position = center
		node.visibility_range_begin = from
		node.visibility_range_end = to
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(node, parent)


## Copia as peças de colisão do modelo. A física não aceita bem formas
## escaladas: a escala vai para os pontos.
func _add_collision(model: String, source: Node, place: Transform3D) -> void:
	var size := place.basis.get_scale().x
	var key := "%s %.2f" % [model, size]
	if not _shapes.has(key):
		var list: Array[ConvexPolygonShape3D] = []
		for part: CollisionShape3D in source.find_children("*", "CollisionShape3D", true, false):
			var points := (part.shape as ConvexPolygonShape3D).points
			var local: Transform3D = (part.get_parent() as Node3D).transform * part.transform
			for i in points.size():
				points[i] = local * points[i] * size
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			list.append(shape)
		assert(not list.is_empty())
		_shapes[key] = list
	var block := Vector2i(floori(place.origin.x / TREE_BLOCK), floori(place.origin.z / TREE_BLOCK))
	if not _bodies.has(block):
		var body := StaticBody3D.new()
		body.name = "Trunks_%d_%d" % [block.x, block.y]
		_add(body, _scene)
		_bodies[block] = body
	for shape: ConvexPolygonShape3D in _shapes[key]:
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = Transform3D(place.basis.orthonormalized(), place.origin)
		_add(collision, _bodies[block])


func _add(node: Node, parent: Node) -> void:
	parent.add_child(node, true)
	node.owner = _scene
