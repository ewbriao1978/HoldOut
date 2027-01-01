class_name DayDial
extends Control
## Relógio discreto: o sol cruza o arco durante o dia, e a lua, durante a noite.
##
## Encostado no horizonte, à direita, o astro avisa que a troca está perto.
## Só desenha: a hora vem de DayCycle.

## Menor avanço que vale redesenhar, como parte do arco.
const STEP := 0.004
const LINE := 1.5

@export var sun_color := Color(1.0, 0.86, 0.5)
@export var dusk_color := Color(1.0, 0.45, 0.18)
@export var moon_color := Color(0.78, 0.86, 1.0)
@export var shade_color := Color(0.1, 0.12, 0.2)
@export var line_color := Color(1.0, 1.0, 1.0, 0.4)
@export var outline_color := Color(0.0, 0.0, 0.0, 0.45)
@export var disc_radius := 6.0
## Parte do dia em que o sol começa a ficar laranja; 0,8 é perto das 15h30.
@export_range(0.0, 1.0) var dusk_start := 0.8

## Sem relógio, como na área de testes, não aparece.
var clock: DayCycle:
	set(value):
		clock = value
		visible = clock != null

var _drawn_part := -1.0
var _drawn_night := false


func _process(_delta: float) -> void:
	if clock == null:
		return
	if clock.is_night() != _drawn_night or absf(clock.part() - _drawn_part) >= STEP:
		_drawn_night = clock.is_night()
		_drawn_part = clock.part()
		queue_redraw()


func _draw() -> void:
	if clock == null:
		return
	var center := _center()
	var radius := _radius()
	for pass_color: Color in [outline_color, line_color]:
		var width := LINE + (2.0 if pass_color == outline_color else 0.0)
		draw_arc(center, radius, PI, TAU, 32, pass_color, width, true)
		draw_line(center - Vector2(size.x / 2.0, 0.0), center + Vector2(size.x / 2.0, 0.0), pass_color, width, true)
	var place := disc_place()
	draw_circle(place, disc_radius + 1.5, outline_color, true, -1.0, true)
	if clock.is_night():
		_draw_moon(place)
	else:
		draw_circle(place, disc_radius, disc_color(), true, -1.0, true)


## Onde o astro está: nasce à esquerda e se põe à direita.
func disc_place() -> Vector2:
	return _center() + Vector2.from_angle(PI + clock.part() * PI) * _radius()


func disc_color() -> Color:
	if clock.is_night():
		return moon_color
	return sun_color.lerp(dusk_color, smoothstep(dusk_start, 1.0, clock.part()))


## Um disco claro com uma sombra por cima, que deixa a forma de crescente.
func _draw_moon(place: Vector2) -> void:
	draw_circle(place, disc_radius, moon_color, true, -1.0, true)
	draw_circle(place + Vector2(0.45, -0.2) * disc_radius, disc_radius * 0.75, shade_color, true, -1.0, true)


## O horizonte fica acima da base, para o astro caber inteiro ao se pôr.
func _center() -> Vector2:
	return Vector2(size.x / 2.0, size.y - disc_radius - 2.0)


func _radius() -> float:
	return minf(size.x / 2.0, _center().y) - disc_radius - 2.0
