class_name Building
extends Node
## Construir com o que há na bolsa: confere o material e o lugar, espera o
## gesto das mãos e avisa. Interrompido, nada é gasto.

signal built(kind: Buildable, place: Transform3D)

const WORLD_AND_WATER := 9
## Inclinação máxima do chão, em radianos.
const STEEPEST := 0.35

@export var kinds: Array[Buildable]

var _kind: Buildable
var _place := Transform3D.IDENTITY

@onready var _player: Player = owner
@onready var _bag: Inventory = owner.get_node("Inventory")
@onready var _hand_use: HandUse = owner.get_node("HandUse")
@onready var _body: PlayerBody = owner.get_node("Body")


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
	if problem == "" and not _find_place(kind):
		problem = "NOTICE_NO_PLACE"
	if problem:
		if problem == "NOTICE_NEEDS_MORE":
			problem = tr(problem).format({"item": tr(kind.item.name_key), "have": _bag.count(kind.item), "need": kind.amount})
		_player.notice.emit(problem)
		return
	_kind = kind
	_hand_use.build(_bag.find(String(kind.item.id)), kind.seconds)


## Chamado quando as mãos terminam.
func finish() -> void:
	if missing(_kind):
		return
	_bag.take(_kind.item, _kind.amount)
	if _kind.needs_fire:
		_bag.remove(_bag.tinder())
	built.emit(_kind, _place)


## Procura chão quase plano, seco e livre: à frente, depois mais perto ou mais
## longe, e também atravessado. Assim, um canto apertado ainda serve.
func _find_place(kind: Buildable) -> bool:
	for turn: float in [0.0, PI / 2.0]:
		for part: float in [1.0, 0.75, 1.3]:
			if _fits(kind, kind.ahead * part, turn):
				return true
	return false


func _fits(kind: Buildable, ahead: float, turn: float) -> bool:
	var forward := _body.forward()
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
	room.collision_mask = 1
	room.exclude = [_player.get_rid()]
	if not space.intersect_shape(room, 1).is_empty():
		return false
	_place = Transform3D(basis, hit.position)
	return true
