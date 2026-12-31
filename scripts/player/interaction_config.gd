class_name InteractionConfig
extends Resource
## Valores de ajuste da coleta. Edite o arquivo .tres no Inspector.

@export_group("Escolha do item")
## Distância horizontal máxima, em metros, para destacar um item.
@export var radius := 1.3
## Peso do olhar da câmera na escolha, em relação à distância.
@export var look_weight := 1.5
## Vantagem do item já destacado, para o destaque não ficar trocando.
@export var keep_bonus := 0.12
## Altura máxima do item, em metros, em cada postura.
@export var standing_reach := 1.75
@export var crouch_reach := 0.9
@export var crawl_reach := 0.35

@export_group("Alturas da animação (m)")
## Abaixo desta altura, o personagem se abaixa para pegar.
@export var low_below := 0.85
## Acima desta altura, estende o braço para o alto.
@export var high_above := 1.3

@export_group("Aproximação")
## Distância ideal, em metros, entre o corpo e o item.
@export var arm_distance := 0.57
@export var crawl_distance := 0.82
## Quanto se aproxima a mais, em metros, para cada metro de queda por metro andado.
@export var downhill_approach := 0.45
## Erro aceito na distância, em metros.
@export var tolerance := 0.06
@export var give_up_time := 1.6

@export_group("Tempo (s)")
@export var pick_time := 1.2
## Momento em que a mão fecha no item, como parte do tempo total.
## Os valores das animações estão em tools/ (PICK_GRAB / PICK_TIME).
@export_range(0.0, 1.0) var grab_ratio := 0.42
