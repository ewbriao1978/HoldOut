class_name Attack
extends Resource
## O que um ataque causa. Cada bicho perigoso tem o seu, em um arquivo .tres.

## Vida perdida na hora.
@export var damage := 10.0
## Vida perdida aos poucos, pelo veneno.
@export var venom_damage := 0.0
@export var venom_seconds := 1.0
## Dor que o ferimento causa, de 0 a 100.
@export var pain := 25.0
## Chave do aviso mostrado na hora.
@export var notice_key: String
## Chave da causa, mostrada se o personagem morrer disso.
@export var cause_key: String
## Tamanho da marca que fica no corpo, em metros.
@export var wound_size := 0.05
