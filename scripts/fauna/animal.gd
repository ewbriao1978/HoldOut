class_name Animal
extends Node3D
## Base dos bichos: percebe o personagem, dorme longe dele e acha o chão.
##
## Quatro vezes por segundo, confere se o personagem está perto. Longe dele,
## não processa mais nada. Nenhum bicho colide: ele se move por conta própria.

## Emitido quando o bicho começa a avisar que está incomodado.
signal warned
signal attacked
signal fled

const WORLD_MASK := 1
const PLAYER_GROUP := &"player"
const GROUP := &"animal"
## Grupo dos bichos que ferem.
const DANGER_GROUP := &"danger"
## Intervalo entre uma olhada e outra em volta.
const LOOK_SECONDS := 0.25
## Chuva mais fraca do que isto não incomoda ninguém.
const RAIN_FELT := 0.15

## Além destas distâncias, o corpo é refeito a cada 2 e a cada 3 instantes.
const HALF_RATE := 10.0
const THIRD_RATE := 18.0

const CAMP: CampConfig = preload("res://resources/camp/camp.tres")

@export var config: AnimalConfig
## Até onde o bicho fica ativo, em metros.
@export var active_distance := 32.0

var player: Player
var rain := 0.0
var is_night := false
var _random := RandomNumberGenerator.new()
var _space: PhysicsDirectSpaceState3D
## Tempo e instantes desde a última vez em que o corpo foi refeito.
var _unposed := 0.0
var _skipped := 0


func _ready() -> void:
	# O lugar dá a semente: cada bicho age diferente, mas sempre igual a si mesmo.
	_random.seed = hash(global_position.snapped(Vector3.ONE * 0.01))
	# Cada bicho começa em um instante diferente, para não pesarem juntos.
	_skipped = _random.randi() % 3
	_space = get_world_3d().direct_space_state
	add_to_group(GROUP)
	if config.attack:
		add_to_group(DANGER_GROUP)
	set_physics_process(false)
	_wake_up.call_deferred()


## Só começa a perceber o mundo depois de pronto e no lugar.
func _wake_up() -> void:
	_settle()
	var clock := Timer.new()
	clock.name = "Senses"
	clock.process_callback = Timer.TIMER_PROCESS_PHYSICS
	clock.wait_time = LOOK_SECONDS
	clock.timeout.connect(_look_around)
	add_child(clock)
	clock.start()
	_look_around()


## Acorda se o personagem estiver perto e dorme se ele for embora.
func _look_around() -> void:
	var someone: Player = get_tree().get_first_node_in_group(PLAYER_GROUP)
	var distance := INF if someone == null else global_position.distance_to(someone.global_position)
	if player == null and distance < active_distance:
		player = someone
		set_physics_process(true)
	elif player != null and distance > active_distance + 3.0:
		player = null
		_on_left()
		set_physics_process(false)
	elif player != null and config.attack:
		_mind_fire()


## Verdadeiro se há uma fogueira ou uma tocha acesa por perto dele.
func _fears_fire(at: Vector3) -> bool:
	return Campfire.nearest(get_tree(), at) < CAMP.scares or Torch.nearest(get_tree(), at) < CAMP.torch_scares


## O tempo e a hora, contados pelo nó Wildlife. Sem ele, é sempre dia seco.
func feel(new_rain: float, night: bool) -> void:
	rain = new_rain
	is_night = night


## Verdadeiro se é hora de a espécie estar ativa. A chuva conta mais que a hora.
func is_out() -> bool:
	if rain > RAIN_FELT:
		return config.out_in_rain
	return config.out_at_night if is_night else config.out_by_day


## Refazer todos os ossos é o que mais custa. De longe, basta de vez em quando.
## Devolve o tempo a animar agora, ou zero para pular este instante.
func _pose_time(delta: float) -> float:
	_unposed += delta
	_skipped += 1
	var distance := 0.0 if player == null else global_position.distance_to(player.global_position)
	var every := 1 if distance < HALF_RATE else (2 if distance < THIRD_RATE else 3)
	if _skipped < every:
		return 0.0
	var time := _unposed
	_unposed = 0.0
	_skipped = 0
	return time


## Prepara o bicho no lugar em que foi posto. As espécies substituem.
func _settle() -> void:
	pass


## Os perigosos se afastam do fogo. As espécies substituem.
func _mind_fire() -> void:
	pass


## O personagem foi embora: o bicho se acalma antes de dormir.
## Sem isso, ele voltaria já no meio do aviso e atacaria sem avisar de novo.
func _on_left() -> void:
	pass


## Distância na horizontal até os pés do personagem; INF se não houver perigo.
func _distance_to_player(from: Vector3) -> float:
	if player == null or player.health.is_dead or absf(player.global_position.y - from.y) > 2.0:
		return INF
	return Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()


## Altura do terreno naquele ponto, ignorando troncos, pedras e destroços.
func _ground(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.0, point + Vector3.DOWN * 6.0, WORLD_MASK)
	for i in 6:
		var hit := _space.intersect_ray(query)
		if hit.is_empty():
			break
		if hit.collider.name == &"Ground":
			return hit.position
		query.exclude = query.exclude + [hit.rid]
	return point


## Verdadeiro se houver um obstáculo naquela direção, na altura do bicho.
func _is_blocked(from: Vector3, direction: Vector3, reach: float) -> bool:
	var start := from + Vector3.UP * 0.12
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + direction * reach, WORLD_MASK))
	return not hit.is_empty() and hit.normal.angle_to(Vector3.UP) > 0.8


## Desvia aos poucos de troncos, pedras e água.
func _steer(from: Vector3, wanted: Vector3, reach: float) -> Vector3:
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var direction := wanted.rotated(Vector3.UP, turn)
		if not _is_blocked(from, direction, reach) and not _is_water(from + direction * reach):
			return direction
	return -wanted


func _is_water(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2.0, _ground(point), Wading.WATER_MASK)
	return not _space.intersect_ray(query).is_empty()
