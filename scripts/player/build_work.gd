class_name BuildWork
extends Node3D
## O trabalho das mãos ao construir: as peças vão uma a uma do lado do corpo ao
## lugar, a mão para no contato, aperta e volta vazia. No fim, acende o fogo
## com o isqueiro ou ajeita as folhas com as duas mãos.
##
## Diz onde as palmas devem estar e mostra as peças já postas. Quem move os
## braços é PlayerBody; quem conta o tempo é HandUse.

## Tempo para se abaixar e para se erguer, em segundos.
const BEND := 0.7
## Parte do trabalho gasta no fim, com a chama ou o acerto das folhas.
const FINISH := 0.34
## Em cada peça: quando a mão chega, quando solta e quando começa a voltar.
const ARRIVE := 0.5
const RELEASE := 0.58
const LEAVE := 0.7
## Até onde a mão alcança, na horizontal e agachado, em metros.
const REACH := 0.6
## De onde saem as peças, ao lado do corpo.
const PILE := Vector3(-0.36, 0.3, 0.2)
const LEFT_REST := Vector3(0.2, 0.34, 0.36)
const LIGHTER := "lighter"

## Centro das palmas, no mundo.
var right_palm := Vector3.ZERO
var left_palm := Vector3.ZERO
## O que a mão direita segura agora; nulo se está vazia.
var held: ItemData
## Quanto a mão está apertando a peça, de 0 a 1, e para que lado ele se inclina.
var press := 0.0
var lean := 0.0

var _kind: Buildable
var _place := Transform3D.IDENTITY
var _laid := 0


func _ready() -> void:
	top_level = true


func begin(kind: Buildable, place: Transform3D) -> void:
	clear()
	_kind = kind
	_place = place
	held = kind.item
	if kind.needs_fire and kind.scene:
		_show_stones()


func clear() -> void:
	_kind = null
	_laid = 0
	held = null
	press = 0.0
	lean = 0.0
	for piece in get_children():
		piece.queue_free()


## Atualiza as mãos para este instante. "from" é onde está a peça na mão.
func step(time: float, duration: float, body: Node3D, from: Transform3D) -> void:
	var work := maxf(duration - 2.0 * BEND, 0.01)
	var part := clampf((time - BEND) / work, 0.0, 1.0)
	var finish_at := 1.0 - FINISH
	if part < finish_at:
		var turn := part / finish_at * _kind.amount
		_lay_piece(mini(int(turn), _kind.amount - 1), fposmod(turn, 1.0), body, from)
	else:
		while _laid < _kind.amount:
			_lay(from)
		_finish((part - finish_at) / FINISH, body)


func _lay_piece(index: int, phase: float, body: Node3D, from: Transform3D) -> void:
	while _laid < index:
		_lay(from)
	var pile := body.to_global(PILE)
	var spot := _within_reach(_piece_place(index).origin, body)
	var there := smoothstep(0.0, ARRIVE, phase) * (1.0 - smoothstep(LEAVE, 1.0, phase))
	press = smoothstep(ARRIVE - 0.1, RELEASE, phase) * (1.0 - smoothstep(RELEASE, LEAVE + 0.1, phase))
	lean = there
	# Um arco: a mão sobe no caminho e desce sobre o lugar.
	right_palm = pile.lerp(spot, there) + Vector3.UP * (sin(there * PI) * 0.16 - press * 0.03)
	# A esquerda vem firmar a peça no contato e se afasta.
	left_palm = body.to_global(LEFT_REST).lerp(spot + body.global_basis.x * 0.15, maxf(there - 0.35, 0.0) / 0.65) + Vector3.UP * 0.02
	if phase >= RELEASE and _laid == index:
		_lay(from)
	held = _kind.item if _laid == index or phase > 0.97 else null


func _finish(phase: float, body: Node3D) -> void:
	var center := _within_reach(_place.origin, body)
	lean = 1.0
	if _kind.needs_fire:
		# Protege do vento com a esquerda e risca o isqueiro duas vezes na base.
		held = _kind.result if _kind.result else ItemData.by_id(LIGHTER)
		var strike := maxf(sin(phase * TAU * 2.0), 0.0) * (1.0 - smoothstep(0.55, 0.7, phase))
		var near := smoothstep(0.0, 0.25, phase)
		press = strike
		right_palm = body.to_global(PILE).lerp(center + Vector3.UP * (0.1 + 0.05 * strike), near)
		left_palm = body.to_global(LEFT_REST).lerp(center + body.global_basis.x * 0.17 + Vector3.UP * 0.12, near)
	else:
		# Alisa as folhas: as mãos se abrem do centro para os lados, duas vezes.
		held = null
		var open := 0.5 - 0.5 * cos(phase * TAU * 2.0)
		press = 1.0 - open * 0.5
		var side := body.global_basis.x * (0.06 + 0.2 * open)
		right_palm = center - side + Vector3.UP * (0.07 + 0.04 * open)
		left_palm = center + side + Vector3.UP * (0.07 + 0.04 * open)


func _within_reach(point: Vector3, body: Node3D) -> Vector3:
	var local := body.to_local(point)
	var flat := Vector2(local.x, local.z).limit_length(REACH)
	return body.to_global(Vector3(flat.x, clampf(local.y, 0.0, 0.3) + 0.1, flat.y))


## A peça passa da mão ao lugar.
func _lay(from: Transform3D) -> void:
	var piece: PickupItem = _kind.item.scene().instantiate()
	piece.collision_layer = 0
	add_child(piece)
	piece.global_transform = from
	if _kind.result:
		# A tocha se monta na mão: o galho fica ali até pegar fogo.
		piece.queue_free()
		_laid += 1
		return
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(piece, "global_transform", _piece_place(_laid), 0.14)
	_laid += 1


## Os galhos se apoiam em cone; as folhas cobrem a cama de uma ponta à outra.
func _piece_place(index: int) -> Transform3D:
	var basis := Basis.IDENTITY
	var at := Vector3.ZERO
	if _kind.needs_fire:
		basis = Basis(Vector3.UP, index * TAU / _kind.amount + 0.4) * Basis(Vector3.BACK, 0.9)
		at = basis * Vector3(-0.05, 0.0, 0.0) + Vector3.UP * 0.16
		basis = basis.scaled_local(Vector3.ONE * 0.5)
	else:
		basis = Basis(Vector3.UP, 0.15 if index % 2 else PI - 0.15)
		at = Vector3(0.0, 0.05 + 0.01 * index, lerpf(-0.75, 0.75, index / maxf(_kind.amount - 1, 1)))
	return _place * Transform3D(basis, at)


## As pedras da fogueira, antes da lenha.
func _show_stones() -> void:
	var fire := _kind.scene.instantiate()
	var model := fire.get_node("Model") as Node3D
	model.owner = null
	fire.remove_child(model)
	fire.free()
	add_child(model)
	model.get_node("Wood").queue_free()
	model.global_transform = _place
