class_name CampConfig
extends Resource
## Valores de ajuste do fogo e do sono. Edite o arquivo .tres no Inspector.

@export_group("Fogo")
## Tempo de fogo de cada galho e o máximo que a fogueira guarda, em segundos.
@export var branch_seconds := 180.0
@export var longest_fire := 900.0
## Chuva direta, em segundos, até o fogo se apagar.
@export var rain_seconds := 25.0
## Até onde aquece por inteiro, e onde deixa de aquecer, em metros.
@export var warm_near := 1.8
@export var warm_far := 4.5
## Cobras e aranhas não chegam mais perto do fogo do que isto, em metros.
@export var scares := 4.5
## O mesmo para a tocha acesa na mão.
@export var torch_scares := 2.6

@export_group("Sono")
## Sem cansaço e de dia, ele não dorme. Minutos acordado, no mínimo.
@export var sleepy_after := 16.0
