class_name Lancehead
extends Animal
## Jararaca. Descansa enrolada; se alguém chega perto, arma o bote em S e
## vibra a cauda. Só ataca quem fica ou chega mais perto, e depois foge.
## Na chuva e à noite, sai do canto e rasteja por perto.
##
## O corpo segue a cabeça: guardamos o caminho por onde ela passou, e cada
## osso ocupa um ponto dele. Por isso o corpo serpenteia sem escorregar.

enum State { RESTING, WARNING, STRIKING, FLEEING, COILING, RETURNING, PROWLING }

const LENGTH := 1.5
const BONES := 30
## Distância entre os pontos guardados do caminho, em metros.
const TRAIL_STEP := 0.02
## Parte da frente do corpo que se ergue no bote, em metros.
const FRONT := 0.60
const STRIKE_SECONDS := 0.15
## Quanto o corpo todo avança no bote, no máximo, e a folga para acertar.
const LUNGE := 1.7
const HIT_RADIUS := 0.5
const RETURN_SECONDS := 0.45
const FLEE_DISTANCE := 7.0
## Raio do território: perto da borda, ela contorna em vez de se afastar mais.
const TERRITORY := 5.0
const RIDE := 0.021

## Até onde ela anda quando sai do canto. As que ficam perto da trilha andam
## menos, para o bote nunca alcançar quem segue o caminho.
@export var prowl_reach := 2.5

var state := State.RESTING

var _home := Vector3.ZERO
## Caminho da cabeça até a cauda, no mundo.
var _trail := PackedVector3Array()
var _heading := Vector3.FORWARD
var _travelled := 0.0
## De 0 (corpo no chão) a 1 (bote armado).
var _raise := 0.0
var _aim := Vector3.FORWARD
var _warning_time := 0.0
var _calm_time := 0.0
var _pause := 0.0
var _strike_time := 0.0
var _strike_from := Vector3.ZERO
var _strike_to := Vector3.ZERO
## Quanto o corpo ainda avança neste bote.
var _lunge := Vector3.ZERO
var _lunged := 0.0
var _has_bitten := false
var _strikes := 0
var _coil_center := Vector3.ZERO
var _coil_radius := 0.0
var _tongue := 0.0
var _goal := Vector3.ZERO
## Tempo até a próxima parada ou o próximo rumo.
var _prowl_time := 0.0
var _is_still := false

@onready var _skeleton: Skeleton3D = $Model.find_children("*", "Skeleton3D", true, false)[0]
@onready var _rattle: AudioStreamPlayer3D = $Rattle
@onready var _spine: Array[int] = _find_spine()
@onready var _jaw := _skeleton.find_bone("Jaw")
@onready var _inside: Array[int] = [_skeleton.find_bone("Fangs"), _skeleton.find_bone("Palate"), _skeleton.find_bone("Gum")]
@onready var _tongue_bone := _skeleton.find_bone("Tongue")


## A importação pode mudar a ordem dos ossos; por isso, busca pelo nome.
func _find_spine() -> Array[int]:
	var bones: Array[int] = []
	for k in BONES:
		bones.append(_skeleton.find_bone("B%02d" % k))
	return bones


func _settle() -> void:
	_home = global_position
	_coil_here()
	_pose(0.0)


## Começa já enrolada: a cauda por fora e a cabeça no meio, por cima.
func _coil_here() -> void:
	var points := PackedVector3Array()
	var turn := global_rotation.y
	var radius := 0.066
	var length := 0.0
	while length < LENGTH + 0.1:
		var at := global_position + Vector3(cos(turn), 0.0, sin(turn)) * radius
		points.append(_ground(at) + Vector3.UP * (RIDE + 0.030 * clampf(1.0 - length / 0.45, 0.0, 1.0)))
		turn += TRAIL_STEP / radius
		radius += 0.0021
		length += TRAIL_STEP
	_trail = points
	_heading = (_trail[0] - _trail[1]).normalized()
	_aim = _heading


func _physics_process(delta: float) -> void:
	var distance := _distance_to_player(_trail[0])
	_pause = maxf(_pause - delta, 0.0)
	match state:
		State.RESTING:
			if distance < config.notice_distance:
				_start_warning()
			elif is_out():
				_start_prowling()
		State.PROWLING:
			_prowl(distance, delta)
		State.WARNING:
			_warn(distance, delta)
		State.STRIKING:
			_strike(distance, delta)
		State.FLEEING:
			_flee(delta)
		State.COILING:
			_coil(distance, delta)
		State.RETURNING:
			_return(distance, delta)
	var wanted := 1.0 if state == State.WARNING or state == State.STRIKING else 0.0
	_raise = move_toward(_raise, wanted, delta / 0.45)
	var time := _pose_time(delta)
	if time > 0.0:
		_pose(time)


## Longe dos olhos do jogador, ela volta de uma vez ao seu canto.
func _on_left() -> void:
	state = State.RESTING
	_raise = 0.0
	_rattle.stop()
	global_position = _home
	_coil_here()
	_pose(0.0)


func _mind_fire() -> void:
	if state in [State.RESTING, State.PROWLING, State.WARNING, State.COILING, State.RETURNING] and _fears_fire(_trail[0]):
		_start_fleeing()


func _start_warning() -> void:
	state = State.WARNING
	_warning_time = 0.0
	_calm_time = 0.0
	_strikes = 0
	_rattle.play()
	warned.emit()


func _warn(distance: float, delta: float) -> void:
	_warning_time += delta
	if distance < INF:
		var to_player := player.global_position - _anchor()
		to_player.y = 0.0
		_aim = BonePose.turn(_aim, to_player.normalized(), 1.0 - exp(-7.0 * delta))
	_calm_time = _calm_time + delta if distance > config.calm_distance else 0.0
	if _calm_time > 2.5:
		var is_home := _trail[0].distance_to(_home) < 0.5
		state = State.RESTING if is_home else State.RETURNING
		_rattle.stop()
	elif distance < config.attack_distance and _warning_time > config.warning_seconds and _pause <= 0.0:
		state = State.STRIKING
		_strike_time = 0.0
		_has_bitten = false
		_strike_from = _ready_head()
		_aim_strike()
		_strikes += 1
		attacked.emit()


## Mira a canela. O que o pescoço não alcança, o corpo avança, deslizando.
func _aim_strike() -> void:
	var anchor := _anchor()
	var reach := player.global_position + Vector3.UP * 0.28 - anchor
	var flat := Vector3(reach.x, 0.0, reach.z)
	var missing := clampf(flat.length() - FRONT * 0.9, 0.0, LUNGE)
	if _is_blocked(anchor, flat.normalized(), missing + 0.1):
		missing = 0.0
	_lunge = flat.normalized() * missing
	_lunged = 0.0
	_lunge.y = _ground(_trail[0] + _lunge).y - _ground(_trail[0]).y
	_strike_to = anchor + _lunge + (reach - _lunge).limit_length(FRONT * 0.96)


func _slide() -> void:
	var done := ease(minf(_strike_time / STRIKE_SECONDS, 1.0), 0.6)
	var step := _lunge * (done - _lunged)
	_lunged = done
	for i in _trail.size():
		_trail[i] += step


func _strike(_distance: float, delta: float) -> void:
	_strike_time += delta
	_slide()
	if _strike_time >= STRIKE_SECONDS and not _has_bitten:
		_has_bitten = true
		if _distance_to_player(_strike_to) < HIT_RADIUS:
			player.health.take(config.attack, _head_position())
			_strikes = 2
	if _strike_time > STRIKE_SECONDS + RETURN_SECONDS:
		_pause = config.attack_pause
		if _strikes >= 2:
			_start_fleeing()
		else:
			state = State.WARNING


func _start_fleeing() -> void:
	state = State.FLEEING
	_travelled = 0.0
	_rattle.stop()
	fled.emit()


func _flee(delta: float) -> void:
	if _raise > 0.3:
		return
	var away := _heading
	if player:
		away = _trail[0] - player.global_position
		away.y = 0.0
		away = away.normalized()
	var out := _trail[0] - _home
	out.y = 0.0
	if out.length() > TERRITORY:
		out = out.normalized()
		away = (away - out * maxf(away.dot(out), 0.0) - out * 0.4).normalized()
	_crawl(away, config.flee_speed, delta)
	if _travelled > FLEE_DISTANCE:
		state = State.RETURNING


## Passado o susto, rasteja de volta ao seu canto e se enrola nele.
func _return(distance: float, delta: float) -> void:
	if distance < config.notice_distance:
		_start_warning()
		return
	if is_out():
		_start_prowling()
		return
	var to := _home - _trail[0]
	to.y = 0.0
	if to.length() > 0.45:
		_crawl(to.normalized(), config.walk_speed, delta)
		return
	state = State.COILING
	_coil_radius = 0.24
	_coil_center = _trail[0] + _heading.cross(Vector3.UP) * _coil_radius


func _start_prowling() -> void:
	state = State.PROWLING
	_is_still = true
	_prowl_time = 0.0


## Rasteja sem pressa em volta do canto, com paradas.
func _prowl(distance: float, delta: float) -> void:
	if distance < config.notice_distance:
		_aim = _heading
		_start_warning()
		return
	if not is_out():
		state = State.RETURNING
		return
	_prowl_time -= delta
	var to := _goal - _trail[0]
	to.y = 0.0
	if _prowl_time <= 0.0 or not _is_still and to.length() < 0.3:
		_is_still = not _is_still
		_prowl_time = _random.randf_range(2.0, 6.0) if _is_still else 12.0
		_goal = _home + Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU) * _random.randf_range(minf(1.0, prowl_reach * 0.5), prowl_reach)
	elif not _is_still:
		_crawl(to.normalized(), config.walk_speed, delta)


## Enrola-se de verdade: a cabeça faz uma espiral para dentro.
func _coil(distance: float, delta: float) -> void:
	if distance < config.notice_distance:
		_start_fleeing()
		return
	var around := _trail[0] - _coil_center
	around.y = 0.0
	_coil_radius = maxf(_coil_radius - config.walk_speed * delta * 0.105, 0.055)
	var next := around.normalized().rotated(Vector3.UP, -config.walk_speed * delta / _coil_radius) * _coil_radius
	_advance(_coil_center + next, 0.030 * clampf(1.0 - (_coil_radius - 0.055) / 0.06, 0.0, 1.0))
	if _coil_radius <= 0.056:
		state = State.RESTING


## Rasteja serpenteando: o rumo da cabeça oscila, e o corpo repete o caminho.
func _crawl(wanted: Vector3, speed: float, delta: float) -> void:
	var clear := _steer(_trail[0], wanted, 0.7)
	_heading = BonePose.turn(_heading, clear, 1.0 - exp(-3.0 * delta))
	_travelled += speed * delta
	var swing := cos(_travelled * TAU / 0.46) * 0.95
	_advance(_trail[0] + _heading.rotated(Vector3.UP, swing) * speed * delta, 0.0)


func _advance(to: Vector3, lift: float) -> void:
	_trail[0] = _ground(to) + Vector3.UP * (RIDE + lift)
	if _trail[0].distance_to(_trail[1]) >= TRAIL_STEP:
		_trail.insert(0, _trail[0])
		if _trail.size() > int(LENGTH / TRAIL_STEP) + 12:
			_trail.remove_at(_trail.size() - 1)


## Ponto do caminho a certa distância da cabeça.
func _on_trail(distance: float) -> Vector3:
	var first := _trail[0].distance_to(_trail[1])
	if distance < first:
		return _trail[0].lerp(_trail[1], distance / maxf(first, 0.0001))
	var at := 1.0 + (distance - first) / TRAIL_STEP
	var i := mini(int(at), _trail.size() - 2)
	return _trail[i].lerp(_trail[i + 1], clampf(at - i, 0.0, 1.0))


## Onde a parte erguida do corpo se apoia no chão.
func _anchor() -> Vector3:
	return _on_trail(FRONT)


## Lugar da cabeça com o bote armado: recuada e um pouco erguida.
func _ready_head() -> Vector3:
	return _anchor() + _aim * 0.13 + Vector3.UP * 0.10


func _head_position() -> Vector3:
	if state != State.STRIKING:
		return _trail[0].lerp(_ready_head(), smoothstep(0.0, 1.0, _raise))
	if _strike_time < STRIKE_SECONDS:
		return _strike_from.lerp(_strike_to, ease(_strike_time / STRIKE_SECONDS, 0.6))
	return _strike_to.lerp(_ready_head(), smoothstep(0.0, 1.0, (_strike_time - STRIKE_SECONDS) / RETURN_SECONDS))


## Curva da parte da frente: um S que se estica quando a cabeça avança.
func _front_curve(head: Vector3) -> PackedVector3Array:
	var anchor := _anchor()
	var side := _aim.cross(Vector3.UP)
	var points := PackedVector3Array()
	var low := 0.0
	var high := 0.4
	# Procura a abertura do S que mantém o comprimento do corpo.
	for i in 9:
		var bend := (low + high) / 2.0
		points.clear()
		var length := 0.0
		for k in 17:
			var t := k / 16.0
			var middle := head.lerp(anchor, t)
			middle.y = lerpf(head.y, anchor.y, smoothstep(0.1, 1.0, t))
			var wave := sin(t * TAU) * sin(t * PI) ** 0.5
			points.append(middle + side * wave * bend)
			if k:
				length += points[k].distance_to(points[k - 1])
		if length > FRONT:
			high = bend
		else:
			low = bend
	return points


## Põe cada osso no seu ponto do corpo, virado para o ponto da frente.
func _pose(delta: float) -> void:
	# A raiz acompanha a cabeça: o som e a visibilidade dependem dela.
	global_position = _trail[0]
	var blend := smoothstep(0.0, 1.0, _raise)
	var curve := _front_curve(_head_position()) if blend > 0.0 else PackedVector3Array()
	var spacing := LENGTH / BONES
	var points := PackedVector3Array()
	for k in BONES + 1:
		var distance := k * spacing
		var point := _on_trail(distance)
		if blend > 0.0 and distance < FRONT:
			var at := distance / FRONT * 16.0
			var i := mini(int(at), 15)
			var raised := curve[i].lerp(curve[i + 1], at - i)
			point = point.lerp(raised, blend if state != State.STRIKING else 1.0)
		if state == State.WARNING and k > BONES - 6:
			# A cauda vibra depressa contra as folhas.
			var shake := (k - BONES + 6) / 6.0
			point += Vector3(_random.randf_range(-1, 1), _random.randf_range(0, 0.6), _random.randf_range(-1, 1)) * 0.012 * shake
		points.append(point)
	var to_skeleton := _skeleton.global_transform.affine_inverse()
	for k in BONES:
		var forward := points[k] - points[k + 1]
		if k == 0 and blend > 0.0:
			# A cabeça encara o alvo, e não a curva do pescoço.
			forward = forward.normalized().lerp(_aim + Vector3.DOWN * 0.12, blend)
		if forward.length_squared() < 0.000001:
			continue
		var facing := Basis.looking_at(forward.normalized(), Vector3.UP)
		var rest := _skeleton.get_bone_rest(_spine[k]).basis
		_skeleton.set_bone_pose_position(_spine[k], to_skeleton * points[k])
		_skeleton.set_bone_pose_rotation(_spine[k], (to_skeleton.basis * facing * rest).get_rotation_quaternion())
	_pose_mouth(delta)


func _pose_mouth(delta: float) -> void:
	var open := 0.0
	if state == State.STRIKING:
		open = 1.0 - smoothstep(STRIKE_SECONDS, STRIKE_SECONDS + 0.2, _strike_time)
	_turn(_jaw, 1.05 * open)
	# As presas de uma víbora só se armam ao abrir a boca; antes, somem,
	# junto com o interior da boca.
	for bone in _inside:
		_skeleton.set_bone_pose_scale(bone, Vector3.ONE * maxf(open, 0.01))
	# A língua sai e volta em toques rápidos, com pausas.
	_tongue = fmod(_tongue + delta, 2.6)
	var out := absf(sin(_tongue * TAU * 2.0)) if _tongue < 0.75 and open <= 0.0 else 0.0
	var rest := _skeleton.get_bone_rest(_tongue_bone)
	_skeleton.set_bone_pose_position(_tongue_bone, rest.origin + rest.basis.y * 0.026 * out)


func _turn(bone: int, angle: float) -> void:
	var rest := _skeleton.get_bone_rest(bone)
	_skeleton.set_bone_pose_rotation(bone, (Basis(Vector3.RIGHT, angle) * rest.basis).get_rotation_quaternion())
