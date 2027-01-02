class_name Buildable
extends Resource
## Algo que se constrói com itens da bolsa: a fogueira ou a cama.

## Identificador no ponto salvo.
@export var id: StringName
## Texto do botão na ficha do item.
@export var name_key: String
@export var item: ItemData
@export var amount := 3
## Precisa também de algo seco e de uma chama, e não pode estar chovendo ali.
@export var needs_fire := false
@export var seconds := 5.0
@export var scene: PackedScene
## O que se faz na mão, e não no chão, vira este item.
@export var result: ItemData
## Distância à frente do personagem e espaço livre necessário, em metros.
@export var ahead := 1.1
@export var size := Vector3(0.8, 0.8, 0.8)
