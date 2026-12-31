class_name Wildlife
extends Node
## Conta aos bichos se chove e se é noite. O que cada um faz com isso é com a
## espécie: aves se escondem, macacos sobem, cobras saem para rastejar.

const SECONDS := 0.5

@export var clock: DayCycle
@export var weather: Weather

var _left := SECONDS


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = SECONDS
	for animal: Animal in get_tree().get_nodes_in_group(Animal.GROUP):
		animal.feel(weather.rain, clock.is_night())
