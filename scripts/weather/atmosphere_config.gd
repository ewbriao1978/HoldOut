class_name AtmosphereConfig
extends Resource
## Cores e força da luz ao longo do dia. Nos gradientes e curvas, a posição
## 0 é a meia-noite, 0,5 é o meio-dia e 1 é a meia-noite seguinte.

@export_group("Cores do dia")
@export var sky_top: Gradient
@export var horizon: Gradient
@export var fog: Gradient
## Sol de dia, lua à noite.
@export var light: Gradient

## Parte da névoa que cobre o céu: de dia e à noite, para ver as estrelas.
@export_range(0.0, 1.0) var day_haze := 1.0
@export_range(0.0, 1.0) var night_haze := 0.35

@export_group("Força")
@export var light_energy: Curve
## Luz que vem de todos os lados; clareia as sombras.
@export var ambient_energy: Curve
## À noite, o céu quase não ilumina. Esta cor faz o papel do luar espalhado,
## para dar para andar sem lanterna.
@export var night_ambient := Color(0.36, 0.47, 0.62)

@export_group("Chuva")
## Parte da luz direta que passa pelas nuvens mais fechadas.
@export_range(0.0, 1.0) var light_through_clouds := 0.12
@export_range(0.0, 1.0) var ambient_through_clouds := 0.62
@export var clear_fog := 0.01
@export var rain_fog := 0.022
## Balanço das folhas: 1 é o normal.
@export var storm_wind := 3.2
