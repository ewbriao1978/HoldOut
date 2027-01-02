class_name SearchPlane
extends Node3D
## O avião de busca que passa longe, ao sul, e não vê Arthur. Cruza o céu
## quando ele chega à elevação e é hora de olhar dali.

@export var objectives: ObjectiveManager
@export var player: Player
## De onde se vê o avião.
@export var lookout: Area3D
## O objetivo que pede essa cena, e o que Arthur fica sabendo no fim.
@export var objective := &"reach_lookout"
@export var fact := &"saw_plane"
## O trajeto, no mundo, e quanto dura, em segundos.
@export var from := Vector3(-175, 62, 105)
@export var to := Vector3(75, 74, 165)
@export var seconds := 17.0

## Partes do voo em que Arthur fala.
const HEARD := 0.1
const LOST := 0.8

var _time := -1.0
var _said := 0

@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	visible = false
	objectives.restored.connect(_stop)
	look_at_from_position(from, to)


func _physics_process(delta: float) -> void:
	if not is_flying():
		if objectives.state_of(objective) == ObjectiveManager.State.ACTIVE and lookout.overlaps_body(player) and player.is_settled():
			_start()
		return
	_time += delta
	var part := minf(_time / seconds, 1.0)
	global_position = from.lerp(to, part)
	if _said == 0 and part > HEARD:
		_said = 1
		player.notice.emit("NOTICE_PLANE_HEARD")
	elif _said == 1 and part > LOST:
		_said = 2
		player.notice.emit("NOTICE_PLANE_LOST")
	if part >= 1.0:
		_stop()
		objectives.learn(fact)


func is_flying() -> bool:
	return _time >= 0.0


func _start() -> void:
	_time = 0.0
	_said = 0
	global_position = from
	reset_physics_interpolation()
	visible = true
	_sound.play()


func _stop() -> void:
	_time = -1.0
	visible = false
	_sound.stop()
