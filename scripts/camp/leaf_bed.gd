class_name LeafBed
extends Interactable
## Uma cama de folhas. Só se oferece: quem faz dormir é Sleep.


func prompt_key() -> String:
	return "PROMPT_SLEEP"


func _model() -> Node:
	return $Model
