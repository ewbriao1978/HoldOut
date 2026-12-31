class_name PostureConfig
extends Resource
## Valores de ajuste das posturas. Edite o arquivo .tres no Inspector.

@export_group("Altura do colisor (m)")
@export var standing_height := 1.76
@export var crouch_height := 1.2
## Não pode ser menor que o dobro do raio da cápsula (0,56 m).
@export var crawl_height := 0.56

@export_group("Velocidade (m/s)")
@export var crouch_speed := 1.0
@export var crawl_speed := 0.45

@export_group("Rastejar")
## Distância, em metros, entre o centro do corpo e a cabeça.
@export var head_reach := 0.52
@export var head_radius := 0.2
## Altura do centro da cabeça. A folga embaixo deixa passar sobre raízes.
@export var head_height := 0.38
## Distância, em metros, entre o centro do corpo e a ponta das botas.
@export var leg_reach := 1.2
## Largura e espessura das duas pernas juntas.
@export var leg_size := Vector2(0.46, 0.24)
## Altura das pernas na verificação. Embaixo, a folga ignora raízes baixas.
@export var leg_height := 0.3
## Deitado, o corpo gira devagar.
@export var crawl_turn_rate := 2.5
@export var crawl_step_height := 0.15
## Tempo, em segundos, para deitar ou se erguer do chão.
@export var lie_down_time := 0.9
## Parte da recuperação normal de stamina enquanto rasteja.
@export_range(0.0, 1.0) var crawl_recovery := 0.5
