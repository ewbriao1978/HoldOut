class_name DayDial
extends Control
## Relógio de um ponteiro só: metade dia, com o sol, e metade noite, com a lua.
##
## O ponteiro dá uma volta por dia: nascer do sol à esquerda, meio-dia em cima,
## pôr do sol à direita e meia-noite embaixo. Só desenha: a hora vem de DayCycle.

## Menor avanço do ponteiro que vale redesenhar, em radianos.
const STEP := 0.01
const FACE := preload("res://assets/textures/ui/day_dial.png")

@export var hand_color := Color(1.0, 0.95, 0.82)
@export var hand_shade := Color(0.72, 0.6, 0.4)
@export var outline_color := Color(0.0, 0.0, 0.0, 0.6)

## Sem relógio, como na área de testes, não aparece.
var clock: DayCycle:
	set(value):
		clock = value
		visible = clock != null

var _drawn_angle := INF


func _process(_delta: float) -> void:
	if clock and (not is_finite(_drawn_angle) or absf(angle_difference(hand_angle(), _drawn_angle)) >= STEP):
		queue_redraw()


func _draw() -> void:
	if clock == null:
		return
	_drawn_angle = hand_angle()
	var center := size / 2.0
	var radius := minf(center.x, center.y)
	draw_texture_rect(FACE, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)
	_draw_hand(center + Vector2.ONE * radius * 0.04, radius, outline_color, outline_color)
	_draw_hand(center, radius, hand_color, hand_shade)


## Uma agulha de duas faces, clara de um lado e escura do outro, como dobrada.
func _draw_hand(center: Vector2, radius: float, one_side: Color, other_side: Color) -> void:
	var way := Vector2.from_angle(_drawn_angle)
	var tip := center + way * radius * 0.8
	var tail := center - way * radius * 0.16
	var side := way.orthogonal() * radius * 0.065
	draw_colored_polygon(PackedVector2Array([tail, center + side, tip]), one_side)
	draw_colored_polygon(PackedVector2Array([tail, tip, center - side]), other_side)
	draw_polyline(PackedVector2Array([tail, center + side, tip, center - side, tail]), outline_color, 1.0, true)
	draw_circle(center, radius * 0.07, other_side, true, -1.0, true)
	draw_circle(center, radius * 0.04, one_side, true, -1.0, true)


## Para onde o ponteiro aponta, no sentido do relógio: de dia em cima, de noite
## embaixo. Cada metade leva o tempo que o dia ou a noite durar.
func hand_angle() -> float:
	return (0.0 if clock.is_night() else PI) + clock.part() * PI
