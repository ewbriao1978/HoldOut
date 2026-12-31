class_name InventoryConfig
extends Resource
## Valores de ajuste da bolsa e do uso dos itens. Edite o .tres no Inspector.

@export_group("Espaços")
@export var pockets := 4
## Total com a trouxa de camisa, já contando os bolsos.
@export var bundle := 8
## Tecidos gastos para fazer a trouxa.
@export var bundle_cloths := 2

@export_group("Peso")
## Acima desta parte ocupada, correr cansa mais.
@export_range(0.0, 1.0) var heavy_ratio := 0.75
@export var heavy_run_factor := 1.25

@export_group("Uso")
## Tempo, em segundos, que separa um toque de segurar o botão.
@export var hold_time := 0.35
@export var eat_time := 1.8
@export var sip_time := 2.0
@export var treat_time := 4.5
## Tempo com a garrafa aberta na chuva até enchê-la.
@export var rain_time := 7.0
## Chuva mais fraca do que isto não enche a garrafa.
@export_range(0.0, 1.0) var rain_needed := 0.3
