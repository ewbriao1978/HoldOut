class_name WadingConfig
extends Resource
## Valores de ajuste para andar na água. Edite o arquivo .tres no Inspector.

## Profundidade, em metros, em que a lentidão chega ao máximo.
@export var deep := 0.3
## Parte da velocidade normal que resta nessa profundidade.
@export_range(0.1, 1.0) var slowest := 0.5
## Água mais funda que isto não permite rastejar.
@export var crawl_limit := 0.08
