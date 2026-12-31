class_name Caninana
extends Lancehead
## Caninana: grande, preta e amarela, sem veneno. Passeia de dia e foge de quem
## chega perto. Rasteja como a jararaca, mas nunca arma o bote.


func _start_warning() -> void:
	warned.emit()
	_start_fleeing()
