class_name Posture
extends Node
## Postura do personagem: em pé, agachado ou rastejando.
##
## Ajusta o colisor e só aceita uma mudança se o corpo couber no lugar.
## Não lê comandos nem toca animações: quem pede é o jogador, e quem
## mostra é o corpo, avisado por Signals.

enum Kind { STANDING, CROUCHING, CRAWLING }

## Emitido quando a postura muda.
signal changed(kind: Kind, previous: Kind)
## Emitido quando não há espaço para a mudança pedida.
signal blocked

## Folga da verificação, em metros: encostar não conta como bater.
const CLEARANCE := 0.03

@export var config: PostureConfig

var kind := Kind.STANDING
## Tempo que falta para terminar de deitar ou de se erguer do chão.
var transition_left := 0.0

@onready var _body: CharacterBody3D = owner
@onready var _collision: CollisionShape3D = owner.get_node("Collision")
## Deitado, o corpo é comprido: esta esfera impede a cabeça de atravessar paredes.
@onready var _head: CollisionShape3D = owner.get_node("HeadCollision")


func _ready() -> void:
	(_head.shape as SphereShape3D).radius = config.head_radius
	_apply()


func _physics_process(delta: float) -> void:
	transition_left = maxf(transition_left - delta, 0.0)


func is_low() -> bool:
	return kind != Kind.STANDING


func is_crawling() -> bool:
	return kind == Kind.CRAWLING


## Tenta mudar de postura. Devolve falso e avisa se não houver espaço.
func change_to(wanted: Kind, facing: Basis) -> bool:
	if wanted == kind:
		return true
	if not _fits(wanted, facing):
		blocked.emit()
		return false
	_set_kind(wanted)
	return true


## Ergue o corpo o quanto couber: em pé ou, sob um teto baixo, agachado.
func rise(facing: Basis) -> void:
	if is_crawling() and not _fits(Kind.STANDING, facing):
		change_to(Kind.CROUCHING, facing)
	else:
		change_to(Kind.STANDING, facing)


## Leva a esfera da cabeça para a frente do corpo, se houver espaço ali.
func aim_head(facing: Basis) -> bool:
	if not _head_fits(facing):
		return false
	_head.position = _head_offset(facing)
	return true


func _set_kind(wanted: Kind) -> void:
	var previous := kind
	kind = wanted
	if kind == Kind.CRAWLING or previous == Kind.CRAWLING:
		transition_left = config.lie_down_time
	_apply()
	changed.emit(kind, previous)


func _apply() -> void:
	var height := _height_of(kind)
	(_collision.shape as CapsuleShape3D).height = height
	_collision.position.y = height / 2.0
	_head.disabled = kind != Kind.CRAWLING


func _height_of(which: Kind) -> float:
	match which:
		Kind.CROUCHING:
			return config.crouch_height
		Kind.CRAWLING:
			return config.crawl_height
	return config.standing_height


func _fits(which: Kind, facing: Basis) -> bool:
	if which == Kind.CRAWLING:
		if not _head_fits(facing):
			return false
		_head.position = _head_offset(facing)
		return true
	# Mede do meio da cápsula atual para cima: o chão já está resolvido.
	var shape := CapsuleShape3D.new()
	shape.radius = (_collision.shape as CapsuleShape3D).radius - CLEARANCE
	shape.height = _height_of(which) - CLEARANCE * 2.0
	return _is_free(shape, Vector3.UP * (_height_of(which) / 2.0 + CLEARANCE))


func _head_fits(facing: Basis) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = config.head_radius - CLEARANCE
	return _is_free(shape, _head_offset(facing))


func _head_offset(facing: Basis) -> Vector3:
	return facing * Vector3(0.0, config.head_height, config.head_reach)


func _is_free(shape: Shape3D, offset: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, _body.global_position + offset)
	query.collision_mask = _body.collision_mask
	query.exclude = [_body.get_rid()]
	return _body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
