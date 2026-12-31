class_name InsectConfig
extends AnimalConfig
## Valores de ajuste de um bando de insetos. A velocidade de passeio é
## walk_speed, e a de fuga, flee_speed.

## O modelo, com uma só malha; ou, para formas simples, a malha direto.
@export var model: PackedScene
@export var mesh: Mesh
@export var material: Material
## Uma cor por inseto, sorteada.
@export var tints: Array[Color] = [Color.WHITE]
## Altura do voo acima do chão ou da água, em metros.
@export var lowest := 0.4
@export var highest := 1.6
## Tempo parado no ar entre dois voos, em segundos. Zero: nunca para.
@export var hover_shortest := 0.6
@export var hover_longest := 2.5
## Quanto o voo sobe e desce, em metros.
@export var flutter := 0.02


## A malha a desenhar, tirada do modelo se houver um.
func shape() -> Mesh:
	if model == null:
		return mesh
	var scene := model.instantiate()
	var found: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var result := found.mesh
	scene.free()
	return result
