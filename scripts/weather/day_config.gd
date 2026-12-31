class_name DayConfig
extends Resource
## Valores de ajuste do dia. Edite o arquivo .tres no Inspector.

## Minutos reais entre o nascer do sol (6 h) e o pôr do sol (18 h).
@export var light_minutes := 32.0
## Minutos reais entre o pôr e o nascer do sol.
@export var night_minutes := 16.0
## Hora em que um novo jogo começa. Para ver a noite logo, use 17.5.
@export_range(0.0, 24.0) var starting_hour := 8.0
