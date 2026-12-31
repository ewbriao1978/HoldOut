class_name HealthConfig
extends Resource
## Valores de ajuste da vida. Edite o arquivo .tres no Inspector.

@export var maximum := 100.0
## Vida recuperada por segundo, sem veneno no corpo.
@export var recovery := 0.1
## Pausa, em segundos, entre o último ferimento e o início da recuperação.
@export var recovery_delay := 12.0
## Tempo sem conseguir correr nem andar direito depois de um golpe.
@export var stagger_seconds := 0.6
## Abaixo desta fração do máximo, a tela mostra que a situação é grave.
@export_range(0.0, 1.0) var critical_ratio := 0.35
