class_name Goliath
extends Animal
## Aranha-golias. Passeia perto da toca; incomodada, ergue as patas da
## frente e chia. Morde só quem encosta e depois se esconde na toca.
##
## As patas ficam plantadas no chão. Quando uma fica para trás, dá um passo,
## em dois grupos de quatro que se alternam, como nas aranhas reais.

enum State { RESTING, WANDERING, WARNING, LUNGING, FLEEING, HIDING }

## Comprimento das três partes da perna no modelo, em metros.
const FEMUR := 0.0475
const TIBIA := 0.054
const FOOT := 0.056
## Direção de cada pata, em graus, a partir da frente; depois espelhada.
const ANGLES: Array[float] = [32.0, 68.0, 108.0, 148.0]
const REACHES: Array[float] = [0.150, 0.135, 0.130, 0.150]
const BODY_HEIGHT := 0.036
const STEP_SECONDS := 0.13
const STEP_AT := 0.035
const LUNGE_SECONDS := 0.16
const LUNGE := 0.26
const ROAM := 1.6
## Tempo escondida depois de fugir, em segundos.
const HIDE_SECONDS := 20.0

var state := State.RESTING

var _place := Vector3.ZERO
var _home := Vector3.ZERO
var _heading := Vector3.FORWARD
var _up := Vector3.UP
var _goal := Vector3.ZERO
var _wait := 1.0
var _warning_time := 0.0
var _calm_time := 0.0
var _lunge_time := 0.0
var _lunge_from := Vector3.ZERO
var _lunge_to := Vector3.ZERO
var _pause := 0.0
## De 0 (andando) a 1 (patas da frente erguidas).
var _rear := 0.0
## De 0 (na superfície) a 1 (dentro da toca).
var _hidden := 0.0
var _feet: Array[Vector3] = []
var _step_from: Array[Vector3] = []
## Andamento do passo de cada pata, de 0 a 1; 1 é a pata no chão.
var _step: Array[float] = []
var _time := 0.0

@onready var _skeleton: Skeleton3D = $Model.find_children("*", "Skeleton3D", true, false)[0]
@onready var _hiss: AudioStreamPlayer3D = $Hiss
@onready var _body_bone := _skeleton.find_bone("Body")
@onready var _fangs: Array[int] = [_skeleton.find_bone("FangL"), _skeleton.find_bone("FangR")]
@onready var _legs: Array[Array] = _find_legs()


func _find_legs() -> Array[Array]:
	var legs: Array[Array] = []
	for leg in 8:
		legs.append([_skeleton.find_bone("L%dA" % leg), _skeleton.find_bone("L%dB" % leg), _skeleton.find_bone("L%dC" % leg)])
	return legs


func _settle() -> void:
	_home = _ground(global_position)
	_heading = -global_basis.z
	_place = _ground(_home + _heading * 0.45)
	($Burrow as Node3D).global_position = _home
	for leg in 8:
		var foot := _ground(_place + _foot_offset(leg))
		_feet.append(foot)
		_step_from.append(foot)
		_step.append(1.0)
	_pose(0.0)


func _physics_process(delta: float) -> void:
	_time += delta
	_pause = maxf(_pause - delta, 0.0)
	var distance := _distance_to_player(_place)
	match state:
		State.RESTING, State.WANDERING:
			if distance < config.notice_distance:
				_start_warning()
			else:
				_wander(delta)
		State.WARNING:
			_warn(distance, delta)
		State.LUNGING:
			_lunge(distance, delta)
		State.FLEEING:
			_flee(delta)
		State.HIDING:
			_hide(delta)
	_rear = move_toward(_rear, 1.0 if state == State.WARNING or state == State.LUNGING else 0.0, delta / 0.25)
	_hidden = move_toward(_hidden, 1.0 if state == State.HIDING else 0.0, delta / 0.5)
	_walk_feet(delta)
	_pose(delta)


## Anda um pouco, para bastante. É assim que uma caranguejeira passa a noite.
func _wander(delta: float) -> void:
	if state == State.RESTING:
		_wait -= delta
		if _wait <= 0.0:
			_goal = _home + Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU) * _random.randf_range(0.5, ROAM)
			state = State.WANDERING
	elif _go_to(_goal, config.walk_speed, delta) or _is_blocked(_place, _heading, 0.25):
		state = State.RESTING
		_wait = _random.randf_range(2.0, 7.0)


func _on_left() -> void:
	if state == State.WARNING or state == State.LUNGING:
		state = State.RESTING
		_wait = 2.0


## Fica na toca enquanto houver fogo por perto.
func _mind_fire() -> void:
	if state == State.LUNGING or not _fears_fire(_place):
		return
	if state != State.HIDING:
		state = State.FLEEING
	_wait = maxf(_wait, 3.0)


func _start_warning() -> void:
	state = State.WARNING
	_warning_time = 0.0
	_calm_time = 0.0
	_hiss.play()
	warned.emit()


func _warn(distance: float, delta: float) -> void:
	_warning_time += delta
	if distance < INF:
		_face(player.global_position - _place, 6.0, delta)
	_calm_time = _calm_time + delta if distance > config.calm_distance else 0.0
	if not _hiss.playing and distance < config.calm_distance:
		_hiss.play()
	if _calm_time > 2.0:
		state = State.RESTING
		_wait = 2.0
	elif distance < config.attack_distance and _warning_time > config.warning_seconds and _pause <= 0.0:
		state = State.LUNGING
		_lunge_time = 0.0
		_lunge_from = _place
		_lunge_to = _ground(_place + _heading * minf(LUNGE, maxf(distance - 0.12, 0.0)))
		attacked.emit()


func _lunge(distance: float, delta: float) -> void:
	_lunge_time += delta
	_place = _lunge_from.lerp(_lunge_to, minf(_lunge_time / LUNGE_SECONDS, 1.0))
	if _lunge_time < LUNGE_SECONDS:
		return
	if distance < config.attack_distance:
		player.health.take(config.attack, _place + Vector3.UP * 0.06)
	_pause = config.attack_pause
	state = State.FLEEING
	fled.emit()


func _flee(delta: float) -> void:
	if _go_to(_home, config.flee_speed, delta):
		state = State.HIDING
		_wait = HIDE_SECONDS


func _hide(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and _distance_to_player(_home) > config.calm_distance:
		state = State.RESTING
		_wait = 3.0


## Anda até o ponto. Devolve verdadeiro ao chegar.
func _go_to(goal: Vector3, speed: float, delta: float) -> bool:
	var to := goal - _place
	to.y = 0.0
	if to.length() < 0.04:
		return true
	_face(to, 5.0 if speed < 0.5 else 14.0, delta)
	# Só avança para onde aponta: gira primeiro, anda depois.
	var ahead := maxf(_heading.dot(to.normalized()), 0.0)
	_place = _ground(_place + _heading * minf(speed * ahead * delta, to.length()))
	return false


func _face(direction: Vector3, rate: float, delta: float) -> void:
	direction.y = 0.0
	if direction.length() > 0.01:
		var turn := _heading.signed_angle_to(direction, Vector3.UP)
		_heading = _heading.rotated(Vector3.UP, clampf(turn, -rate * delta, rate * delta)).normalized()


func _foot_offset(leg: int) -> Vector3:
	var side := 1.0 if leg < 4 else -1.0
	return _heading.rotated(Vector3.UP, -side * deg_to_rad(ANGLES[leg % 4])) * REACHES[leg % 4]


## Grupo da pata: vizinhas nunca pisam juntas.
func _group(leg: int) -> int:
	return (leg % 4 + leg / 4) % 2


func _walk_feet(delta: float) -> void:
	var stepping := [false, false]
	for leg in 8:
		if _step[leg] < 1.0:
			stepping[_group(leg)] = true
	for leg in 8:
		var wanted := _place + _foot_offset(leg)
		if _step[leg] >= 1.0:
			var error := Vector2(_feet[leg].x - wanted.x, _feet[leg].z - wanted.z).length()
			if error > STEP_AT and not stepping[1 - _group(leg)]:
				_step[leg] = 0.0
				_step_from[leg] = _feet[leg]
				stepping[_group(leg)] = true
		if _step[leg] < 1.0:
			var hurry := 2.2 if state == State.FLEEING or state == State.LUNGING else 1.0
			_step[leg] = minf(_step[leg] + delta / STEP_SECONDS * hurry, 1.0)
			# Pisa um pouco à frente, para onde o corpo vai estar.
			var ahead := _heading * (0.028 if state != State.WARNING and state != State.RESTING else 0.0)
			var landing := _ground(wanted + ahead)
			_feet[leg] = _step_from[leg].lerp(landing, _step[leg]) + Vector3.UP * sin(_step[leg] * PI) * 0.022


func _pose(_delta: float) -> void:
	# O corpo acompanha a inclinação do chão entre as patas.
	var front := _ground(_place + _heading * 0.10)
	var back := _ground(_place - _heading * 0.10)
	var forward := (front - back).normalized()
	var facing := Basis.looking_at(forward, Vector3.UP)
	facing = facing * Basis(Vector3.RIGHT, 0.55 * smoothstep(0.0, 1.0, _rear))
	var sway := sin(_time * 9.0) * 0.0012
	var center := _place + Vector3.UP * (BODY_HEIGHT + sway + 0.014 * _rear - 0.17 * _hidden)
	var body := Transform3D(facing, center)
	var to_skeleton := _skeleton.global_transform.affine_inverse()
	_skeleton.set_bone_pose_position(_body_bone, to_skeleton * (body * _skeleton.get_bone_rest(_body_bone).origin))
	_skeleton.set_bone_pose_rotation(_body_bone, (to_skeleton.basis * facing * _skeleton.get_bone_rest(_body_bone).basis).get_rotation_quaternion())
	for leg in 8:
		_pose_leg(leg, body, to_skeleton)
	for fang in _fangs:
		var rest := _skeleton.get_bone_rest(fang)
		_skeleton.set_bone_pose_rotation(fang, (rest.basis * Basis(Vector3.RIGHT, -0.9 * _rear)).get_rotation_quaternion())


## Três partes: o pé chega inclinado ao chão, e as outras duas fecham o arco.
func _pose_leg(leg: int, body: Transform3D, to_skeleton: Transform3D) -> void:
	var side := 1.0 if leg < 4 else -1.0
	var row := leg % 4
	var hip := body * Vector3(side * 0.017, 0.0, -0.030 + row * 0.0125)
	var foot := _feet[leg].lerp(_place + _foot_offset(leg) * 0.45 + Vector3.DOWN * 0.16, _hidden)
	if row < 2 and _rear > 0.0:
		# Patas da frente erguidas, tremendo de leve.
		var tremor := sin(_time * 23.0 + leg) * 0.004
		var raised := body * Vector3(side * (0.055 + row * 0.055), 0.085 - row * 0.030 + tremor, -0.105 + row * 0.035)
		foot = foot.lerp(raised, smoothstep(0.0, 1.0, _rear))
	var outward := foot - hip
	var flat := Vector3(outward.x, 0.0, outward.z).normalized()
	var ankle := foot + (Vector3.UP * 0.80 - flat * 0.60).normalized() * FOOT
	if row < 2:
		ankle = ankle.lerp(foot - (outward.normalized() + Vector3.DOWN * 0.25).normalized() * FOOT, _rear)
	var reach := ankle - hip
	var length := clampf(reach.length(), 0.012, (FEMUR + TIBIA) * 0.995)
	ankle = hip + reach.normalized() * length
	var along := reach.normalized()
	var up := (Vector3.UP - along * along.y).normalized()
	var angle := acos(clampf((FEMUR * FEMUR + length * length - TIBIA * TIBIA) / (2.0 * FEMUR * length), -1.0, 1.0))
	var knee := hip + (along * cos(angle) + up * sin(angle)) * FEMUR
	var joints: Array[Vector3] = [hip, knee, ankle, foot]
	for part in 3:
		var direction := joints[part + 1] - joints[part]
		if direction.length_squared() < 0.0000001:
			continue
		var hint := Vector3.UP if absf(direction.normalized().y) < 0.98 else flat
		var facing := Basis.looking_at(direction.normalized(), hint)
		var bone: int = _legs[leg][part]
		_skeleton.set_bone_pose_position(bone, to_skeleton * joints[part])
		_skeleton.set_bone_pose_rotation(bone, (to_skeleton.basis * facing * _skeleton.get_bone_rest(bone).basis).get_rotation_quaternion())
