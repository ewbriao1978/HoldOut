class_name BodySigns
extends Node3D
## O que o corpo mostra e o que se ouve: mancar, tremer, roupa molhada,
## gemido, dentes batendo e bocejo. Só lê o estado; nenhuma regra fica aqui.

## Parte do ritmo do passo que muda entre as pernas, com a dor no máximo.
const LIMP := 0.45
## Inclinação do tronco sobre a perna boa, em graus, com a dor no máximo.
const LEAN := 7.0
const SHIVER_DEGREES := 1.6
## Pausa entre os sons de cada estado, em segundos: [menor, maior].
const PAUSES := {
	Condition.Kind.PAIN: [18.0, 32.0],
	Condition.Kind.COLD: [9.0, 16.0],
	Condition.Kind.FATIGUE: [70.0, 120.0],
}

## Tempo até o próximo som de cada estado.
var _until := {}
var _shiver := 0.0
var _clock := 0.0

@onready var _condition: Condition = owner.get_node("Condition")
@onready var _health: Health = owner.get_node("Health")
@onready var _wounds: Wounds = owner.get_node("Body/Wounds")
@onready var _animation: AnimationPlayer = owner.get_node("Body/Model").find_child("AnimationPlayer")
@onready var _skeleton: Skeleton3D = owner.get_node("Body/Model/Skeleton/Skeleton3D")
@onready var _sounds := {
	Condition.Kind.PAIN: $Groan,
	Condition.Kind.COLD: $Shiver,
	Condition.Kind.FATIGUE: $Yawn,
}


func _ready() -> void:
	_condition.felt_changed.connect(_on_felt_changed)
	_animation.mixer_applied.connect(_bend_pose)


func _process(delta: float) -> void:
	_clock += delta
	_shiver = move_toward(_shiver, 1.0 if _condition.is_felt(Condition.Kind.COLD) and not _health.is_dead else 0.0, delta * 0.5)
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.get_active_material(0) is ShaderMaterial:
			mesh.set_instance_shader_parameter(&"wet", _condition.wetness)
	for kind: Condition.Kind in _until:
		_until[kind] -= delta
		if _until[kind] <= 0.0 and not _health.is_dead:
			_sounds[kind].play()
			_until[kind] = randf_range(PAUSES[kind][0], PAUSES[kind][1])


## Velocidade do passo neste instante: apressa o apoio na perna ferida.
func step_rhythm() -> float:
	if not _condition.is_felt(Condition.Kind.PAIN):
		return 1.0
	return 1.0 + LIMP * _condition.pain / 100.0 * _on_hurt_leg()


## O primeiro som vem logo; os seguintes, espaçados.
func _on_felt_changed(kind: Condition.Kind, is_felt: bool) -> void:
	if not _sounds.has(kind):
		return
	if is_felt:
		_until[kind] = 0.8
	else:
		_until.erase(kind)


## Acrescenta a inclinação e o tremor à pose que a animação acabou de aplicar.
func _bend_pose() -> void:
	if _animation.current_animation in ["walk", "run"] and _condition.is_felt(Condition.Kind.PAIN):
		var lean := LEAN * _condition.pain / 100.0 * maxf(_on_hurt_leg(), 0.0) * _wounds.side
		_turn("Spine", Vector3.BACK, lean)
		_turn("Neck", Vector3.BACK, -lean * 0.6)
	if _shiver > 0.0:
		# Duas frequências que não combinam, em ondas: ninguém treme parelho.
		var wave := (sin(_clock * 57.0) + sin(_clock * 71.0)) * 0.5 * _shiver * (0.6 + 0.4 * sin(_clock * 1.7))
		_turn("UpperChest", Vector3.UP, wave * SHIVER_DEGREES * 0.5)
		_turn("LeftUpperArm", Vector3.RIGHT, wave * SHIVER_DEGREES)
		_turn("RightUpperArm", Vector3.RIGHT, -wave * SHIVER_DEGREES)
		_turn("Head", Vector3.UP, wave * SHIVER_DEGREES * 0.6)


func _turn(bone_name: String, axis: Vector3, degrees: float) -> void:
	var bone := _skeleton.find_bone(bone_name)
	var pose := _skeleton.get_bone_pose_rotation(bone)
	_skeleton.set_bone_pose_rotation(bone, pose * Quaternion(axis, deg_to_rad(degrees)))


## 1 com o peso na perna ferida, -1 na outra. Mede a altura dos pés.
func _on_hurt_leg() -> float:
	var left := _skeleton.get_bone_global_pose(_skeleton.find_bone("LeftFoot")).origin.y
	var right := _skeleton.get_bone_global_pose(_skeleton.find_bone("RightFoot")).origin.y
	return clampf((right - left) / 0.12, -1.0, 1.0) * _wounds.side
