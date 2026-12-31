class_name DrinkConfig
extends Resource
## Valores de ajuste de beber com a mão e encher a garrafa. Edite o arquivo .tres no Inspector.

## Sede que cada gole mata.
@export var hydration := 12.0
@export var gulps := 3
## Acima desta parte do máximo, ele não tem sede e o comando some.
@export_range(0.0, 1.0) var enough_ratio := 0.95

@export_group("Alcance (m)")
## Distância à frente do corpo em que a mão toca a água.
@export var reach := 0.6
## Lâmina de água mais fina do que isto não serve.
@export var min_depth := 0.05
## Altura da superfície em relação aos pés: abaixo da margem e dentro da água.
@export var lowest := -0.35
@export var highest := 0.6

@export_group("Tempo (s)")
@export var bend_time := 0.5
@export var gulp_time := 1.0
@export var rise_time := 0.7
@export var fill_time := 2.6
