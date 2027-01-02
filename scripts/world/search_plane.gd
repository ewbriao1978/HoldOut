class_name SearchPlane
extends Node3D
## O avião de busca que passa e não vê Arthur. Vem por cima da elevação e se
## afasta para o sul, sobre a clareira do acidente, no vão entre as árvores.
## Se ele não olhar para lá, o avião volta a passar: ninguém perde a cena.

@export var objectives: ObjectiveManager
@export var player: Player
## De onde se vê o avião.
@export var lookout: Area3D
## O objetivo que pede essa cena, e o que Arthur fica sabendo no fim.
@export var objective := &"reach_lookout"
@export var fact := &"saw_plane"
## Onde a mata se abre, vista da elevação, na direção da clareira do acidente.
@export var opening := Vector2(-51, 11)
## Quanto dura uma passagem, em segundos.
@export var seconds := 34.0
## Quanto tempo ele precisa ter o avião à vista, em segundos.
@export var needed := 1.5

## Altura acima de Arthur, e de onde até onde ele vai, em metros: começa atrás
## da elevação e some ao longe.
const HEIGHT := 78.0
const BEHIND := 52.0
const AHEAD := 215.0
## Parte do voo em que o avião cruza o vão entre as copas.
const GAP_FROM := 0.42
const GAP_TO := 0.64
## Até quantos radianos do centro do vão ainda se vê o céu.
const GAP_WIDTH := 0.16
const HEARD := 0.08
## Virado para o vão até este ângulo, a vista sobe sozinha até o céu. Radianos.
const FACING := 0.6
const VIEW_PITCH := 0.5
const VIEW_SPEED := 0.9
## Descanso entre uma passagem e outra, em segundos.
const PAUSE := 3.0

var _time := -1.0
var _seen := 0.0
var _rest := 0.0
var _has_warned := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
## De onde Arthur olha, sem os trancos do andar.
var _eye := Vector3.ZERO

@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	visible = false
	objectives.restored.connect(_reset)


## A cada quadro da tela, e não da física: assim o voo é contínuo.
func _process(delta: float) -> void:
	if not is_flying():
		_rest = maxf(_rest - delta, 0.0)
		if _rest <= 0.0 and objectives.state_of(objective) == ObjectiveManager.State.ACTIVE and lookout.overlaps_body(player) and player.is_settled():
			_start()
		return
	_time += delta
	var part := minf(_time / seconds, 1.0)
	# Até entrar no vão, acompanha o lugar de onde Arthur olha.
	if part < GAP_FROM:
		_eye = _eye.lerp(player.global_position, 1.0 - exp(-delta * 0.8))
		_aim()
	global_position = _from.lerp(_to, part)
	if not _has_warned and part > HEARD:
		_has_warned = true
		player.notice.emit("NOTICE_PLANE_HEARD")
	if part > HEARD and part < GAP_TO:
		_raise_view(delta)
	if part > GAP_FROM and part < GAP_TO and is_looked_at():
		_seen += delta
	if part < 1.0:
		return
	_stop()
	if _seen >= needed:
		player.notice.emit("NOTICE_PLANE_LOST")
		objectives.learn(fact)
	else:
		_rest = PAUSE
		player.notice.emit("NOTICE_PLANE_MISSED")


func is_flying() -> bool:
	return _time >= 0.0


## Verdadeiro com o avião dentro da tela e no vão entre as árvores.
func is_looked_at() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not camera.is_position_in_frustum(global_position):
		return false
	var way := Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z)
	return absf(way.angle_to(_gap_direction())) < GAP_WIDTH


## Ele continua a mandar na câmera: isto só ajuda quem já se virou para lá.
func _raise_view(delta: float) -> void:
	var view := player.view_direction()
	if absf(Vector2(view.x, view.z).angle_to(_gap_direction())) < FACING:
		player.raise_view(VIEW_PITCH, VIEW_SPEED * delta)


func _gap_direction() -> Vector2:
	return (opening - Vector2(player.global_position.x, player.global_position.z)).normalized()


func _aim() -> void:
	var way := (opening - Vector2(_eye.x, _eye.z)).normalized()
	var above := _eye + Vector3.UP * HEIGHT
	_from = above - Vector3(way.x, 0.0, way.y) * BEHIND
	_to = above + Vector3(way.x, 0.0, way.y) * AHEAD
	look_at_from_position(global_position, global_position + _to - _from)


func _start() -> void:
	_time = 0.0
	_seen = 0.0
	_has_warned = false
	_eye = player.global_position
	_aim()
	global_position = _from
	visible = true
	_sound.play()


func _stop() -> void:
	_time = -1.0
	visible = false
	_sound.stop()


func _reset() -> void:
	_stop()
	_rest = 0.0
