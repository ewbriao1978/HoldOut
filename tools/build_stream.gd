extends SceneTree
## Gera a água do igarapé e os seixos do leito em assets/water/stream.scn.
## Uso: godot --headless --path . --script res://tools/build_stream.gd
##
## Rode depois de mudar o terreno. A superfície é uma fita que acompanha o
## curso e passa por baixo das margens: a borda da água é onde o chão a corta.

const Terrain := preload("res://tools/build_terrain.gd")
const OUT := "res://assets/water/stream.scn"
## Metade da largura da fita e espaço entre os vértices, em metros.
const REACH := 5.5
const ACROSS := 0.5
const STEP := 1.0
## Comprimento de cada pedaço, para o Godot desenhar só os que aparecem.
const PIECE := 24
## A fita acaba quando o chão está esta altura acima da água.
const BURIED := 0.4
## Camada de física 4, "water". Nada colide com ela: serve para consultas.
const WATER_LAYER := 8
const PEBBLES := 9000

var _random := RandomNumberGenerator.new()
var _heights: PackedFloat32Array
var _stream: PackedVector2Array
var _scene := Node3D.new()
## Uma linha por passo ao longo do curso; cada vértice é nulo onde não há água.
var _rows: Array[Array] = []


func _initialize() -> void:
	_random.seed = 45
	_stream = Terrain._smooth(Terrain.STREAM)
	var terrain := (load("res://assets/terrain/terrain.scn") as PackedScene).instantiate()
	_heights = (terrain.get_node("Ground/Collision") as CollisionShape3D).shape.map_data
	terrain.free()

	_scene.name = "Stream"
	_trace()
	_add_surface()
	_add_pebbles()
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var packed := PackedScene.new()
	packed.pack(_scene)
	var error := ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)
	print("Igarapé salvo: %s, %d m, %d KB" % [error_string(error), _rows.size() * STEP, FileAccess.get_file_as_bytes(OUT).size() / 1024])
	_scene.free()
	quit(error)


## Percorre o curso e guarda só o trecho com água, do paredão ao dique.
func _trace() -> void:
	var length := 0.0
	for i in _stream.size() - 1:
		length += _stream[i].distance_to(_stream[i + 1])
	var last := _stream.size() - 1
	for i in ceili(length / STEP):
		var along := i * STEP / length
		var at := _point(along * last)
		var direction := (_point(minf(along * last + 0.6, last)) - _point(maxf(along * last - 0.6, 0.0))).normalized()
		var level: float = Terrain._stream_level(along)
		if level - _height(at) < -BURIED:
			# Rocha sobre o curso: antes da nascente, ignora; na foz, termina.
			if at.y > 0.0:
				break
			_rows.clear()
			continue
		var row: Array = []
		row.resize(roundi(REACH / ACROSS) * 2 + 1)
		var middle := row.size() / 2
		for side: int in [-1, 1]:
			for k in middle + 1:
				var p := at + direction.orthogonal() * side * k * ACROSS
				var depth := level - _height(p)
				row[middle + side * k] = {"point": Vector3(p.x, level, p.y), "depth": depth, "uv": Vector2(side * k * ACROSS, i * STEP)}
				if depth < -BURIED:
					break
		_rows.append(row)


func _point(index: float) -> Vector2:
	var i := mini(floori(index), _stream.size() - 2)
	return _stream[i].lerp(_stream[i + 1], index - i)


func _height(p: Vector2) -> float:
	return Terrain._height_on(_heights, p)


func _add_surface() -> void:
	var material: Material = load("res://resources/materials/water.tres")
	var faces := PackedVector3Array()
	for from in range(0, _rows.size() - 1, PIECE):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(from, mini(from + PIECE, _rows.size() - 1)):
			for k in _rows[i].size() - 1:
				var a: Variant = _rows[i][k]
				var b: Variant = _rows[i][k + 1]
				var c: Variant = _rows[i + 1][k]
				var d: Variant = _rows[i + 1][k + 1]
				for corners: Array in [[a, c, b], [b, c, d]]:
					if corners.has(null) or corners.all(func(v: Dictionary) -> bool: return v.depth < -0.1):
						continue
					var normal: Vector3 = (corners[2].point - corners[0].point).cross(corners[1].point - corners[0].point)
					if normal.y < 0.0:
						corners.reverse()
					for corner: Dictionary in corners:
						tool.set_uv(corner.uv)
						# A profundidade vai junto, para o shader não precisar medi-la.
						tool.set_uv2(Vector2(corner.depth, 0.0))
						tool.add_vertex(corner.point)
						faces.append(corner.point)
		tool.index()
		tool.generate_normals()
		var piece := MeshInstance3D.new()
		piece.name = "Water%d" % (from / PIECE)
		piece.mesh = tool.commit()
		piece.mesh.surface_set_material(0, material)
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(piece, _scene)

	var body := StaticBody3D.new()
	body.name = "Surface"
	body.collision_layer = WATER_LAYER
	body.collision_mask = 0
	_add(body, _scene)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	collision.shape = shape
	_add(collision, body)


## Seixos no leito e na beira, sem colisão: são menores que um passo.
func _add_pebbles() -> void:
	var blocks := {}
	for i in PEBBLES:
		var row: int = _random.randi_range(0, _rows.size() - 1)
		var middle: Dictionary = _rows[row][_rows[row].size() / 2]
		var p := Vector2(middle.point.x, middle.point.z) + Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.0, 3.6)
		# Muitos miúdos e poucos grandes.
		var size := lerpf(0.02, 0.14, pow(_random.randf(), 6.0))
		var turn := Basis.from_euler(Vector3(_random.randf_range(-0.3, 0.3), _random.randf() * TAU, _random.randf_range(-0.3, 0.3)))
		var shape := Vector3(_random.randf_range(0.7, 1.5), _random.randf_range(0.45, 0.75), 1.0) * size
		var tone := _random.randf_range(0.5, 1.15)
		blocks.get_or_add(row / PIECE, []).append([Transform3D(turn.scaled_local(shape), Vector3(p.x, _height(p) + size * -0.12, p.y)), Color(tone, tone * _random.randf_range(0.86, 0.96), tone * _random.randf_range(0.66, 0.88))])
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 9
	mesh.rings = 4
	mesh.material = load("res://resources/materials/pebble.tres")
	for block: int in blocks:
		var stones: Array = blocks[block]
		var center: Vector3 = (stones[0][0] as Transform3D).origin
		var buffer := PackedFloat32Array()
		for stone: Array in stones:
			var pose: Transform3D = stone[0]
			var b := pose.basis
			var o := pose.origin - center
			var tint: Color = stone[1]
			buffer.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, tint.r, tint.g, tint.b, 1.0])
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh
		multimesh.instance_count = stones.size()
		multimesh.buffer = buffer
		var instance := MultiMeshInstance3D.new()
		instance.name = "Pebbles%d" % block
		instance.multimesh = multimesh
		instance.position = center
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = 48.0
		_add(instance, _scene)


func _add(node: Node, parent: Node) -> void:
	parent.add_child(node)
	node.owner = _scene
