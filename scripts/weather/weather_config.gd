class_name WeatherConfig
extends Resource
## Valores de ajuste da chuva. Edite o arquivo .tres no Inspector.

@export_group("Duração (min)")
## Pausa entre o fim de uma chuva e o aviso da próxima. Para ver a chuva
## logo, use valores pequenos nos dois.
@export var shortest_pause := 15.0
@export var longest_pause := 28.0
@export var shortest_warning := 1.0
@export var longest_warning := 2.0
@export var shortest_rain := 3.0
@export var longest_rain := 8.0

@export_group("Começo")
## A chuva fraca do acidente termina depois deste tempo, em segundos.
@export var opening_seconds := 75.0
@export_range(0.0, 1.0) var opening_strength := 0.45

@export_group("Mudança")
## Tempo para a chuva engrossar ou parar, em segundos.
@export var fade_seconds := 12.0
## Tempo para o chão ficar encharcado, em segundos.
@export var soak_seconds := 40.0
## Tempo para o chão secar, em segundos.
@export var dry_seconds := 300.0
