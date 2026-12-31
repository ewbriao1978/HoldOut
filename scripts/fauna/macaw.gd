class_name Macaw
extends Animal
## Araracanga. Fica pousada em galhos nus. Se o personagem chega perto,
## grita e voa para outro poleiro. Nunca ataca.
##
## Poleiros são nós do grupo PERCHES; cada um recebe uma ave por vez.

enum State { PERCHED, STARTLED, FLYING }

const PERCHES := &"macaw_perch"
const FOOT_HEIGHT := 0.115
const INNER_WING := 0.190
const FLAPS_PER_SECOND := 3.6

@export var perch: Node3D

var state := State.PERCHED

var _place := Vector3.ZERO
var _heading := Vector3.FORWARD
var _time := 0.0
var _wait := 0.0
var _path: Curve3D
var _travelled := 0.0
var _speed := 0.0
## De 0 (asas fechadas) a 1 (abertas).
var _open := 0.0
var _flap := 0.0
var _effort := 1.0
var _bank := 0.0
var _gaze := Vector3.FORWARD

@onready var _skeleton: Skeleton3D = $Model.find_children("*", "Skeleton3D", true, false)[0]
@onready var _call: AudioStreamPlayer3D = $Call
@onready var _bones := _find_bones()


func _find_bones() -> Dictionary:
	var bones := {}
	for bone in _skeleton.get_bone_count():
		bones[_skeleton.get_bone_name(bone)] = bone
	return bones


func _settle() -> void:
	_heading = -global_basis.z
	_place = perch.global_position if perch else global_position
	if perch:
		perch.set_meta(PERCHES, self)
	_gaze = _heading
	_time = _random.randf() * 20.0
	_wait = _random.randf_range(12.0, 30.0)
	_pose(0.0)


## Diferente dos bichos do chão, a altura também conta.
func _distance_to_player(from: Vector3) -> float:
	if player == null or player.health.is_dead:
		return INF
	return player.global_position.distance_to(from)


func _on_left() -> void:
	if state == State.STARTLED:
		state = State.PERCHED
		_wait = 10.0


func _physics_process(delta: float) -> void:
	_time += delta
	match state:
		State.PERCHED:
			_wait -= delta
			if _distance_to_player(_place) < config.notice_distance:
				state = State.STARTLED
				_wait = _random.randf_range(0.15, 0.5)
				_squawk()
				warned.emit()
			elif _wait <= 0.0:
				_wait = _random.randf_range(18.0, 45.0)
				_squawk()
		State.STARTLED:
			_wait -= delta
			if _wait <= 0.0 and not _take_off():
				state = State.PERCHED
				_wait = 4.0
		State.FLYING:
			_fly(delta)
	_open = move_toward(_open, 1.0 if state == State.FLYING else 0.0, delta / 0.22)
	_pose(delta)


func _squawk() -> void:
	_call.pitch_scale = _random.randf_range(0.93, 1.08)
	_call.play()


## Escolhe um poleiro livre próximo, mas longe do personagem.
func _take_off() -> bool:
	var best: Node3D
	var best_score := -INF
	for other: Node3D in get_tree().get_nodes_in_group(PERCHES):
		if other == perch or other.has_meta(PERCHES):
			continue
		var score := _random.randf() * 8.0 - _place.distance_to(other.global_position)
		if score > best_score and _distance_to_player(other.global_position) > config.calm_distance:
			best = other
			best_score = score
	if best == null:
		return false
	_path = _find_path(best.global_position)
	if perch:
		perch.remove_meta(PERCHES)
	perch = best
	perch.set_meta(PERCHES, self)
	_travelled = 0.0
	_speed = 2.0
	state = State.FLYING
	fled.emit()
	return true


## Tenta arcos diferentes e fica com o que cruza menos troncos.
func _find_path(to: Vector3) -> Curve3D:
	var flat := to - _place
	flat.y = 0.0
	var side := flat.normalized().cross(Vector3.UP)
	var best: Curve3D
	var fewest := INF
	for bend: float in [0.0, 4.0, -4.0, 8.0, -8.0, 12.0, -12.0]:
		for rise: float in [1.5, 3.5]:
			var curve := Curve3D.new()
			curve.bake_interval = 0.3
			var middle := (_place + to) / 2.0 + side * bend + Vector3.UP * rise
			curve.add_point(_place, Vector3.ZERO, flat * 0.16 + side * bend * 0.35 + Vector3.UP * 0.9)
			curve.add_point(middle, -flat * 0.20, flat * 0.20)
			# Chega por baixo, freando para cima, como fazem as aves.
			curve.add_point(to, -flat * 0.14 + side * bend * 0.30 + Vector3.DOWN * 0.7, Vector3.ZERO)
			var points := curve.get_baked_points()
			var hits := 0
			for i in range(3, points.size() - 3, 2):
				var query := PhysicsRayQueryParameters3D.create(points[i], points[mini(i + 2, points.size() - 1)], WORLD_MASK)
				hits += 0 if _space.intersect_ray(query).is_empty() else 1
			if hits < fewest:
				fewest = hits
				best = curve
			if hits == 0:
				return best
	return best


func _fly(delta: float) -> void:
	var length := _path.get_baked_length()
	var left := length - _travelled
	# Acelera ao sair e freia nos últimos metros.
	var wanted := minf(config.flee_speed, 1.6 + left * 1.5)
	_speed = move_toward(_speed, wanted, 7.0 * delta)
	_travelled += _speed * delta
	if _travelled >= length:
		_place = perch.global_position
		_heading.y = 0.0
		_heading = _heading.normalized()
		state = State.PERCHED
		_wait = _random.randf_range(10.0, 25.0)
		return
	_place = _path.sample_baked(_travelled, true)
	var ahead := _path.sample_baked(minf(_travelled + 0.6, length), true) - _place
	if ahead.length() > 0.05:
		var next := BonePose.turn(_heading, ahead.normalized(), 1.0 - exp(-7.0 * delta))
		var turn := Vector2(_heading.x, _heading.z).angle_to(Vector2(next.x, next.z)) / maxf(delta, 0.001)
		_bank = lerpf(_bank, clampf(turn * 0.55, -0.8, 0.8), 1.0 - exp(-5.0 * delta))
		_heading = next
	# Bate com força na saída e na chegada; no meio, alterna com planeio.
	var cruising := smoothstep(0.0, 6.0, _travelled) * smoothstep(0.0, 5.0, left)
	_effort = lerpf(1.0, 0.35 + 0.65 * smoothstep(-0.5, 0.1, sin(_travelled * 0.55)), cruising)
	_flap = fmod(_flap + delta * FLAPS_PER_SECOND * lerpf(0.75, 1.15, _effort), 1.0)


func _pose(delta: float) -> void:
	# A raiz acompanha a ave: o som e a visibilidade dependem dela.
	global_position = _place
	var open := smoothstep(0.0, 1.0, _open)
	var landing := 0.0
	if state == State.FLYING:
		landing = 1.0 - smoothstep(0.3, 2.2, _path.get_baked_length() - _travelled)
	var side := _heading.cross(Vector3.UP).normalized()
	# Pousada, o corpo fica quase em pé; no voo, deitado.
	var rest_pitch := 0.92 + sin(_time * 0.8) * 0.03
	var pitch := lerpf(rest_pitch, 0.10 + landing * 0.75, open)
	var flat := Vector3(_heading.x, _heading.y * open, _heading.z).normalized()
	var forward := flat.rotated(side, pitch)
	var up := forward.rotated(side, PI / 2.0).rotated(forward, _bank * open)
	var body := Basis.looking_at(forward, up)
	var beat := sin(_flap * TAU)
	var center := _place + Vector3.UP * (FOOT_HEIGHT - beat * 0.030 * _effort * open)
	BonePose.put(_skeleton, _bones["Body"], center, body)
	BonePose.put(_skeleton, _bones["Folded"], center + body * Vector3(0.0, 0.02, -0.05), body)
	_skeleton.set_bone_pose_scale(_bones["Folded"], Vector3.ONE * maxf(1.0 - open * 1.3, 0.01))
	_pose_head(center + body * Vector3(0.0, 0.020, -0.150), body, open, delta)
	var tail := forward.rotated(side, lerpf(-0.12, 0.05 - landing * 0.7, open) + sin(_time * 1.1) * 0.02)
	BonePose.put(_skeleton, _bones["Tail"], center + body * Vector3(0.0, 0.004, 0.110), Basis.looking_at(tail, up))
	for way: float in [-1.0, 1.0]:
		_pose_wing(way, center, body, open)
		var leg: int = _bones["LegR" if way > 0.0 else "LegL"]
		# No voo, os pés se recolhem para trás, sob a cauda.
		var foot := _place + side * way * 0.026 + Vector3.UP * 0.052
		var tucked := center + body * Vector3(way * 0.026, -0.040, 0.050)
		var stance := Basis.looking_at(Vector3(_heading.x, 0.0, _heading.z).normalized(), Vector3.UP)
		BonePose.put(_skeleton, leg, foot.lerp(tucked, open * (1.0 - landing)), stance if open < 0.5 or landing > 0.5 else Basis.looking_at(-up, forward))


func _pose_head(neck: Vector3, body: Basis, open: float, delta: float) -> void:
	var wanted := Vector3(_heading.x, 0.0, _heading.z).normalized()
	if state == State.STARTLED and player:
		# Aves olham de lado: um olho por vez.
		wanted = (player.global_position + Vector3.UP * 1.5 - neck).normalized().rotated(Vector3.UP, 0.7)
	elif state == State.PERCHED:
		# Vira a cabeça em saltos rápidos, com pausas.
		var pick := floorf(_time / 1.7)
		wanted = wanted.rotated(Vector3.UP, sin(pick * 12.9) * 1.15) + Vector3.UP * sin(pick * 7.3) * 0.30
	else:
		wanted = -body.z
	_gaze = BonePose.turn(_gaze, wanted.normalized(), 1.0 - exp(-11.0 * delta))
	BonePose.put(_skeleton, _bones["Head"], neck, BonePose.facing(_gaze, Vector3.UP.lerp(body.y, open * 0.5)))


## A ponta da asa atrasa em relação à base e dobra ao subir.
func _pose_wing(way: float, center: Vector3, body: Basis, open: float) -> void:
	var name := "WingR" if way > 0.0 else "WingL"
	var inner := lerpf(0.12, sin(_flap * TAU) * 0.72 + 0.10, _effort)
	var lag := sin(_flap * TAU - 0.9)
	var outer := inner + lerpf(0.05, lag * 0.42 - 0.12, _effort)
	var folding := 0.35 * maxf(cos(_flap * TAU), 0.0) * _effort
	var root := center + body * Vector3(way * 0.040, 0.035, -0.070)
	var inner_turn := body * Basis(Vector3.BACK, way * inner)
	var outer_turn := body * Basis(Vector3.BACK, way * outer) * Basis(Vector3.UP, -way * folding)
	var elbow := root + inner_turn * Vector3(way * INNER_WING * maxf(open, 0.01), 0.0, 0.0)
	BonePose.put(_skeleton, _bones[name + "A"], root, inner_turn)
	BonePose.put(_skeleton, _bones[name + "B"], elbow, outer_turn)
	for part: String in ["A", "B"]:
		_skeleton.set_bone_pose_scale(_bones[name + part], Vector3.ONE * maxf(open, 0.01))
