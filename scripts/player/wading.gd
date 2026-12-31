class_name Wading
extends Node
## Água nas pernas: mede a profundidade e diz o quanto ela atrapalha.
##
## A superfície da água fica em uma camada de física própria, com a qual nada
## colide. Um raio de cima para baixo encontra a superfície; a distância dela
## até os pés é a profundidade. Serve para qualquer água do jogo.

## Emitido quando a água impede de rastejar.
signal crawl_denied

## Camada de física 4, "water".
const WATER_MASK := 8
const WORLD_MASK := 1
## Altura de onde o raio parte, acima dos pés, em metros.
const LOOK_FROM := 2.0

@export var config: WadingConfig

## Profundidade nos pés, em metros. Zero fora da água.
var depth := 0.0

@onready var _body: CharacterBody3D = owner


func _physics_process(_delta: float) -> void:
	depth = maxf(_surface_at(_body.global_position) - _body.global_position.y, 0.0)


## Parte da velocidade normal que a água permite, de 0 a 1.
func speed_factor() -> float:
	return lerpf(1.0, config.slowest, clampf(depth / config.deep, 0.0, 1.0))


## Dá para rastejar aqui? Confere o corpo e o lugar da cabeça, logo à frente.
func can_crawl(head: Vector3) -> bool:
	if depth > config.crawl_limit:
		return false
	return water_at(head, config.crawl_limit) == Vector3.INF


## Ponto da superfície perto dali, se a água tiver mais que essa profundidade;
## Vector3.INF se não houver.
func water_at(point: Vector3, min_depth: float) -> Vector3:
	var top := point + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * LOOK_FROM, WORLD_MASK, [_body.get_rid()])
	var ground := _body.get_world_3d().direct_space_state.intersect_ray(query)
	if ground.is_empty():
		return Vector3.INF
	var surface := _surface_at(ground.position)
	return Vector3(point.x, surface, point.z) if surface - ground.position.y > min_depth else Vector3.INF


## Altura da superfície da água naquele lugar; -INF se não houver água.
func _surface_at(point: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * LOOK_FROM, point, WATER_MASK)
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(query)
	return -INF if hit.is_empty() else hit.position.y
