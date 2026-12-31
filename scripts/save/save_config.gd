class_name SaveConfig
extends Resource
## Valores de ajuste do salvamento. Edite o arquivo .tres no Inspector.

## Quem volta a um ponto recebe pelo menos isto de vida, água e comida.
@export var minimum := 30.0
## Com um bicho perigoso mais perto do que isto, em metros, não salva.
@export var safe_distance := 6.0
## Tempo mínimo entre dois salvamentos no mesmo lugar, em segundos.
@export var repeat_seconds := 60.0
