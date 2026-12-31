class_name StartPanel
extends CanvasLayer
## Pergunta se o jogador quer continuar ou começar de novo.
## Só aparece se houver um ponto salvo. Provisório, até existir um menu.

## Emitido quando o jogador escolhe começar de novo.
signal new_game_started

@export var save_game: SaveGame


func _ready() -> void:
	visible = save_game.has_saved_game()
	if not visible:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	%Continue.pressed.connect(_on_continue)
	%NewGame.pressed.connect(_on_new_game)
	%Continue.grab_focus()


func _on_continue() -> void:
	save_game.resume()
	_close()


func _on_new_game() -> void:
	save_game.start_over()
	_close()
	new_game_started.emit()


func _close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
