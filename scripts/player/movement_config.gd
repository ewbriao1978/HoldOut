class_name MovementConfig
extends Resource
## Valores de ajuste do movimento. Edite o arquivo .tres no Inspector.

@export_group("Velocidade (m/s)")
@export var walk_speed := 1.5
@export var run_speed := 4.5

@export_group("Aceleração (m/s²)")
@export var acceleration := 9.0
@export var deceleration := 12.0
## Controle no ar: uma pessoa quase não muda de direção durante o pulo.
@export var air_acceleration := 1.5

@export_group("Giro do corpo")
## Quanto maior, mais rápido o corpo se alinha à direção do movimento.
@export var turn_rate := 9.0

@export_group("Pulo")
@export var jump_height := 0.5
## Agachamento antes de sair do chão, em segundos. Zero torna o pulo imediato.
@export var jump_windup := 0.1
## Tempo, em segundos, em que ainda é possível pular ao sair de uma borda.
@export var ledge_tolerance := 0.1
## Tempo, em segundos, em que o personagem fica quase parado após tentar pular sem força.
@export var denied_recovery := 0.9

@export_group("Terreno")
## Altura máxima, em metros, que o personagem sobe sem pular.
@export var max_step_height := 0.3
## Perda de velocidade em subidas. Com 1.0, uma subida de 30° tira metade.
@export_range(0.0, 1.5) var uphill_slowdown := 0.8
