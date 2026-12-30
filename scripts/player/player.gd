class_name Player
extends CharacterBody3D
## Movimento do personagem: andar, correr, pular e subir degraus.
## A animação e a câmera ficam em nós filhos, com scripts próprios.

## Emitido quando o pulo é aceito e o corpo começa a agachar.
signal jump_started
## Emitido quando os pés saem do chão.
signal jumped
## Emitido quando o jogador pede um pulo e falta força.
signal jump_denied
signal landed

## Folga usada ao procurar um degrau à frente, em metros.
const STEP_PROBE := 0.06

@export var config: MovementConfig

var is_running := false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _time_off_floor := 0.0
var _denied_time_left := 0.0
## Tempo até o impulso; negativo quando não há pulo em preparo.
var _windup_left := -1.0

@onready var stamina: Stamina = $Stamina
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _body: PlayerBody = $Body
@onready var _capsule: CapsuleShape3D = $Collision.shape


func _physics_process(delta: float) -> void:
	_denied_time_left = maxf(_denied_time_left - delta, 0.0)
	var was_on_floor := is_on_floor()
	_time_off_floor = 0.0 if was_on_floor else _time_off_floor + delta
	if not was_on_floor:
		velocity.y -= _gravity * delta

	var direction := _wanted_direction()
	_update_running(direction, delta)
	if Input.is_action_just_pressed("jump"):
		_try_jump()
	_update_windup(delta)
	_accelerate(direction, delta)
	_climb_step(delta)
	move_and_slide()

	_body.face(direction, config.turn_rate, delta)
	if is_on_floor() and not was_on_floor and _time_off_floor > 0.2:
		landed.emit()


## Direção pedida pelo jogador, relativa à câmera e sem inclinação vertical.
func _wanted_direction() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return Basis(Vector3.UP, _camera_rig.yaw) * Vector3(input.x, 0.0, input.y)


func _update_running(direction: Vector3, delta: float) -> void:
	is_running = (
		Input.is_action_pressed("run")
		and direction.length() > 0.5
		and stamina.can_run()
		and _denied_time_left <= 0.0
	)
	if is_running and is_on_floor():
		stamina.spend_running(delta)


func _try_jump() -> void:
	# No ar, o pedido é ignorado: não é falta de força, é falta de chão.
	if _windup_left >= 0.0 or _time_off_floor > config.ledge_tolerance or velocity.y > 0.5:
		return
	if stamina.try_spend_jump():
		_windup_left = config.jump_windup
		jump_started.emit()
	else:
		_denied_time_left = config.denied_recovery
		jump_denied.emit()


## Conta o agachamento e aplica o impulso no fim dele.
func _update_windup(delta: float) -> void:
	if _windup_left < 0.0:
		return
	_windup_left -= delta
	if _windup_left < 0.0:
		velocity.y = sqrt(2.0 * _gravity * config.jump_height)
		_time_off_floor = config.ledge_tolerance + 1.0
		jumped.emit()


## Tempo no ar de um pulo em terreno plano, em segundos.
func jump_duration() -> float:
	return 2.0 * sqrt(2.0 * config.jump_height / _gravity)


func _accelerate(direction: Vector3, delta: float) -> void:
	var speed := config.run_speed if is_running else config.walk_speed
	if _denied_time_left > 0.0:
		speed *= 0.15
	speed *= _slope_factor(direction)

	var target := direction * speed
	var current := Vector3(velocity.x, 0.0, velocity.z)
	var rate := config.acceleration if target.length() > current.length() else config.deceleration
	if not is_on_floor():
		rate = config.air_acceleration
	current = current.move_toward(target, rate * delta)
	velocity.x = current.x
	velocity.z = current.z


## 1.0 no plano e nas descidas; menor quanto mais íngreme a subida.
func _slope_factor(direction: Vector3) -> float:
	if not is_on_floor() or direction.is_zero_approx():
		return 1.0
	var steepness := -direction.normalized().dot(get_floor_normal())
	return 1.0 - clampf(steepness, 0.0, 1.0) * config.uphill_slowdown


## Sobe degraus e raízes baixas. O Godot trata a quina como parede,
## então procuramos um piso logo à frente e erguemos o corpo até ele.
func _climb_step(delta: float) -> void:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length() < 0.001 or _time_off_floor > config.ledge_tolerance or velocity.y > 0.1:
		return
	if not test_move(global_transform, motion):
		return

	var ahead := motion.normalized() * (_capsule.radius + STEP_PROBE)
	var top := global_position + ahead + Vector3.UP * (config.max_step_height + 0.01)
	var query := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * config.max_step_height, collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.angle_to(Vector3.UP) > floor_max_angle:
		return

	var rise: float = hit.position.y - global_position.y + 0.005
	var raised := global_transform.translated(Vector3.UP * rise)
	if rise < 0.02 or test_move(global_transform, Vector3.UP * rise) or test_move(raised, motion):
		return
	global_position.y += rise
	velocity.y = 0.0
	_body.absorb_step(rise)
	_camera_rig.absorb_step(rise)
