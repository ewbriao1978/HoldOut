class_name AnimalConfig
extends Resource
## Valores de ajuste de um bicho. Cada espécie tem o seu arquivo .tres.
## As distâncias vão do bicho aos pés do personagem, em metros.

## Percebe o personagem e reage: fica alerta ou foge.
@export var notice_distance := 4.0
## Volta à calma quando o personagem passa desta distância.
@export var calm_distance := 6.0
## Velocidade ao se deslocar sem pressa.
@export var walk_speed := 0.3
## Velocidade ao fugir.
@export var flee_speed := 1.0

@export_group("Hora e tempo")
## Quando a espécie está ativa. Fora disso, ela se recolhe.
@export var out_by_day := true
@export var out_at_night := true
@export var out_in_rain := true

@export_group("Só para os perigosos")
@export var attack: Attack
## Ataca só se o personagem chegar a esta distância.
@export var attack_distance := 1.1
## Tempo mínimo de aviso antes do primeiro ataque, em segundos.
@export var warning_seconds := 1.0
## Pausa entre dois ataques, em segundos.
@export var attack_pause := 1.8
