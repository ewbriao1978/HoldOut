class_name StaminaConfig
extends Resource
## Valores de ajuste da stamina. Edite o arquivo .tres no Inspector.

@export var maximum := 100.0
@export var jump_cost := 20.0
## Gasto por segundo durante a corrida.
@export var run_cost := 12.0
## Recuperação por segundo.
@export var recovery := 15.0
## Pausa, em segundos, entre o último esforço e o início da recuperação.
@export var recovery_delay := 1.0
## Depois de zerar, só volta a correr ao atingir este valor.
@export var run_again_at := 25.0
## Abaixo desta fração do máximo, o personagem mostra sinais de cansaço.
@export_range(0.0, 1.0) var tired_ratio := 0.35
