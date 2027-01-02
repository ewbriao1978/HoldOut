extends SceneTree
## Gera o chão provisório da região 2: um pedaço pequeno, só para provar a
## travessia. A parte 2B-2 troca este mapa pelo definitivo.
## Uso: godot --headless --path . --script res://tools/build_second_area.gd
##
## O centro fica em ORIGIN, no mundo; aqui as contas são a partir dele.

const Terrain := preload("res://tools/build_terrain.gd")
const OUT := "res://assets/terrain/second_area.scn"
const ORIGIN := Vector2(-65, -184)
const HALF := 40
const SIDE := HALF * 2 + 1
const EDGE := 34.0
## Onde se cai do degrau. A altura é a do chão do túnel menos LEDGE.
const EXIT := Vector2(-1, 34.2)
const GROUND := 4.6
const POND := Vector2(-12, 12)
const POND_RADIUS := 5.0
const TREES := 70

var _noise := FastNoiseLite.new()
var _random := RandomNumberGenerator.new()
var _heights := PackedFloat32Array()
var _scene := Node3D.new()


func _initialize() -> void:
	_noise.seed = 8
	_noise.frequency = 1.0 / 30.0
	_random.seed = 5
	for row in SIDE:
		for column in SIDE:
			_heights.append(_height(Vector2(column - HALF, row - HALF)))
	_scene.name = "Terrain"
	_add_ground()
	_add_pond()
	_add_trees()
	var packed := PackedScene.new()
	packed.pack(_scene)
	var error := ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)
	print("Região 2 provisória: %s" % error_string(error))
	_scene.free()
	quit(error)


func _height(p: Vector2) -> float:
	# Plano em volta da chegada, onde estão os itens e o ponto salvo.
	var height := GROUND + _noise.get_noise_2dv(p) * 3.0 * smoothstep(12.0, 24.0, p.distance_to(EXIT))
	height -= 0.9 * (1.0 - smoothstep(1.5, POND_RADIUS, p.distance_to(POND)))
	var inside := maxf(maxf(absf(p.x) - EDGE, -p.y - EDGE), p.y - EXIT.y - 0.3) + _noise.get_noise_2dv(p * 4.0) * 1.5
	# Por baixo do túnel, o chão continua no nível da chegada.
	var deep: float = Terrain.CREVICE.y - (p.y + ORIGIN.y)
	var aside := absf(p.x + ORIGIN.x - Terrain.CREVICE.x - Passage.bend(deep))
	var open := (1.0 - smoothstep(2.6, 3.6, aside)) * smoothstep(EXIT.y - 3.0, EXIT.y - 1.0, p.y)
	return height + clampf(inside, 0.0, 6.0) * 3.0 * (1.0 - open)


func _at(column: int, row: int) -> float:
	return _heights[clampi(row, 0, SIDE - 1) * SIDE + clampi(column, 0, SIDE - 1)]


func _add(node: Node, parent: Node) -> void:
	parent.add_child(node, true)
	node.owner = _scene


func _body(title: String, shape: Shape3D, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	_add(body, _scene)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	_add(collision, body)
	return body


func _add_ground() -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = SIDE
	shape.map_depth = SIDE
	shape.map_data = _heights
	_body("Ground", shape, 1)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in SIDE:
		for column in SIDE:
			var normal := Vector3(_at(column - 1, row) - _at(column + 1, row), 2.0, _at(column, row - 1) - _at(column, row + 1)).normalized()
			var steep := rad_to_deg(normal.angle_to(Vector3.UP))
			tool.set_normal(normal)
			# Terra, pedra, tom e umidade, como em build_terrain.gd.
			tool.set_color(Color(smoothstep(22.0, 36.0, steep), smoothstep(38.0, 52.0, steep), 0.5, 0.0))
			tool.add_vertex(Vector3(column - HALF, _at(column, row), row - HALF))
	for row in SIDE - 1:
		for column in SIDE - 1:
			var a := row * SIDE + column
			for index in [a, a + 1, a + SIDE, a + 1, a + SIDE + 1, a + SIDE]:
				tool.add_index(index)
	var ground := MeshInstance3D.new()
	ground.name = "GroundMesh"
	ground.mesh = tool.commit()
	ground.mesh.surface_set_material(0, load("res://resources/materials/ground.tres"))
	_add(ground, _scene)


func _add_pond() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * POND_RADIUS * 2.0
	plane.material = load("res://resources/materials/river.tres")
	var level := Vector3(POND.x, Terrain._height_on_side(_heights, SIDE, POND) + 0.35, POND.y)
	var water := MeshInstance3D.new()
	water.name = "Pond"
	water.mesh = plane
	water.position = level
	_add(water, _scene)
	_body("Surface", plane.create_trimesh_shape(), 8).position = level


func _add_trees() -> void:
	var source := (load("res://assets/models/environment/tall_tree_b.glb") as PackedScene).instantiate()
	var shape: ConvexPolygonShape3D = source.find_children("*", "CollisionShape3D", true, false)[0].shape
	var trunks := StaticBody3D.new()
	trunks.name = "Trunks"
	_add(trunks, _scene)
	var buffer := PackedFloat32Array()
	var places: Array[Vector2] = []
	while places.size() < TREES:
		var p := Vector2(_random.randf_range(-EDGE, EDGE), _random.randf_range(-EDGE, EDGE - 2.0))
		if p.distance_to(EXIT) < 8.0 or p.distance_to(POND) < 7.0 or places.any(func(other: Vector2) -> bool: return other.distance_to(p) < 3.5):
			continue
		places.append(p)
		var turn := Basis(Vector3.UP, _random.randf() * TAU)
		var at := Vector3(p.x, Terrain._height_on_side(_heights, SIDE, p), p.y)
		buffer.append_array([turn.x.x, turn.y.x, turn.z.x, at.x, turn.x.y, turn.y.y, turn.z.y, at.y, turn.x.z, turn.y.z, turn.z.z, at.z, 1.1, 1.05, 0.95, 1.0])
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = Transform3D(turn, at)
		_add(collision, trunks)
	for part: Array in [["Wood", "trunk_near"], ["Leaves", "canopy_near"]]:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = (source.get_node(part[0]) as MeshInstance3D).mesh
		multi.instance_count = TREES
		multi.buffer = buffer
		var node := MultiMeshInstance3D.new()
		node.name = part[0]
		node.multimesh = multi
		node.material_override = load("res://resources/materials/%s.tres" % part[1])
		_add(node, _scene)
	source.free()
