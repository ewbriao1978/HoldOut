class_name Building
extends Node
## Construir com o que há na bolsa: confere o material e o lugar, espera o
## gesto das mãos e avisa. Interrompido, nada é gasto.

signal built(kind: Buildable, place: Transform3D)

const WORLD_AND_WATER := 9
## Até onde se constrói em um lugar marcado, e a folga da fogueira, em metros.
const SPOT_REACH := 1.4
const CLEAR_OF_FIRE := 0.75
## Áreas reservadas ("Footprint") do que já foi construído.
const BUILT := 16
## Rumos em que procura lugar, a partir da frente, em radianos.
const WAYS: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]
## Inclinação máxima do chão, em radianos.
const STEEPEST := 0.35

@export var kinds: Array[Buildable]

var _kind: Buildable
var _place := Transform3D.IDENTITY

@onready var _player: Player = owner
@onready var _bag: Inventory = owner.get_node("Inventory")
@onready var _hand_use: HandUse = owner.get_node("HandUse")
@onready var _body: PlayerBody = owner.get_node("Body")


## Mostra os lugares próprios para o que já dá para construir.
func _physics_process(_delta: float) -> void:
	for spot: CampSpot in get_tree().get_nodes_in_group(CampSpot.GROUP):
		spot.is_offered = missing(spot.kind) == "" and spot.global_position.distance_to(_player.global_position) < CampSpot.AROUND


## O que se constrói com este item; nulo se nada.
func kind_for(data: ItemData) -> Buildable:
	for kind in kinds:
		if kind.item == data:
			return kind
	return null


## O que este item ajuda a fazer: a chama e o que é seco também servem à fogueira.
func kind_using(data: ItemData) -> Buildable:
	var kind := kind_for(data)
	if kind == null and (data.gives_flame or data.is_tinder):
		for other in kinds:
			if other.needs_fire:
				return other
	return kind


## O que falta para construir agora: a chave de um aviso, ou vazio.
func missing(kind: Buildable) -> String:
	if _bag.count(kind.item) < kind.amount:
		return "NOTICE_NEEDS_MORE"
	if kind.needs_fire:
		if not has_flame():
			return "NOTICE_NEEDS_FLAME"
		if _bag.tinder() == null:
			return "NOTICE_NEEDS_TINDER"
	return ""


func has_flame() -> bool:
	return _bag.stacks.any(func(stack: ItemStack) -> bool: return stack.data.gives_flame)


func start(kind: Buildable) -> void:
	if not _player.can_use_hands():
		return
	var problem := missing(kind)
	if problem == "" and kind.needs_fire and _player.condition.rain > 0.05:
		problem = "NOTICE_TOO_WET"
	if problem == "":
		problem = _choose_place(kind)
	if problem:
		if problem == "NOTICE_NEEDS_MORE":
			problem = tr(problem).format({"item": tr(kind.item.name_key), "have": _bag.count(kind.item), "need": kind.amount})
		_player.notice.emit(problem)
		return
	_kind = kind
	# Vira-se para o lugar escolhido, que pode estar ao lado.
	var to := _place.origin - _player.global_position
	var angle := _body.rotation.y + angle_difference(_body.rotation.y, atan2(to.x, to.z))
	create_tween().tween_property(_body, "rotation:y", angle, 0.25)
	_hand_use.build(_bag.find(String(kind.item.id)), kind.seconds)


## No lugar marcado, se houver um livre por perto; senão, onde couber.
func _choose_place(kind: Buildable) -> String:
	var spot := CampSpot.free_near(get_tree(), kind.id, _player.global_position)
	if spot == null:
		return "" if _find_place(kind) else "NOTICE_NO_PLACE"
	var to := spot.reach_point(_player.global_position) - _player.global_position
	if Vector2(to.x, to.z).length() > SPOT_REACH:
		return "NOTICE_USE_SPOT"
	_place = spot.global_transform
	_step_aside(kind)
	return ""


## Em cima do lugar da fogueira, recua: ela é sólida.
func _step_aside(kind: Buildable) -> void:
	var away := _player.global_position - _place.origin
	away.y = 0.0
	if kind.needs_fire and away.length() < CLEAR_OF_FIRE:
		var way := away.normalized() if away.length() > 0.05 else _place.basis.z
		var to := Vector3(_place.origin.x, _player.global_position.y, _place.origin.z) + way * CLEAR_OF_FIRE
		_player.create_tween().tween_property(_player, "global_position", to, 0.3)


## O que está sendo feito agora, e onde. Quem move as mãos pergunta.
func current() -> Buildable:
	return _kind


func site() -> Transform3D:
	return _place


## Chamado quando as mãos terminam.
func finish() -> void:
	if missing(_kind):
		return
	_bag.take(_kind.item, _kind.amount)
	if _kind.needs_fire:
		_bag.remove(_bag.tinder())
	built.emit(_kind, _place)


## Procura chão quase plano, seco e livre: à frente e, se não couber, para os
## lados. Em cada rumo, tenta mais perto, mais longe e também atravessado. Quem
## está sob um teto quer construir sob ele: o lugar aberto é o último recurso.
func _find_place(kind: Buildable) -> bool:
	if _player.condition.is_covered and _search(kind, true):
		return true
	return _search(kind, false)


func _search(kind: Buildable, needs_roof: bool) -> bool:
	for way in WAYS:
		for turn: float in [0.0, PI / 2.0]:
			for part: float in [1.0, 0.75, 1.3]:
				if _fits(kind, _body.forward().rotated(Vector3.UP, way), kind.ahead * part, turn) and (not needs_roof or _has_roof(kind)):
					return true
	return false


## O teto precisa cobrir o lugar de ponta a ponta.
func _has_roof(kind: Buildable) -> bool:
	for side: float in [-0.5, 0.5]:
		var from := _place * Vector3(0.0, 0.3, kind.size.z * side)
		var up := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 12.0, 1, [_player.get_rid()])
		if _player.get_world_3d().direct_space_state.intersect_ray(up).is_empty():
			return false
	return true


func _fits(kind: Buildable, forward: Vector3, ahead: float, turn: float) -> bool:
	var space := _player.get_world_3d().direct_space_state
	var center := _player.global_position + forward * ahead
	var query := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.9, center + Vector3.DOWN * 0.9, WORLD_AND_WATER, [_player.get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty() or hit.collider.collision_layer & Wading.WATER_MASK or hit.normal.angle_to(Vector3.UP) > STEEPEST:
		return false
	# Acompanha a ladeira, sem perder o rumo.
	var tilt := Basis(Quaternion(Vector3.UP, hit.normal))
	var basis := tilt * Basis(Vector3.UP, atan2(forward.x, forward.z) + turn)
	var box := BoxShape3D.new()
	box.size = kind.size
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = box
	# Um pouco acima do chão, para as ondulações não contarem como obstáculo.
	room.transform = Transform3D(basis, hit.position + hit.normal * (kind.size.y / 2.0 + 0.2))
	# A cama não é sólida: só a área reservada impede a fogueira em cima dela.
	room.collision_mask = 1 | BUILT
	room.collide_with_areas = true
	room.exclude = [_player.get_rid()]
	if not space.intersect_shape(room, 1).is_empty():
		return false
	_place = Transform3D(basis, hit.position)
	return true
