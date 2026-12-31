class_name CameraRig
extends Node3D
## Câmera em terceira pessoa, livre e levemente sobre o ombro.
##
## O SpringArm3D lança uma esfera da cabeça até a posição da câmera e
## encurta o braço quando encontra uma parede. Ele fica girado alguns
## graus para o lado: assim, a mesma verificação cobre a distância e o
## deslocamento do ombro, e a câmera nunca começa dentro de uma parede.

@export var config: CameraConfig

var yaw := 0.0
var pitch := deg_to_rad(-10.0)

var _step_offset := 0.0
var _height := 0.0
## Distância atual da câmera: encurta na hora e volta aos poucos.
var _length := 0.0

@onready var _player: Player = owner
@onready var _body: Node3D = owner.get_node("Body")
@onready var _posture: Posture = owner.get_node("Posture")
@onready var _interactor: Interactor = owner.get_node("Interactor")
@onready var _arm: SpringArm3D = $Pitch/Arm
@onready var _camera: Camera3D = $Pitch/Arm/Camera


func _ready() -> void:
	# Segue o jogador por conta própria, sem herdar o movimento dele.
	top_level = true
	yaw = _player.global_rotation.y
	var side_angle := atan2(config.shoulder_offset, config.distance)
	_arm.spring_length = Vector2(config.distance, config.shoulder_offset).length()
	_length = _arm.spring_length
	_arm.rotation.y = side_angle
	_camera.rotation.y = -side_angle
	_height = config.height
	global_position = _target_position()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(-event.screen_relative * config.mouse_sensitivity)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	# Com a bolsa aberta, o direcional é dela.
	var stick := Vector2.ZERO if _player.is_browsing else Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_look(-stick * config.stick_speed * delta)
	rotation = Vector3(0.0, yaw, 0.0)
	$Pitch.rotation.x = pitch

	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-9.0 * delta))
	var distance := config.pick_distance if _interactor.is_reaching() else config.distance
	var length := Vector2(distance, config.shoulder_offset).length()
	_arm.spring_length = lerpf(_arm.spring_length, length, 1.0 - exp(-4.0 * delta))
	_height = lerpf(_height, _posture_height(), 1.0 - exp(-config.height_rate * delta))
	global_position = global_position.lerp(_target_position(), 1.0 - exp(-config.follow_rate * delta))
	# O braço já pôs a câmera no ponto livre mais distante. Entre árvores, isso
	# a faria saltar para trás a cada tronco; por isso, a volta é gradual.
	var free := _arm.get_hit_length()
	_length = minf(free, lerpf(_length, free, 1.0 - exp(-config.return_rate * delta)))
	_camera.position.z = _length
	# Os shaders da mata deixam vazada a folhagem que taparia o personagem.
	RenderingServer.global_shader_parameter_set(&"player_focus", _target_position() + Vector3.DOWN * _height * 0.35)
	_body.visible = _length > config.hide_body_distance


## Recebe um giro em graus: x para os lados, y para cima e para baixo.
func _look(degrees: Vector2) -> void:
	yaw = wrapf(yaw + deg_to_rad(degrees.x), -PI, PI)
	pitch = clampf(
		pitch + deg_to_rad(degrees.y),
		-deg_to_rad(config.max_look_down),
		deg_to_rad(config.max_look_up)
	)


## Vai direto para trás do personagem, sem atravessar o mapa aos poucos.
func snap() -> void:
	_step_offset = 0.0
	_height = config.height
	rotation = Vector3(0.0, yaw, 0.0)
	global_position = _player.global_position + Vector3.UP * _height


func absorb_step(rise: float) -> void:
	_step_offset -= rise


func _posture_height() -> float:
	match _posture.kind:
		Posture.Kind.CROUCHING:
			return config.crouch_height
		Posture.Kind.CRAWLING:
			return config.crawl_height
	return config.height


func _target_position() -> Vector3:
	var feet := _player.get_global_transform_interpolated().origin
	return feet + Vector3.UP * (_height + _step_offset)
