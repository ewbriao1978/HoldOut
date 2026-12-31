class_name Capuchin
extends Animal
## Macaco-prego. Procura comida no chão, sentado ou andando. Ao perceber o
## personagem, grita, corre para o tronco mais próximo e sobe. Nunca ataca.
## Na chuva e à noite, fica na árvore.
##
## O corpo tem um "chão" próprio: no solo é o terreno; na árvore, o tronco.

enum State { EATING, WALKING, ALERT, FLEEING, CLIMBING, ALOFT, DESCENDING }

const ARM := Vector2(0.105, 0.110)
const LEG := Vector2(0.120, 0.120)
const TAIL_BONES := 11
const TAIL_STEP := 0.042
const SPINE := 0.17
const STAND := 0.205
const CLIMB_SPEED := 1.5
const LIMBS: Array[String] = ["ArmL", "ArmR", "LegL", "LegR"]
## Distância máxima entre o bando e a árvore de fuga.
const TREE_REACH := 9.0

@export var roam := 3.0
## Altura em que ele se sente seguro no tronco, em metros.
@export var safe_height := 5.5

var state := State.EATING

var _home := Vector3.ZERO
var _place := Vector3.ZERO
var _heading := Vector3.FORWARD
var _normal := Vector3.UP
var _goal := Vector3.ZERO
var _wait := 0.0
var _speed := 0.0
var _phase := 0.0
var _time := 0.0
## De 0 (de quatro) a 1 (sentado).
var _sit := 1.0
## De 0 (cabeça para a frente) a 1 (olhando para o personagem).
var _look := 0.0
var _mouth := Vector3.ZERO
## Tronco de fuga: base do eixo, corpo físico e ângulo ao redor dele.
var _trunk := Vector3.ZERO
var _trunk_body: RID
var _angle := 0.0
var _height := 0.0
var _has_tree := false
var _tail := PackedVector3Array()

@onready var _skeleton: Skeleton3D = $Model.find_children("*", "Skeleton3D", true, false)[0]
@onready var _alarm: AudioStreamPlayer3D = $Alarm
@onready var _bones := _find_bones()


func _find_bones() -> Dictionary:
	var bones := {}
	for bone in _skeleton.get_bone_count():
		bones[_skeleton.get_bone_name(bone)] = bone
	return bones


func _settle() -> void:
	_home = _ground(global_position)
	_place = _home
	_heading = -global_basis.z
	_wait = _random.randf_range(3.0, 9.0)
	_time = _random.randf() * 10.0
	_find_tree()
	_tail.resize(TAIL_BONES + 1)
	_tail.fill(_place + Vector3.UP * 0.1)
	for i in 40:
		_pose(0.05)


## Procura, em volta, o tronco mais próximo que dê para subir até o alto.
func _find_tree() -> void:
	var best := INF
	for i in 48:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 48.0)
		var start := _home + Vector3.UP * 1.3
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + direction * TREE_REACH, WORLD_MASK))
		if hit.is_empty() or hit.collider.name == &"Ground":
			continue
		var distance := start.distance_to(hit.position)
		# O eixo fica um pouco para dentro da casca.
		var axis: Vector3 = hit.position + direction * 0.15
		if distance < best and _is_climbable(axis, hit.rid):
			best = distance
			_trunk = _ground(axis)
			_trunk_body = hit.rid
			_has_tree = true


func _is_climbable(axis: Vector3, body: RID) -> bool:
	for up: float in [2.5, 4.0, safe_height + 0.6]:
		for turn in 4:
			var out := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0)
			var hit := _bark(axis + Vector3.UP * up, out)
			if hit.is_empty() or hit.rid != body:
				return false
	return true


## Ponto da casca naquela altura, visto de fora para dentro.
func _bark(axis: Vector3, out: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(axis + out * 1.2, axis - out * 0.3, WORLD_MASK))


func _physics_process(delta: float) -> void:
	_time += delta
	var distance := _distance_to_player(_place)
	var danger := distance < config.notice_distance
	var sit := 0.0
	var speed := 0.0
	match state:
		State.EATING:
			sit = 1.0
			_wait -= delta
			if danger:
				_raise_alarm()
			elif not is_out() and _has_tree:
				state = State.FLEEING
			elif _wait <= 0.0:
				_goal = _home + Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU) * _random.randf_range(0.5, roam)
				state = State.WALKING
		State.WALKING:
			speed = config.walk_speed
			if danger:
				_raise_alarm()
			elif not is_out() and _has_tree:
				state = State.FLEEING
			elif _go_to(_goal, speed, delta) or _is_blocked(_place, _heading, 0.4):
				_wait = _random.randf_range(4.0, 11.0)
				state = State.EATING
		State.ALERT:
			_wait -= delta
			if _wait <= 0.0:
				state = State.FLEEING
				fled.emit()
		State.FLEEING:
			speed = config.flee_speed
			_flee(distance, delta)
		State.CLIMBING:
			speed = CLIMB_SPEED
			_height += speed * delta
			_cling(1.0, delta)
			if _height >= safe_height:
				state = State.ALOFT
				_wait = 6.0
		State.ALOFT:
			speed = _stay_aloft(distance, delta)
		State.DESCENDING:
			speed = CLIMB_SPEED * 0.45
			_height -= speed * delta
			_cling(-1.0, delta)
			if danger or not is_out():
				state = State.CLIMBING
			elif _height < 0.25:
				state = State.WALKING
				_goal = _home
				_place = _ground(_place + _normal * 0.35)
	_speed = lerpf(_speed, speed, 1.0 - exp(-8.0 * delta))
	_sit = move_toward(_sit, sit, delta / 0.45)
	_look = move_toward(_look, 1.0 if state == State.ALERT or state == State.ALOFT else 0.0, delta / 0.25)
	if not _is_on_tree():
		_normal = BonePose.turn(_normal, Vector3.UP, 1.0 - exp(-8.0 * delta))
		_heading = (_heading - _normal * _heading.dot(_normal)).normalized()
	# A passada cresce com a velocidade; o ciclo acompanha a distância.
	_phase = fmod(_phase + _speed * delta / _stride(), 1.0)
	var time := _pose_time(delta)
	if time > 0.0:
		_pose(time)


func _is_on_tree() -> bool:
	return state == State.CLIMBING or state == State.ALOFT or state == State.DESCENDING


func _raise_alarm() -> void:
	state = State.ALERT
	_wait = _random.randf_range(0.35, 0.8)
	_alarm.pitch_scale = _random.randf_range(0.92, 1.1)
	_alarm.play()
	warned.emit()


func _flee(distance: float, delta: float) -> void:
	if not _has_tree:
		# Sem árvore por perto, só se afasta.
		var away := _place + (_place - player.global_position).normalized() * 3.0
		_go_to(away, config.flee_speed, delta)
		if distance > config.calm_distance:
			state = State.EATING
			_wait = 5.0
		return
	var to := _place - _trunk
	to.y = 0.0
	if _go_to(_trunk + to.normalized() * 0.30, config.flee_speed, delta) or to.length() < 0.62:
		state = State.CLIMBING
		_height = 0.25
		_angle = atan2(to.x, to.z)


## Fica agarrado, do lado oposto ao do personagem, e espia.
func _stay_aloft(distance: float, delta: float) -> float:
	var speed := 0.0
	if distance < INF:
		var from := player.global_position - _trunk
		# Um pouco de lado, para não perder o personagem de vista.
		var gap := wrapf(atan2(from.x, from.z) + 1.9 - _angle, -PI, PI)
		if absf(gap) > 0.5:
			_angle += signf(gap) * delta * 1.1
			speed = 0.35
	_cling(1.0, delta)
	_wait = 6.0 if distance < config.calm_distance or not is_out() else _wait - delta
	if _wait <= 0.0:
		state = State.DESCENDING
	return speed


## Prende o corpo à casca, na altura e no ângulo atuais.
func _cling(way: float, delta: float) -> void:
	var out := Vector3(sin(_angle), 0.0, cos(_angle))
	var hit := _bark(_trunk + Vector3.UP * _height, out)
	var bark: Vector3 = hit.position if not hit.is_empty() else _trunk + Vector3.UP * _height + out * 0.2
	_place = _place.lerp(bark, 1.0 - exp(-12.0 * delta))
	_normal = _normal.lerp(out, 1.0 - exp(-10.0 * delta)).normalized()
	# Gira rente à casca, para nunca atravessar o tronco ao dar meia-volta.
	var wanted := Vector3.UP * way
	wanted = (wanted - _normal * wanted.dot(_normal)).normalized()
	_heading = (_heading - _normal * _heading.dot(_normal)).normalized()
	_heading = _heading.rotated(_normal, _heading.signed_angle_to(wanted, _normal) * (1.0 - exp(-9.0 * delta))).normalized()


func _go_to(goal: Vector3, speed: float, delta: float) -> bool:
	var to := goal - _place
	to.y = 0.0
	if to.length() < 0.12:
		return true
	var clear := _steer(_place, to.normalized(), minf(0.6, to.length()))
	_heading = BonePose.turn(_heading, clear, 1.0 - exp(-(5.0 + speed * 2.0) * delta))
	_place = _ground(_place + _heading * minf(speed * maxf(_heading.dot(clear), 0.15) * delta, to.length()))
	return false


func _stride() -> float:
	return 0.42 if _speed < 1.0 else (0.38 if _is_on_tree() else 0.95)


func _pose(delta: float) -> void:
	var gallop := smoothstep(1.2, 2.4, _speed) if not _is_on_tree() else 0.0
	var moving := clampf(_speed / 0.3, 0.0, 1.0)
	var on_tree := 1.0 if _is_on_tree() else 0.0
	var sit := smoothstep(0.0, 1.0, _sit)
	var frame := BonePose.facing(_heading, _normal)
	var side := frame.x
	var beat := _phase * TAU
	# Garupa, peito e cabeça. Sentado, a garupa baixa e as costas se erguem.
	var stand := lerpf(STAND, 0.100, on_tree)
	var hop := sin(beat + 0.8) * 0.030 * gallop + absf(sin(beat)) * 0.006 * moving * (1.0 - gallop)
	var hips := _place + _normal * (lerpf(stand, 0.072, sit) + hop) - _heading * lerpf(0.10, 0.02, sit)
	var pitch := lerpf(0.05 + sin(beat) * 0.30 * gallop, 1.02, sit)
	pitch += sin(_time * 1.9) * 0.012
	var back := _heading.rotated(side, pitch)
	var chest := hips + back * SPINE
	var chest_way := back.rotated(side, lerpf(0.0, -0.45, sit) - sin(beat) * 0.35 * gallop)
	var neck := chest + chest_way.rotated(side, 0.35) * 0.112
	BonePose.put(_skeleton, _bones["Hips"], hips, BonePose.facing(back, back.rotated(side, PI / 2.0)))
	BonePose.put(_skeleton, _bones["Chest"], chest, BonePose.facing(chest_way, chest_way.rotated(side, PI / 2.0)))
	_pose_head(neck, chest_way, sit)
	for i in 4:
		_pose_limb(i, frame, hips, chest, back, chest_way, moving, gallop, sit)
	_pose_tail(hips, back, sit, delta)


func _pose_head(neck: Vector3, chest_way: Vector3, sit: float) -> void:
	var gaze := _heading
	if _is_on_tree():
		gaze = (_heading + _normal * 0.5).normalized()
	# Comendo, olha para as mãos e ergue a cabeça de tempos em tempos.
	var glance := smoothstep(0.55, 0.75, sin(_time * 0.7))
	gaze = gaze.lerp(gaze.rotated(_normal, sin(_time * 0.31) * 1.0) - _normal * lerpf(0.75, 0.0, glance), sit).normalized()
	if player and _look > 0.0:
		var to_player := (player.global_position + Vector3.UP * 1.4 - neck).normalized()
		gaze = BonePose.turn(gaze, to_player, _look * 0.95)
	# O pescoço não gira mais do que um pescoço gira.
	var angle := chest_way.angle_to(gaze)
	if angle > 1.75:
		gaze = BonePose.turn(chest_way, gaze, 1.75 / angle)
	var up := Vector3.UP if absf(gaze.y) < 0.9 else _normal
	var face := BonePose.facing(gaze, up)
	BonePose.put(_skeleton, _bones["Head"], neck, face)
	_mouth = neck + face * Vector3(0.0, -0.010, -0.098)


func _pose_limb(i: int, frame: Basis, hips: Vector3, chest: Vector3, back: Vector3, chest_way: Vector3, moving: float, gallop: float, sit: float) -> void:
	var is_arm := i < 2
	var way := -1.0 if i % 2 == 0 else 1.0
	var side := frame.x * way
	var root := chest + chest_way * 0.020 + side * 0.040 - chest_way.rotated(frame.x, PI / 2.0) * 0.018 if is_arm else hips - back * 0.005 + side * 0.036
	# Andando, cada mão pisa num quarto do ciclo; correndo, vão aos pares.
	var walk_offset: float = [0.25, 0.75, 0.0, 0.5][i]
	var run_offset: float = [0.50, 0.60, 0.0, 0.08][i]
	var t := fposmod(_phase + (run_offset if gallop > 0.5 else walk_offset), 1.0)
	var duty := lerpf(0.62, 0.38, gallop)
	var sweep := _stride() * duty
	var along := 0.0
	var lift := 0.0
	if t < duty:
		along = sweep * (0.5 - t / duty)
	else:
		var swing := (t - duty) / (1.0 - duty)
		along = sweep * (smoothstep(0.0, 1.0, swing) - 0.5)
		lift = sin(swing * PI) * lerpf(0.045, 0.080, gallop)
	var neutral := _place + _heading * (0.115 if is_arm else -0.105) + side * (0.052 if is_arm else 0.050)
	if _is_on_tree():
		# No tronco, os braços abraçam e os pés empurram por baixo.
		neutral = _place + _heading * (0.20 if is_arm else -0.13) + side * 0.075 - _normal * 0.012
	var tip := neutral + _heading * along * moving
	if not _is_on_tree():
		tip = _ground(tip)
	tip += _normal * (lift * moving + 0.012)
	if sit > 0.0:
		tip = tip.lerp(_sitting_tip(i, frame), sit)
	var bend := (-_heading if is_arm else _heading) + side * 0.35
	if _is_on_tree():
		bend = side + _normal * 0.7 - _heading * (0.5 if is_arm else -0.4)
	elif is_arm and sit > 0.0:
		bend = bend.lerp(side * 0.8 - Vector3.UP, sit)
	elif sit > 0.0:
		bend = bend.lerp(_normal + side * 0.7 + _heading * 0.3, sit)
	var name := LIMBS[i]
	var end := BonePose.limb(_skeleton, [_bones[name + "A"], _bones[name + "B"]], ARM if is_arm else LEG, root, tip, bend)
	var hand := _heading + side * 0.15 - _normal * lift * 6.0 * moving
	if is_arm and sit > 0.0:
		hand = hand.lerp(_mouth - end if end.distance_to(_mouth) < 0.09 else _heading - Vector3.UP * 0.8, sit)
	BonePose.put(_skeleton, _bones[name + "C"], end, BonePose.facing(hand, _normal))


## Sentado: os pés apoiam à frente; as mãos catam no chão e levam à boca.
func _sitting_tip(i: int, frame: Basis) -> Vector3:
	var side := frame.x * (-1.0 if i % 2 == 0 else 1.0)
	if i >= 2:
		return _ground(_place + _heading * 0.10 + side * 0.075) + Vector3.UP * 0.012
	var cycle := fposmod(_time * 0.42 + 0.12 * i, 1.0)
	var picking := smoothstep(0.0, 0.12, cycle) * (1.0 - smoothstep(0.30, 0.45, cycle))
	var ground := _place + _heading * 0.185 + side * 0.035 + Vector3.UP * 0.02 + frame.x * sin(_time * 7.0 + i) * 0.010
	# O punho para antes da boca: a mão ocupa os últimos centímetros.
	var mouth := _mouth + _heading * 0.018 - Vector3.UP * 0.038 + side * 0.022
	mouth += Vector3.UP * sin(_time * 9.0) * 0.004
	return mouth.lerp(ground, picking if i == 1 else picking * 0.6)


## A cauda sai para trás, sobe em arco e enrola a ponta para baixo.
func _pose_tail(hips: Vector3, back: Vector3, sit: float, delta: float) -> void:
	var side := back.cross(_normal).normalized()
	var way := BonePose.turn(-back, (-_heading + _normal * 0.1).normalized(), 0.6 * sit)
	_tail[0] = hips - back * 0.045 + back.rotated(side, PI / 2.0) * 0.012
	for k in TAIL_BONES:
		var t := float(k) / TAIL_BONES
		var bend := lerpf(-0.42, 0.62, smoothstep(0.15, 0.75, t)) * (1.0 - 0.55 * sit)
		way = way.rotated(side, bend).rotated(_normal, sin(_time * 1.3 + t * 3.0) * 0.07)
		var wanted := _tail[k] + way * TAIL_STEP
		# As pontas demoram mais a acompanhar o corpo.
		var next := _tail[k + 1].lerp(wanted, 1.0 - exp(-lerpf(26.0, 9.0, t) * delta))
		_tail[k + 1] = _tail[k] + (next - _tail[k]).normalized() * TAIL_STEP
		if not _is_on_tree():
			_tail[k + 1].y = maxf(_tail[k + 1].y, _place.y + 0.015)
		BonePose.put(_skeleton, _bones["T%02d" % k], _tail[k], BonePose.facing(_tail[k + 1] - _tail[k], _normal))
