class_name PlayerBody
extends Node3D
## Aparência do personagem: giro do corpo, animações e som da respiração.

## Velocidades para as quais as passadas foram desenhadas (ver tools/).
const WALK_ANIMATION_SPEED := 1.5
const RUN_ANIMATION_SPEED := 4.5
const CROUCH_ANIMATION_SPEED := 1.0
const CRAWL_ANIMATION_SPEED := 0.5
const BLEND := 0.18
## Passagem entre em pé e agachado, em segundos.
const CROUCH_BLEND := 0.3
## Altura mínima da junta dos dedos do pé, em metros.
const TOE_CLEARANCE := 0.015
## Acima desta velocidade, o pouso segue direto para a passada.
const RUNNING_LANDING_SPEED := 2.0

var _one_shot_left := 0.0
var _step_offset := 0.0
var _blend := BLEND

@onready var _player: Player = owner
# Os filhos ficam prontos antes do pai; por isso a busca é direta, sem _player.stamina.
@onready var _stamina: Stamina = owner.get_node("Stamina")
@onready var _posture: Posture = owner.get_node("Posture")
@onready var _model: Node3D = $Model
@onready var _animation: AnimationPlayer = $Model.find_child("AnimationPlayer")
@onready var _skeleton: Skeleton3D = $Model.find_children("*", "Skeleton3D", true, false)[0]
@onready var _toes: Array[int] = [_skeleton.find_bone("LeftToes"), _skeleton.find_bone("RightToes")]
@onready var _breath: AudioStreamPlayer3D = $Breath
@onready var _denied_sound: AudioStreamPlayer3D = $DeniedSound


func _ready() -> void:
	_animation.mixer_applied.connect(_keep_feet_above_ground)
	_player.jump_started.connect(_on_jump_started)
	_player.jumped.connect(_on_jumped)
	_player.landed.connect(_on_landed)
	_player.jump_denied.connect(_on_jump_denied)
	_posture.changed.connect(_on_posture_changed)
	_stamina.tired_changed.connect(_on_tired_changed)
	_breath.finished.connect(_on_breath_finished)


func _process(delta: float) -> void:
	_one_shot_left -= delta
	# Desfaz aos poucos o salto de altura causado por um degrau.
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-14.0 * delta))
	position.y = _step_offset
	_update_animation()


## Gira o corpo aos poucos até a direção do movimento.
func face(direction: Vector3, turn_rate: float, delta: float) -> void:
	if direction.length() < 0.1:
		return
	var target := atan2(direction.x, direction.z)
	rotation.y = lerp_angle(rotation.y, target, 1.0 - exp(-turn_rate * delta))


## Direção para a qual o corpo aponta.
func forward() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))


## Inclina o corpo para acompanhar o terreno; usado ao rastejar.
func lean_on(floor_normal: Vector3, delta: float) -> void:
	rotation.x = lerp_angle(rotation.x, _slope_angle(floor_normal), 1.0 - exp(-8.0 * delta))


## Orientação que o corpo teria deitado neste piso, sem esperar o giro gradual.
func basis_on(floor_normal: Vector3) -> Basis:
	return Basis.from_euler(Vector3(_slope_angle(floor_normal), rotation.y, 0.0))


func _slope_angle(floor_normal: Vector3) -> float:
	return atan2(floor_normal.dot(forward()), floor_normal.y)


func absorb_step(rise: float) -> void:
	_step_offset -= rise


func _update_animation() -> void:
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if not _player.is_on_floor() and (_player.velocity.y > 0.5 or _player.velocity.y < -2.0):
		# Depois do pulo completo, ou ao cair de uma borda.
		if _animation.current_animation != "jump_flight":
			_one_shot_left = 0.0
			_play("fall", 1.0)
	elif _one_shot_left > 0.0:
		return
	elif _posture.is_crawling():
		# Negativa ao recuar: a animação toca de trás para a frente.
		var advance := _player.velocity.dot(forward())
		if absf(advance) < 0.05:
			_play("crawl_idle", 1.0)
		else:
			_play("crawl", advance / CRAWL_ANIMATION_SPEED)
	elif _posture.is_low():
		if speed < 0.15:
			_play("crouch_idle", 1.0)
		else:
			_play("crouch_walk", speed / CROUCH_ANIMATION_SPEED)
	elif speed < 0.15:
		_play("idle_tired" if _stamina.is_tired else "idle", 1.0)
	elif speed < (WALK_ANIMATION_SPEED + RUN_ANIMATION_SPEED) * 0.42:
		# A cadência acompanha a velocidade real, para o pé não deslizar.
		_play("walk", speed / WALK_ANIMATION_SPEED)
	else:
		_play("run", speed / RUN_ANIMATION_SPEED)


## Ao misturar duas animações, o pé pode descer abaixo do chão no caminho.
## O modelo sobe só o necessário, logo depois de a pose ser aplicada.
func _keep_feet_above_ground() -> void:
	var to_model := _model.global_transform.affine_inverse() * _skeleton.global_transform
	var lowest := TOE_CLEARANCE
	for toe in _toes:
		lowest = minf(lowest, (to_model * _skeleton.get_bone_global_pose(toe).origin).y)
	_model.position.y = TOE_CLEARANCE - lowest


func _play(animation: StringName, speed: float) -> void:
	_animation.speed_scale = speed
	if _animation.current_animation != animation:
		_animation.play(animation, _blend)
		_blend = BLEND


## Toca uma vez. Com seconds, ajusta o ritmo para durar esse tempo.
func _play_once(animation: StringName, seconds := 0.0, blend := 0.06) -> void:
	var length := _animation.get_animation(animation).length
	if seconds <= 0.0:
		seconds = length
	_animation.speed_scale = length / seconds
	_animation.play(animation, blend)
	_animation.seek(0.0)
	_one_shot_left = seconds


func _on_jump_started() -> void:
	_play_once("jump_windup", _player.config.jump_windup)


func _on_jumped() -> void:
	# O encolher das pernas acompanha a altura configurada para o pulo.
	_play_once("jump_flight", _player.jump_duration())


func _on_landed() -> void:
	_one_shot_left = 0.0
	if _posture.is_low():
		return
	if Vector2(_player.velocity.x, _player.velocity.z).length() < RUNNING_LANDING_SPEED:
		_play_once("land")


func _on_posture_changed(kind: Posture.Kind, previous: Posture.Kind) -> void:
	_one_shot_left = 0.0
	_blend = CROUCH_BLEND
	if kind == Posture.Kind.CRAWLING:
		_play_once("lie_down", _posture.config.lie_down_time, 0.2)
	elif previous == Posture.Kind.CRAWLING:
		_play_once("get_up", _posture.config.lie_down_time, 0.1)


func _on_jump_denied() -> void:
	_play_once("jump_denied")
	_denied_sound.play()


func _on_tired_changed(is_tired: bool) -> void:
	if is_tired and not _breath.playing:
		_breath.play()


func _on_breath_finished() -> void:
	# Repete só enquanto o cansaço durar, sem cortar a respiração no meio.
	if _stamina.is_tired:
		_breath.play()
