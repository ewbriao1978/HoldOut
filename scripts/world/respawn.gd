class_name Respawn
extends Node
## Depois da morte, espera a causa ser lida e devolve o personagem.
## Com salvamento, ele volta ao último ponto; sem, ao lugar de partida.

## Tempo para ler a causa da morte, em segundos.
const PAUSE := 5.0

@export var player: Player
## Opcional: a área de testes não tem salvamento.
@export var save_game: SaveGame

var _start: Transform3D


func _ready() -> void:
	_start = player.global_transform
	player.health.died.connect(_on_died)


func _on_died(_cause_key: String) -> void:
	await get_tree().create_timer(PAUSE, true, true).timeout
	if save_game:
		save_game.restore()
	else:
		player.return_to(_start)
