extends SceneTree
## Gera o terreno da primeira área: relevo, colisão, cores do chão e rochas.
## Uso: godot --headless --path . --script res://tools/build_terrain.gd
##
## Norte é -Z e leste é +X. A área de jogo tem 150 x 150 m; em volta há mais
## 25 m só de cenário, para o jogador nunca ver o fim do mapa.

const OUT := "res://assets/terrain/"
const HALF := 100
const SIDE := HALF * 2 + 1
const CHUNK := 40
const PLAY_HALF := 75.0
const RIVER_LEVEL := -2.2
## Profundidade média do igarapé, em metros.
const STREAM_DEPTH := 0.3

## Curso do igarapé, da nascente no paredão até o rio.
const STREAM: Array[Vector2] = [
	Vector2(-57, -74), Vector2(-50, -54), Vector2(-40, -37), Vector2(-31, -19), Vector2(-25, 0),
	Vector2(-13, 15), Vector2(-3, 33), Vector2(13, 48), Vector2(21, 63), Vector2(26, 84),
]
## Trilha de animais: da clareira ao igarapé e, do outro lado, ao abrigo.
const TRAIL: Array[Vector2] = [
	Vector2(-42, 46), Vector2(-31, 36), Vector2(-20, 27), Vector2(-9, 21), Vector2(2, 12),
	Vector2(8, -6), Vector2(4, -26), Vector2(10, -46), Vector2(12, -60),
]
const CLEARING := Vector2(-42, 46)
const SHELTER := Vector2(12, -62)
const LOOKOUT := Vector2(-54, 0)
## Rasgo no paredão, junto da nascente e longe do abrigo: a passagem para a
## região 2. As pedras que o cobrem são o modelo crevice.
const CREVICE := Vector2(-66, -70)
const CREVICE_FLOOR := 6.7
## Caminho do avião entre as árvores: passa pelo mirante e acaba na clareira.
const CRASH: Array[Vector2] = [Vector2(-52, 8), Vector2(-45, 48)]

var _rolling := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _tint := FastNoiseLite.new()
var _stream: PackedVector2Array
var _trail: PackedVector2Array
var _heights := PackedFloat32Array()
## Alturas de antes do rasgo, nos pontos que ele mudou. A floresta é sorteada
## com elas: assim, mudar a fenda de lugar não muda as árvores.
var _wild := {}
var _colors := PackedColorArray()
var _random := RandomNumberGenerator.new()
var _scene := Node3D.new()


func _initialize() -> void:
	_random.seed = 21
	_setup_noise(_rolling, 5, 1.0 / 42.0, 3)
	_setup_noise(_detail, 9, 1.0 / 7.0, 2)
	_setup_noise(_tint, 14, 1.0 / 16.0, 3)
	_stream = _smooth(STREAM)
	_trail = _smooth(TRAIL)
	_build_heights()
	_build_colors()

	_scene.name = "Terrain"
	_scene.set_meta(&"wild_heights", _wild)
	_add_collision()
	_add_chunks()
	_add_boulders()
	var packed := PackedScene.new()
	packed.pack(_scene)
	var error := ResourceSaver.save(packed, OUT + "terrain.scn", ResourceSaver.FLAG_COMPRESS)
	print("Terreno salvo: %s" % error_string(error))
	_scene.free()
	quit(error)


func _setup_noise(noise: FastNoiseLite, noise_seed: int, frequency: float, octaves: int) -> void:
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = octaves


static func _smooth(points: Array[Vector2]) -> PackedVector2Array:
	var curve := Curve2D.new()
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -tangent, tangent)
	return curve.tessellate_even_length(4, 2.0)


## Distância até a linha (x) e posição ao longo dela, de 0 a 1 (y).
static func _along(line: PackedVector2Array, point: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	for i in line.size() - 1:
		var close := Geometry2D.get_closest_point_to_segment(point, line[i], line[i + 1])
		var distance := close.distance_to(point)
		if distance < best.x:
			var step := line[i].distance_to(close) / line[i].distance_to(line[i + 1])
			best = Vector2(distance, (i + step) / (line.size() - 1))
	return best


## Altura média do leito do igarapé, da nascente (0) ao rio (1).
static func _bed(along: float) -> float:
	return lerpf(5.6, -1.1, along)


## Altura da superfície do igarapé.
static func _stream_level(along: float) -> float:
	return _bed(along) + STREAM_DEPTH


## Altura exata em um ponto, no triângulo da malha. Para os outros geradores,
## que recebem a tabela de alturas já pronta.
static func _height_on(heights: PackedFloat32Array, p: Vector2) -> float:
	return _height_on_side(heights, SIDE, p)


## O mesmo, em um mapa quadrado de outro tamanho, centrado na origem.
static func _height_on_side(heights: PackedFloat32Array, side: int, p: Vector2) -> float:
	var c := (p + Vector2.ONE * ((side - 1) / 2.0)).clampf(0.0, side - 1.001)
	var i := Vector2i(c.floor())
	var f := c - Vector2(i)
	var corner := i.y * side + i.x
	var right := heights[corner + 1]
	var below := heights[corner + side]
	if f.x + f.y < 1.0:
		return heights[corner] + (right - heights[corner]) * f.x + (below - heights[corner]) * f.y
	var last := heights[corner + side + 1]
	return last + (below - last) * (1.0 - f.x) + (right - last) * (1.0 - f.y)


func _build_heights() -> void:
	_heights.resize(SIDE * SIDE)
	for row in SIDE:
		for column in SIDE:
			_heights[row * SIDE + column] = _height(Vector2(column - HALF, row - HALF))


func _height(p: Vector2) -> float:
	var stream := _along(_stream, p)
	var height := _land(p, stream)
	# O ressalto dos limites: nunca menos de 60 graus.
	var bounds := maxf(_north(p), maxf(_west(p), _east(p)))
	var south := p.y - _south_edge(p.x)
	if south >= 0.0:
		# Dique de pedra e, depois dele, o leito do rio e a outra margem.
		var levee := height + minf(south, 1.0) * (3.3 + _detail.get_noise_1d(p.x * 1.3) * 1.2)
		var far_bank := smoothstep(17.0, 26.0, south) * 11.0
		height = lerpf(levee, RIVER_LEVEL - 1.6, smoothstep(2.5, 7.0, south)) + far_bank
	var wild := height + bounds
	var carved := lerpf(wild, CREVICE_FLOOR, _crevice(p))
	if carved != wild:
		_wild[(int(p.y) + HALF) * SIDE + int(p.x) + HALF] = wild
	return carved


## Quanto este ponto fica dentro do rasgo, de 0 a 1. Ele acompanha as curvas do
## túnel até o fim do mapa: o teto é o modelo crevice.
func _crevice(p: Vector2) -> float:
	var deep := CREVICE.y - p.y
	var half := _passage_half(deep)
	return (1.0 - smoothstep(half, half + 1.0, absf(p.x - CREVICE.x - Passage.bend(deep)))) * smoothstep(-3.0, 0.0, deep)


## Nas curvas, o rasgo é mais largo.
static func _passage_half(deep: float) -> float:
	return 2.2 + 2.4 * smoothstep(8.0, 11.0, deep)


## Verdadeiro sobre a passagem e no chão que ela mudou.
static func _is_over_passage(p: Vector2, extra := 0.0) -> bool:
	var deep := CREVICE.y - p.y
	return deep > -3.0 and absf(p.x - CREVICE.x - Passage.bend(deep)) < _passage_half(deep) + 2.0 + extra


## Início do dique. Fica em metros inteiros, junto com a grade: assim o
## degrau cabe em uma só célula e continua íngreme.
func _south_edge(x: float) -> float:
	return PLAY_HALF - 1.0 + roundf(_rolling.get_noise_2d(x * 2.0, 500.0) * 6.0)


## O dique faz curvas: devolve a borda mais ao sul ou mais ao norte por perto.
func _edge_near(x: float, farthest: bool) -> float:
	var edge := _south_edge(roundf(x))
	for offset in [-2.0, -1.0, 1.0, 2.0]:
		var other := _south_edge(roundf(x) + offset)
		edge = maxf(edge, other) if farthest else minf(edge, other)
	return edge


## Relevo da área de jogo, sem os limites.
func _land(p: Vector2, stream: Vector2) -> float:
	var height := _hills(p)
	height = lerpf(_hills(CLEARING), height, smoothstep(9.0, 20.0, p.distance_to(CLEARING)))
	height = lerpf(_hills(SHELTER), height, smoothstep(6.0, 14.0, p.distance_to(SHELTER)))
	height += 5.0 * exp(-p.distance_squared_to(LOOKOUT) / (2.0 * 81.0))
	# Sulco aberto pela barriga do avião, no fim do caminho.
	var slide := _along(PackedVector2Array(CRASH), p)
	height -= 0.24 * exp(-slide.x * slide.x) * smoothstep(0.55, 0.75, slide.y)
	# Leito do igarapé: desce sempre, da nascente ao rio.
	var bed := _bed(stream.y)
	height = lerpf(bed + 1.3, height, smoothstep(6.0, 24.0, stream.x))
	height = lerpf(bed, height, smoothstep(1.2, 6.5, stream.x))
	return height + _detail.get_noise_2dv(p) * 0.16


func _hills(p: Vector2) -> float:
	return lerpf(7.6, 1.6, (p.y + PLAY_HALF) / (2.0 * PLAY_HALF)) + _rolling.get_noise_2dv(p) * 2.6


## Paredão arredondado, do tipo inselberg.
func _north(p: Vector2) -> float:
	var inside := -p.y - (PLAY_HALF - 5.0) + _rolling.get_noise_2d(p.x * 1.5, 0.0) * 5.0
	if inside <= 0.0:
		return 0.0
	return minf(inside, 6.0) * 3.0 + 11.0 * sqrt(clampf((inside - 6.0) / 20.0, 0.0, 1.0)) + _detail.get_noise_2dv(p) * minf(inside, 1.0)


func _west(p: Vector2) -> float:
	var inside := -p.x - (PLAY_HALF - 2.0) + _rolling.get_noise_2d(0.0, p.y * 1.5) * 4.0
	return minf(inside, 2.2) * 2.4 + maxf(inside - 2.2, 0.0) * 0.35 if inside > 0.0 else 0.0


func _east(p: Vector2) -> float:
	var inside := p.x - (PLAY_HALF - 3.0) + _rolling.get_noise_2d(900.0, p.y * 1.5) * 5.0
	return minf(inside, 4.0) * 2.3 + maxf(inside - 4.0, 0.0) * 0.6 if inside > 0.0 else 0.0


func _at(column: int, row: int) -> float:
	return _heights[clampi(row, 0, SIDE - 1) * SIDE + clampi(column, 0, SIDE - 1)]


func _normal(column: int, row: int) -> Vector3:
	var slope_x := _at(column - 1, row) - _at(column + 1, row)
	var slope_z := _at(column, row - 1) - _at(column, row + 1)
	return Vector3(slope_x, 2.0, slope_z).normalized()


## Altura interpolada, para apoiar as rochas.
func _ground(p: Vector2) -> float:
	var c := p + Vector2(HALF, HALF)
	var i := Vector2i(c.floor())
	var f := c - Vector2(i)
	return lerpf(lerpf(_at(i.x, i.y), _at(i.x + 1, i.y), f.x), lerpf(_at(i.x, i.y + 1), _at(i.x + 1, i.y + 1), f.x), f.y)


func _build_colors() -> void:
	_colors.resize(SIDE * SIDE)
	for row in SIDE:
		for column in SIDE:
			var p := Vector2(column - HALF, row - HALF)
			var stream := _along(_stream, p).x
			var steep := rad_to_deg(_normal(column, row).angle_to(Vector3.UP))
			var patches := _tint.get_noise_2dv(p)
			var soil := maxf(1.0 - smoothstep(2.0, 6.0, stream), (1.0 - smoothstep(0.1, 1.3, _along(_trail, p + Vector2(patches, -patches) * 2.5).x)) * 0.55)
			soil = maxf(soil, (1.0 - smoothstep(4.0, 13.0, p.distance_to(CLEARING))) * 0.55)
			var slide := _along(PackedVector2Array(CRASH), p + Vector2(patches, -patches))
			soil = maxf(soil, (1.0 - smoothstep(0.7, 2.4, slide.x)) * smoothstep(0.40, 0.65, slide.y))
			soil = clampf(maxf(soil, smoothstep(22.0, 36.0, steep) * 0.9) + patches * 0.5, 0.0, 1.0)
			var rock := smoothstep(38.0, 52.0, steep)
			var damp := maxf(1.0 - smoothstep(1.0, 4.5, stream), smoothstep(PLAY_HALF + 3.0, PLAY_HALF + 6.0, p.y) * 0.8)
			_colors[row * SIDE + column] = Color(soil, rock, clampf(0.5 + patches, 0.0, 1.0), damp)


func _add(node: Node, parent: Node) -> void:
	parent.add_child(node)
	node.owner = _scene


func _add_collision() -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = SIDE
	shape.map_depth = SIDE
	shape.map_data = _heights
	var body := StaticBody3D.new()
	body.name = "Ground"
	_add(body, _scene)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	_add(collision, body)


## Divide a malha em blocos, para o Godot desenhar só os que aparecem.
func _add_chunks() -> void:
	var material: Material = load("res://resources/materials/ground.tres")
	for chunk_z in range(0, HALF * 2, CHUNK):
		for chunk_x in range(0, HALF * 2, CHUNK):
			var instance := MeshInstance3D.new()
			instance.name = "Chunk_%d_%d" % [chunk_x / CHUNK, chunk_z / CHUNK]
			instance.mesh = _chunk_mesh(chunk_x, chunk_z)
			instance.mesh.surface_set_material(0, material)
			instance.position = Vector3(chunk_x - HALF, 0.0, chunk_z - HALF)
			_add(instance, _scene)


func _chunk_mesh(from_column: int, from_row: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for z in CHUNK + 1:
		for x in CHUNK + 1:
			vertices.append(Vector3(x, _at(from_column + x, from_row + z), z))
			normals.append(_normal(from_column + x, from_row + z))
			colors.append(_colors[(from_row + z) * SIDE + from_column + x])
	var side := CHUNK + 1
	for z in CHUNK:
		for x in CHUNK:
			var a := z * side + x
			# A mesma diagonal usada pela colisão: os pés tocam o chão visível.
			indices.append_array([a, a + 1, a + side, a + 1, a + side + 1, a + side])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_boulders() -> void:
	var meshes: Array[ArrayMesh] = []
	var shapes: Array[Shape3D] = []
	for i in 4:
		meshes.append(_boulder_mesh(30 + i))
		shapes.append(meshes[i].create_convex_shape(true, false))
	var body := StaticBody3D.new()
	body.name = "Boulders"
	_add(body, _scene)

	var spots: Array[Vector3] = [] # x, z e raio
	# Oeste: rochas ao pé do ressalto, com intervalos.
	var z := -66.0
	while z < 72.0:
		spots.append(Vector3(-71.5 + _random.randf_range(-1.2, 1.5), z, _random.randf_range(0.7, 1.7)))
		z += _random.randf_range(3.0, 8.0)
	# Sul: rochas encostadas no dique e algumas em cima.
	var x := -72.0
	while x < 72.0:
		if absf(x - 24.0) > 12.0:
			# Baixas o bastante para não virarem escada até o alto do dique.
			var radius := _random.randf_range(0.5, 1.15)
			spots.append(Vector3(x, _edge_near(x, false) - radius * 0.5, radius))
			if _random.randf() < 0.45:
				spots.append(Vector3(x + 1.6, _edge_near(x + 1.6, true) + 2.0, _random.randf_range(0.7, 1.2)))
		x += _random.randf_range(1.3, 3.4)
	# Foz do igarapé: o dique passa por ela, revestido de blocos. A água some
	# entre as pedras e reaparece no rio.
	for i in 3:
		spots.append(Vector3(24.0 + (i - 1) * 2.6, _edge_near(24.0, true) + 1.5 + (i % 2) * 0.4, 2.3))
	# Pedras caídas do paredão e em volta do futuro abrigo.
	for i in 16:
		var at := Vector2(_random.randf_range(-42.0, 68.0), _random.randf_range(-67.0, -61.0))
		if at.distance_to(SHELTER) > 6.0 and at.distance_to(SHELTER + Vector2(0, -5)) > 7.0:
			spots.append(Vector3(at.x, at.y, _random.randf_range(0.4, 1.8)))
	# Margens do igarapé, fora da travessia da trilha.
	for i in range(6, _stream.size() - 6, 3):
		var side := 1.0 if i % 2 else -1.0
		var normal := (_stream[i + 1] - _stream[i]).normalized().orthogonal()
		var at := _stream[i] + normal * side * _random.randf_range(1.6, 4.2)
		if _along(_trail, at).x > 3.0 and at.y < 66.0:
			spots.append(Vector3(at.x, at.y, _random.randf_range(0.25, 0.8)))

	for i in spots.size():
		var radius := spots[i].z
		var place := Vector2(spots[i].x, spots[i].y)
		var turn := Basis.from_euler(Vector3(_random.randf_range(-0.25, 0.25), _random.randf() * TAU, _random.randf_range(-0.25, 0.25)))
		var pose := Transform3D(turn.scaled(Vector3.ONE * radius), Vector3(place.x, _footing(place, radius) + radius * 0.3, place.y))
		var kind := i % meshes.size()
		var instance := MeshInstance3D.new()
		instance.name = "Rock%d" % i
		instance.mesh = meshes[kind]
		instance.transform = pose
		_add(instance, body)
		var collision := CollisionShape3D.new()
		collision.name = "RockShape%d" % i
		collision.shape = _scaled(shapes[kind], radius)
		collision.transform = Transform3D(turn, pose.origin)
		_add(collision, body)


## O ponto mais baixo sob a rocha, para ela nunca parecer pendurada.
func _footing(place: Vector2, radius: float) -> float:
	var lowest := _ground(place)
	for i in 8:
		lowest = minf(lowest, _ground(place + Vector2.from_angle(i * TAU / 8.0) * radius * 0.6))
	return lowest


## A física não aceita bem formas escaladas: a escala vai para os pontos.
func _scaled(shape: ConvexPolygonShape3D, factor: float) -> ConvexPolygonShape3D:
	var points := shape.points
	for i in points.size():
		points[i] *= factor
	var result := ConvexPolygonShape3D.new()
	result.points = points
	return result


## Esfera achatada e deformada, com faces largas como as de um bloco de granito.
func _boulder_mesh(noise_seed: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	_setup_noise(noise, noise_seed, 0.75, 3)
	var cuts: Array[Plane] = []
	for i in 9:
		cuts.append(Plane(Vector3(_random.randfn(), _random.randfn() * 0.8, _random.randfn()).normalized(), _random.randf_range(0.68, 0.9)))
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 28
	sphere.rings = 14
	var source := sphere.get_mesh_arrays()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for index: int in source[Mesh.ARRAY_INDEX]:
		var direction: Vector3 = (source[Mesh.ARRAY_VERTEX][index] as Vector3).snapped(Vector3.ONE * 0.0001)
		var point := direction
		for cut in cuts:
			var over := cut.distance_to(point)
			if over > 0.0:
				point -= cut.normal * over * 0.85
		point *= 1.0 + noise.get_noise_3dv(direction * 1.4) * 0.22
		point.y *= 0.8
		var moss := clampf(direction.y * 1.4 - 0.2 + noise.get_noise_3dv(direction * 5.0), 0.0, 1.0)
		tool.set_color(Color(0.85, 0.85, 0.82).lerp(Color(0.42, 0.56, 0.26), moss * 0.75))
		tool.add_vertex(point)
	tool.index()
	tool.generate_normals()
	tool.set_material(load("res://resources/materials/stone.tres"))
	return tool.commit()
