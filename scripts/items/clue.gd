class_name Clue
extends Interactable
## Algo que só se examina, como um corte de facão em um tronco. Não guarda nada:
## o que Arthur entendeu fica em ObjectiveManager.

@export var id: StringName
## Frase ao examinar.
@export var notice_key: String


func prompt_key() -> String:
	return "PROMPT_EXAMINE"
