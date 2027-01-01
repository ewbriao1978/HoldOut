class_name Interactor
extends Node
## Escolhe o que está ao alcance e conduz a coleta de itens e a revista.
##
## Existe um só alvo por vez: o item destacado é sempre o que será pego.
## O jogador chama step() e segue a direção de aproximação; o corpo e a
## interface reagem aos Signals.

## Alcances, um por animação.
enum Reach { LOW, MID, HIGH, CROUCH, CRAWL }
enum Step { IDLE, APPROACHING, REACHING }

## Emitido quando o item destacado muda. Nulo quando não há nenhum.
signal target_changed(item: Interactable)
## Emitido quando o braço começa a se estender.
signal reach_started(item: Interactable, reach: Reach)
## Emitido quando a mão fecha no item.
signal grabbed(item: PickupItem)
## Emitido no fim, quando o item sai do mundo.
signal picked(data: ItemData)
## Emitido quando a mão chega a algo que fica no lugar.
signal touched(place: Interactable)
## Emitido quando o item sai do alcance durante a tentativa.
signal gave_up

## Camada de física dos itens (3, "interactable").
const ITEM_MASK := 4
const WORLD_MASK := 1

@export var config: InteractionConfig

var target: Interactable
## Verdadeiro se o item vai direto para a boca, e não para a bolsa.
var is_eating := false
## Usos do último item pego.
var picked_charge := -1

var _step := Step.IDLE
var _time := 0.0
var _holding := false
var _has_target := false

@onready var _player: Player = owner
@onready var _body: Node3D = owner.get_node("Body")
@onready var _posture: Posture = owner.get_node("Posture")
@onready var _camera: Camera3D = owner.get_node("CameraRig/Pitch/Arm/Camera")


func is_busy() -> bool:
	return _step != Step.IDLE


func is_reaching() -> bool:
	return _step == Step.REACHING


## Começa a pegar ou revistar o que está destacado. Sem destaque, não faz nada.
func pick(to_eat := false) -> void:
	if target == null or is_busy():
		return
	is_eating = to_eat
	_step = Step.APPROACHING
	_time = 0.0
	target_changed.emit(null)


## Pega um item escolhido antes, mesmo que outro esteja mais perto agora.
func pick_item(item: PickupItem) -> void:
	if not is_busy():
		_set_target(item)
		pick()


## Avança um instante de física.
func step(delta: float) -> void:
	_time += delta
	match _step:
		Step.IDLE:
			_set_target(_choose())
		Step.APPROACHING:
			_approach()
		Step.REACHING:
			_reach()


## Interrompe a coleta, por exemplo em uma queda.
func cancel() -> void:
	if _holding:
		_finish()
	elif is_busy():
		_step = Step.IDLE
		_set_target(null)
		gave_up.emit()


## Solta o destaque. Usado ao mudar de lugar de repente.
func forget() -> void:
	_set_target(null)


## Direção até o item, na horizontal. Nula depois de pego: o item já está
## na mão, e o corpo giraria atrás dela.
func facing() -> Vector3:
	if _holding or not is_instance_valid(target):
		return Vector3.ZERO
	return _flat_offset(target).normalized()


## Para onde andar até a distância ideal; o tamanho diminui na chegada.
func approach_direction() -> Vector3:
	if _step != Step.APPROACHING:
		return Vector3.ZERO
	return facing() * clampf(_distance_error() / 0.25, -1.0, 1.0)


func _approach() -> void:
	if not target.needs_approach():
		_step = Step.REACHING
		_time = 0.0
		reach_started.emit(target, reach_for(target))
		return
	var lined_up := facing().dot(_body.forward()) > 0.97
	if absf(_distance_error()) < config.tolerance and lined_up or _time > config.give_up_time:
		# Um obstáculo pode ter impedido a aproximação: confere de novo.
		if absf(_distance_error()) < config.tolerance * 2.0 and lined_up and _is_reachable(target):
			_step = Step.REACHING
			_time = 0.0
			reach_started.emit(target, reach_for(target))
		else:
			cancel()


func _reach() -> void:
	if not _holding and _time >= config.pick_time * config.grab_ratio:
		_holding = true
		target.set_highlighted(false)
		if target is PickupItem:
			grabbed.emit(target)
		else:
			touched.emit(target)
	if _time >= config.pick_time:
		_finish()


func _finish() -> void:
	var item := target as PickupItem
	target = null
	_has_target = false
	_holding = false
	_step = Step.IDLE
	# O lugar revistado fica onde está.
	if item:
		picked_charge = item.charge
		item.queue_free()
		picked.emit(item.data)


func _set_target(item: Interactable) -> void:
	# Um alvo que sumiu do mundo parece igual a nenhum, mas o comando dele
	# ainda está na tela.
	var was_lost := _has_target and not is_instance_valid(target)
	if item == target and not was_lost:
		return
	if is_instance_valid(target):
		target.set_highlighted(false)
	target = item
	_has_target = target != null
	if target:
		target.set_highlighted(true)
	target_changed.emit(target)


## Entre os itens possíveis, prefere o mais próximo e mais perto do olhar.
func _choose() -> Interactable:
	if not _player.can_interact():
		return null
	var shape := SphereShape3D.new()
	shape.radius = config.radius + config.standing_reach / 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = _player.global_position + Vector3.UP * config.standing_reach / 2.0
	query.collision_mask = ITEM_MASK
	query.collide_with_areas = true
	query.collide_with_bodies = false

	var best: Interactable = null
	var best_score := INF
	for hit in _space().intersect_shape(query, 32):
		var item := hit.collider as Interactable
		if item == null or not _is_reachable(item) or not _is_in_view(item):
			continue
		var look := (item.reach_point(_player.global_position) - _camera.global_position).angle_to(-_camera.global_basis.z)
		var score := _flat_offset(item).length() / config.radius + look * config.look_weight
		if item == target:
			score -= config.keep_bonus
		if score < best_score:
			best_score = score
			best = item
	return best


## Um lugar vale mesmo fora da vista: junto de uma parede, a câmera se encosta
## nele, e a opção piscaria.
func _is_in_view(item: Interactable) -> bool:
	return not item.needs_approach() or _camera.is_position_in_frustum(item.global_position)


func reach_for(item: Interactable) -> Reach:
	match _posture.kind:
		Posture.Kind.CROUCHING:
			return Reach.CROUCH
		Posture.Kind.CRAWLING:
			return Reach.CRAWL
	var height := _height_of(item)
	if height < config.low_below:
		return Reach.LOW
	return Reach.HIGH if height > config.high_above else Reach.MID


func _is_reachable(item: Interactable) -> bool:
	var highest := config.standing_reach
	if _posture.is_crawling():
		highest = config.crawl_reach
		# Deitado, só alcança o que está à frente.
		if _flat_offset(item).normalized().dot(_body.forward()) < 0.5:
			return false
	elif _posture.is_low():
		highest = config.crouch_reach
	var height := _height_of(item)
	# Em ladeira, o chão sob o item fica mais alto ou mais baixo que os pés.
	var above_ground := height - _slope_rise(_flat_offset(item))
	var measured := above_ground if _posture.is_crawling() else height
	if measured > highest or above_ground < -0.3 or _flat_offset(item).length() > config.radius:
		return false
	return _is_path_clear(item, height)


## Nada sólido pode ficar entre o item e os olhos, nem entre ele e o ombro.
func _is_path_clear(item: Interactable, height: float) -> bool:
	var eyes := 0.42
	var shoulder := 0.32
	if not _posture.is_crawling():
		var top := _posture.config.crouch_height if _posture.is_low() else _posture.config.standing_height
		eyes = top - 0.15
		# Para algo no alto, o braço passa por cima da borda.
		shoulder = clampf(height + 0.15, top - 0.4, eyes)
	for start: float in [eyes, shoulder]:
		var from := _player.global_position + Vector3.UP * start
		var ray := PhysicsRayQueryParameters3D.create(from, item.reach_point(_player.global_position), WORLD_MASK)
		var hit := _space().intersect_ray(ray)
		# A colisão do próprio alvo não esconde o alvo.
		if hit and not item.is_ancestor_of(hit.collider):
			return false
	return true


func _distance_error() -> float:
	if not is_instance_valid(target):
		return 0.0
	var ideal := config.arm_distance
	if _posture.is_crawling():
		# Deitado, a distância é medida ao longo da ladeira.
		ideal = config.crawl_distance * _player.get_floor_normal().y
	else:
		# Ladeira abaixo, o item fica mais fundo: chega mais perto.
		ideal += minf(_slope_rise(facing()), 0.0) * config.downhill_approach
	return _flat_offset(target).length() - ideal


func _flat_offset(item: Interactable) -> Vector3:
	var offset := item.reach_point(_player.global_position) - _player.global_position
	return Vector3(offset.x, 0.0, offset.z)


## Quanto o chão sobe (ou desce) na direção do item, pela inclinação atual.
func _slope_rise(offset: Vector3) -> float:
	if not _player.is_on_floor():
		return 0.0
	var normal := _player.get_floor_normal()
	return -(normal.x * offset.x + normal.z * offset.z) / normal.y


func _height_of(item: Interactable) -> float:
	return item.global_position.y - _player.global_position.y


func _space() -> PhysicsDirectSpaceState3D:
	return _player.get_world_3d().direct_space_state
