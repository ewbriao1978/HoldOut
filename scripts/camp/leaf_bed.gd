class_name LeafBed
extends Interactable
## Uma cama de folhas. Só se oferece: quem faz dormir é Sleep.

const SIZE := Vector2(0.8, 1.8)


func prompt_key() -> String:
	return "PROMPT_SLEEP"


## Ele se deita de onde estiver: não precisa de uma distância exata.
func needs_approach() -> bool:
	return false


## A beira da cama mais próxima, e não o centro: ela tem dois metros.
func reach_point(from: Vector3) -> Vector3:
	return nearest_on(self, SIZE, from)


func _model() -> Node:
	return $Model
