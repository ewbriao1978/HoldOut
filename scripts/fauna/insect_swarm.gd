class_name InsectSwarm
extends Animal
## Um bando de insetos: libélulas, borboletas ou vaga-lumes.
##
## Um só nó desenha todos, com MultiMesh, e o shader bate as asas. Cada inseto
## voa até um ponto livre por perto, paira e escolhe outro. Fora da hora
## ou na chuva, o bando some aos poucos.

const WORLD_AND_WATER := 9
const FADE_SECONDS := 2.5

@export var count := 5
## Raio do passeio em volta do nó, em metros.
@export var radius := 4.0

var _places := PackedVector3Array()
var _goals := PackedVector3Array()
var _headings := PackedVector3Array()
var _speeds := PackedFloat32Array()
var _waits := PackedFloat32Array()
var _sizes := PackedFloat32Array()
var _time := 0.0
## De 0 (recolhidos) a 1 (voando).
var _shown := 0.0

@onready var _drawing: MultiMeshInstance3D = $Drawing


func _settle() -> void:
	var insects: InsectConfig = config
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = insects.shape()
	many.instance_count = count
	# Os insetos se mexem sem sair desta caixa; assim o motor não a recalcula.
	many.custom_aabb = AABB(Vector3(-radius, -3.0, -radius) * 1.2, Vector3(radius * 2.0, 8.0, radius * 2.0) * 1.2)
	_drawing.multimesh = many
	_drawing.material_override = insects.material
	for i in count:
		_places.append(_free_point(global_position + Vector3.UP * insects.lowest))
		_goals.append(_places[i])
		_headings.append(Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU))
		_speeds.append(0.0)
		_waits.append(_random.randf() * insects.hover_longest)
		_sizes.append(_random.randf_range(0.8, 1.2))
		many.set_instance_color(i, insects.tints[_random.randi() % insects.tints.size()].srgb_to_linear())
		many.set_instance_custom_data(i, Color(_random.randf(), _random.randf(), 0.0))
	_shown = 1.0 if is_out() else 0.0
	_draw()


## Desenha no ritmo da tela, e não no da física: são pequenos e rápidos.
func _process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	_shown = move_toward(_shown, 1.0 if is_out() else 0.0, delta / FADE_SECONDS)
	_drawing.visible = _shown > 0.0
	if not _drawing.visible:
		return
	# De longe, basta mexê-los de vez em quando, como os outros bichos.
	var time := _pose_time(delta)
	if time <= 0.0:
		return
	for i in count:
		_fly(i, time)
	_draw()


func _fly(i: int, delta: float) -> void:
	var insects: InsectConfig = config
	var to := _goals[i] - _places[i]
	var is_scared := _places[i].distance_to(player.global_position + Vector3.UP) < insects.notice_distance
	if to.length() < 0.05 or is_scared and _speeds[i] < insects.flee_speed * 0.5 and _waits[i] < insects.hover_shortest:
		_speeds[i] = move_toward(_speeds[i], 0.0, delta * 12.0)
		_waits[i] -= delta
		if _waits[i] <= 0.0 or is_scared:
			_goals[i] = _free_point(_places[i])
			_waits[i] = _random.randf_range(insects.hover_shortest, insects.hover_longest)
		return
	# Acelera na saída e freia na chegada.
	var top := insects.flee_speed if is_scared else insects.walk_speed
	_speeds[i] = move_toward(_speeds[i], minf(top, 0.3 + to.length() * 4.0), delta * 9.0)
	_headings[i] = BonePose.turn(_headings[i], to.normalized(), 1.0 - exp(-8.0 * delta))
	_places[i] += to.limit_length(_speeds[i] * delta)


## Um ponto do passeio que dê para alcançar em linha reta. Sem nenhum, fica.
func _free_point(from: Vector3) -> Vector3:
	var insects: InsectConfig = config
	for attempt in 4:
		var aside := Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU) * radius * sqrt(_random.randf())
		var top := global_position + aside + Vector3.UP * 3.0
		var below := _space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 8.0, WORLD_AND_WATER))
		if below.is_empty():
			continue
		var point: Vector3 = below.position + Vector3.UP * _random.randf_range(insects.lowest, insects.highest)
		if _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, point, WORLD_MASK)).is_empty():
			return point
	return from


func _draw() -> void:
	var insects: InsectConfig = config
	for i in count:
		var phase := i * 2.4
		var bob := Vector3(sin(_time * 1.7 + phase), sin(_time * 5.1 + phase) + 0.5 * sin(_time * 8.3 + phase), cos(_time * 1.3 + phase)) * insects.flutter
		var flat := Vector3(_headings[i].x, _headings[i].y * 0.35, _headings[i].z)
		var facing := BonePose.facing(flat, Vector3.UP).scaled(Vector3.ONE * _sizes[i] * maxf(_shown, 0.001))
		_drawing.multimesh.set_instance_transform(i, Transform3D(facing, _drawing.to_local(_places[i] + bob)))
