class_name Caninana
extends Lancehead
## Caninana: grande, preta e amarela, sem veneno. Passeia de dia e foge de quem
## chega perto. Se a pessoa insiste e a alcança, ela para, arma o bote e morde.


func _ready() -> void:
	super()
	# Morde só quem a persegue: não impede de salvar nem de dormir.
	remove_from_group(DANGER_GROUP)


func _start_warning() -> void:
	warned.emit()
	_start_fleeing()


func _flee(delta: float) -> void:
	if _pause <= 0.0 and _raise <= 0.0 and _distance_to_player(_trail[0]) < config.attack_distance:
		super._start_warning()
		return
	super(delta)
