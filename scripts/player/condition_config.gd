class_name ConditionConfig
extends Resource
## Valores de ajuste do corpo: dor, umidade, temperatura, cansaço e reserva.
## Edite o arquivo .tres no Inspector.

@export_group("Dor (0 a 100)")
## Dor que passa por minuto, em movimento.
@export var pain_relief := 3.0
## Quantas vezes mais depressa ela passa em repouso, e com curativo.
@export var pain_rest_factor := 3.0
@export var pain_bandage_factor := 2.0
## A partir daqui, o corpo mostra que dói.
@export var pain_felt := 20.0
## Perdas com a dor no máximo: passo e volta do fôlego.
@export_range(0.0, 1.0) var pain_slowdown := 0.35
@export_range(0.0, 1.0) var pain_breath_loss := 0.5

@export_group("Curativo e repouso")
@export var bandage_seconds := 240.0
## Quantas vezes mais depressa a vida volta com curativo.
@export var bandage_recovery := 2.5
## Ritmo do veneno em repouso. O total não muda, só demora mais.
@export_range(0.1, 1.0) var venom_rest_pace := 0.5

@export_group("Umidade do corpo")
## Segundos de chuva forte até ficar encharcado.
@export var soak_seconds := 60.0
## Minutos até secar, ao ar livre e sob um teto.
@export var dry_minutes := 10.0
@export var dry_covered_minutes := 6.0

@export_group("Temperatura (-1 frio a 1 calor)")
## Minutos para o corpo ir do normal a um extremo.
@export var change_minutes := 3.0
## Frio de estar encharcado de dia; à noite, vale 1.
@export_range(0.0, 1.0) var wet_day_cold := 0.3
## Calor do sol do meio-dia em lugar aberto.
@export_range(0.0, 1.0) var sun_heat := 0.8
## A partir daqui, para os dois lados, há frio ou calor.
@export_range(0.0, 1.0) var felt := 0.5
@export var cold_hunger := 1.5
@export var hot_thirst := 1.4

@export_group("Cansaço")
## Minutos acordado até os primeiros sinais, e dali até o cansaço máximo.
@export var tired_after := 27.0
@export var exhausted_after := 72.0
@export_range(0.0, 1.0) var exhausted_stamina := 0.6

@export_group("Reserva nutricional (0 a 100, por dia)")
@export var day_minutes := 48.0
@export var gain_fed := 8.0
@export var loss_low := 10.0
@export var loss_critical := 25.0
@export var loss_empty := 50.0
## Abaixo disto, o fôlego máximo começa a cair.
@export var reserve_felt := 40.0
@export_range(0.0, 1.0) var starved_stamina := 0.7

@export_group("Fogo e sono")
## Quantas vezes mais depressa ele seca junto ao fogo.
@export var fire_dry := 4.0
## Minutos de cansaço que cada minuto dormido tira.
@export var sleep_rest := 7.0
## Parte da água e da comida que ele gasta dormindo.
@export_range(0.0, 1.0) var sleep_use := 0.35
