class_name Wounds
extends Node
## Marcas de ferimento no corpo. Cada uma é uma mancha desenhada pelo shader
## do personagem em um ponto da textura; as três últimas ficam visíveis.

const PARAMETERS: Array[StringName] = [&"wound_a", &"wound_b", &"wound_c"]
## Metade da largura da região usada para medir a escala da textura, em metros.
const PATCH := 0.05

## Intensidade da marca sob um curativo.
const DRESSED := 0.45

## Lado do último ferimento: 1 esquerdo, -1 direito.
var side := -1.0

var _count := 0
## As marcas à vista, na ordem dos parâmetros.
var _marks: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]

@onready var _mesh: MeshInstance3D = owner.get_node("Body/Model/Skeleton/Skeleton3D/Body")
@onready var _skeleton: Skeleton3D = _mesh.get_parent()
@onready var _health: Health = owner.get_node("Health")
@onready var _posture: Posture = owner.get_node("Posture")


func _ready() -> void:
	_health.hurt.connect(_on_hurt)
	_health.revived.connect(clear)


func clear() -> void:
	_count = 0
	for i in _marks.size():
		_set_mark(i, Vector4.ZERO)


## O curativo limpa o sangue; a marca só some depois.
func dress() -> void:
	for i in _marks.size():
		_set_mark(i, Vector4(_marks[i].x, _marks[i].y, _marks[i].z, minf(_marks[i].w, DRESSED)))


func save_state() -> Array:
	return _marks.map(func(mark: Vector4) -> Array: return [mark.x, mark.y, mark.z, mark.w])


func load_state(state: Array) -> void:
	for i in _marks.size():
		_set_mark(i, Vector4(state[i][0], state[i][1], state[i][2], state[i][3]))
		if _marks[i].w > 0.0:
			_count = i + 1


static func is_state(state: Variant) -> bool:
	return state is Array and state.size() == PARAMETERS.size() and state.all(func(mark: Variant) -> bool:
		return mark is Array and mark.size() == 4 and mark.all(func(number: Variant) -> bool: return number is float and is_finite(number)))


func _set_mark(index: int, mark: Vector4) -> void:
	_marks[index] = mark
	_mesh.set_instance_shader_parameter(PARAMETERS[index], mark)


## Os bichos do chão alcançam a canela; com o corpo deitado, o antebraço.
func _on_hurt(attack: Attack, from: Vector3) -> void:
	var body: PlayerBody = owner.get_node("Body")
	side = 1.0 if body.to_local(from).x > 0.0 else -1.0
	var prefix := "Left" if side > 0.0 else "Right"
	var limb := "LowerArm" if _posture.is_crawling() else "LowerLeg"
	var joint := _skeleton.get_bone_global_rest(_skeleton.find_bone(prefix + limb)).origin
	var end := _skeleton.get_bone_global_rest(_skeleton.find_bone(prefix + ("Hand" if limb == "LowerArm" else "Foot"))).origin
	# Um pouco para fora do osso, na pele ou na calça.
	var outward := Vector3.UP * 0.05 if limb == "LowerArm" else Vector3.BACK * 0.06
	var mark := _find_on_texture(joint.lerp(end, 0.45) + outward, attack.wound_size)
	_set_mark(_count % PARAMETERS.size(), mark)
	_count += 1


## Lugar na textura (xy), raio da mancha nela (z) e intensidade (w).
func _find_on_texture(point: Vector3, size: float) -> Vector4:
	var arrays := _mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var coordinates: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var nearest := 0
	for i in vertices.size():
		if vertices[i].distance_squared_to(point) < vertices[nearest].distance_squared_to(point):
			nearest = i
	# Compara distâncias no corpo e na textura, só dentro da mesma ilha.
	var ratios: Array[float] = []
	for i in vertices.size():
		var distance := vertices[i].distance_to(vertices[nearest])
		if distance > 0.005 and distance < PATCH:
			ratios.append(coordinates[i].distance_to(coordinates[nearest]) / distance)
	ratios.sort()
	var scale := 0.4 if ratios.is_empty() else ratios[ratios.size() / 3]
	return Vector4(coordinates[nearest].x, coordinates[nearest].y, size * scale, 1.0)
