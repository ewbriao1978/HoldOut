class_name Bandage
extends MeshInstance3D
## Faixa enrolada no antebraço esquerdo, do pulso ao cotovelo.
##
## Fica presa ao osso, cujo eixo Y vai do cotovelo à mão. Só desenha e diz
## onde a mão direita deve estar; quem decide a hora é PlayerBody.

const TURNS := 4.0
const STEPS_PER_TURN := 20
## Onde a faixa começa e termina, em metros a partir do cotovelo.
const START := 0.168
const END := 0.07
const WIDTH := 0.036
## Raio no começo e no fim: a pele, com uma folga para a faixa.
const START_RADIUS := 0.041
const END_RADIUS := 0.049
## Distância da palma ao eixo do braço, enquanto dá as voltas.
const HAND_RADIUS := 0.085
## Largura da ponta solta, na mão.
const TAIL_WIDTH := 0.022

## Quanto já foi enrolado, de 0 a 1.
var part := 0.0

var _drawn := ImmediateMesh.new()


func _init() -> void:
	mesh = _drawn
	visible = false


## Mostra a faixa até esta parte. Com a palma, uma ponta solta vai até ela.
func show_part(new_part: float, palm := Vector3.INF) -> void:
	visible = true
	part = clampf(new_part, 0.0, 1.0)
	_drawn.clear_surfaces()
	if part <= 0.0:
		return
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material_override)
	var steps := maxi(int(part * TURNS * STEPS_PER_TURN), 1)
	for i in steps + 1:
		var at := part * i / steps
		var out := _outward(at)
		var center := _along(at) + out * _radius(at)
		_add_edge(center, Vector3.UP * WIDTH / 2.0, out)
	if palm.is_finite():
		var out := _outward(part)
		_add_edge(to_local(palm), Vector3.UP * TAIL_WIDTH / 2.0, out)
	_drawn.surface_end()


## Onde a palma fica, no mundo, para esta parte da faixa.
func hand_place(at: float) -> Vector3:
	return to_global(_along(at) + _outward(at + 0.12 / TURNS) * HAND_RADIUS)


func _add_edge(center: Vector3, half: Vector3, out: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		# Uma borda mais escura faz as voltas aparecerem.
		_drawn.surface_set_color(Color.WHITE if side < 0.0 else Color(0.55, 0.53, 0.5))
		_drawn.surface_set_normal(out)
		_drawn.surface_add_vertex(center + half * side)


func _along(at: float) -> Vector3:
	return Vector3.UP * lerpf(START, END, at)


func _radius(at: float) -> float:
	# Cada volta fica um pouco por cima da anterior.
	return lerpf(START_RADIUS, END_RADIUS, at) + 0.001 * at * TURNS


func _outward(at: float) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, at * TURNS * TAU)
