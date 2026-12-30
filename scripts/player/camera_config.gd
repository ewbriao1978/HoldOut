class_name CameraConfig
extends Resource
## Valores de ajuste da câmera. Edite o arquivo .tres no Inspector.

## Distância entre o personagem e a câmera, em metros.
@export var distance := 3.0
## Deslocamento para o lado do ombro direito, em metros.
@export var shoulder_offset := 0.45
## Altura do ponto observado, em metros.
@export var height := 1.55
@export_range(10.0, 80.0) var max_look_up := 45.0
@export_range(10.0, 80.0) var max_look_down := 60.0
## Graus por pixel de movimento do mouse.
@export var mouse_sensitivity := 0.12
## Graus por segundo no direcional direito do controle.
@export var stick_speed := 150.0
## Quanto maior, mais colada ao personagem a câmera fica.
@export var follow_rate := 14.0
## Abaixo desta distância, o corpo some para não tapar a visão.
@export var hide_body_distance := 0.6
