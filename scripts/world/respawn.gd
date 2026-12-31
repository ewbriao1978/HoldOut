class_name Respawn
extends Node
## Provisório: enquanto não há salvamento, quem morre volta ao ponto de partida.

## Tempo para ler a causa da morte, em segundos.
const PAUSE := 5.0

@export var player: Player

var _start: Transform3D


func _ready() -> void:
	_start = player.global_transform
	player.health.died.connect(_on_died)


func _on_died(_cause_key: String) -> void:
	await get_tree().create_timer(PAUSE, true, true).timeout
	player.return_to(_start)
