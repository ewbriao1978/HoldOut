class_name NeedConfig
extends Resource
## Valores de ajuste de uma necessidade, como sede ou fome.
## Cada uma tem o seu arquivo .tres; edite no Inspector.

@export var maximum := 100.0
## Valor no começo do jogo e na volta depois da morte.
@export var starting := 70.0
## Minutos de jogo para ir de cheia a vazia, em repouso ou andando.
@export var minutes_to_empty := 30.0
## Quantas vezes mais depressa ela cai ao correr.
@export var running_factor := 2.0

@export_group("Avisos")
## Partes do máximo em que a falta começa a ser sentida e fica grave.
@export_range(0.0, 1.0) var low_ratio := 0.4
@export_range(0.0, 1.0) var critical_ratio := 0.15
## Chaves de tradução dos avisos, da falta leve até a vazia.
@export var low_key: String
@export var critical_key: String
@export var empty_key: String

@export_group("Vazia")
## Vida perdida por segundo.
@export var health_loss := 0.15
## Chave da causa, se ele morrer disso.
@export var cause_key: String
