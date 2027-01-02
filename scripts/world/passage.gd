class_name Passage
extends Node3D
## O túnel entre duas regiões, escuro demais para andar sem fogo.
##
## Só sabe o quanto alguém já andou nele: quem carrega e troca as regiões é
## Regions. Pertence ao jogo, e não a uma região, porque as duas se encostam nele.

## Comprimento até o degrau, em metros. Igual a PASSAGE, em build_crash_models.py.
const LENGTH := 80.0
## Daqui em diante, nenhuma das curvas deixa ver a entrada; antes, nem a saída.
const TURN := 42.0
## Abaixo do chão do túnel por mais que isto, ele já desceu o degrau.
const DROP := 1.2
## Caixa que contém o túnel: largura para cada lado, fundo e teto.
const ASIDE := 13.0
const LOW := -3.0
const HIGH := 6.0
## Entre estas distâncias da boca não chega luz nenhuma do dia.
const DARK_FROM := 8.0
const DARK_TO := 69.0
## Sem fogo, quanto ele ainda anda às cegas antes de parar.
const BLIND_STEP := 0.9
## Perto de onde parou, lembra por quê, a cada tantos segundos.
const NEAR := 1.3
const REPEAT := 5.0
## Tempo para os olhos perderem ou ganharem a luz da tocha, em segundos.
const FADE := 0.35

## A região do outro lado.
@export var leads_to: StringName

var _torchlight := 0.0
var _silence := 0.0
## Até onde ele vai no escuro; INF enquanto pode seguir.
var _limit := INF

@onready var _player: Player = get_tree().get_first_node_in_group(&"player")
@onready var _barrier: StaticBody3D = $Barrier
@onready var _barrier_shape: CollisionShape3D = $Barrier/Shape


func _ready() -> void:
	# Só ida: ele avisa antes do degrau, e o lugar também salva o jogo.
	($PassageEnd as Area3D).body_entered.connect(func(body: Node3D) -> void: (body as Player).notice.emit("NOTICE_NO_WAY_BACK"))


func _physics_process(delta: float) -> void:
	_torchlight = move_toward(_torchlight, float(_player.torch.is_lit), delta / FADE)
	RenderingServer.global_shader_parameter_set(&"torchlight", _torchlight)
	_silence = maxf(_silence - delta, 0.0)
	_stop_in_the_dark()


## Desvio do meio do túnel para leste, a tantos metros da boca. Igual a bend(),
## em tools/build_crash_models.py; o terreno usa esta.
static func bend(deep: float) -> float:
	return (6.5 * smoothstep(9.0, 18.0, deep) - 13.0 * smoothstep(23.0, 34.0, deep) + 12.0 * smoothstep(39.0, 50.0, deep)
		- 11.0 * smoothstep(55.0, 66.0, deep) + 5.5 * smoothstep(69.0, 77.0, deep))


## Metros andados desde a boca; negativo fora do túnel.
func depth_of(body: Node3D) -> float:
	var at := to_local(body.global_position)
	var is_inside := absf(at.x) < ASIDE and at.y > LOW and at.y < HIGH and at.z < 0.0 and at.z > -LENGTH - 6.0
	return -at.z if is_inside else -1.0


func has_dropped(body: CharacterBody3D) -> bool:
	return depth_of(body) > LENGTH and to_local(body.global_position).y < -DROP and body.is_on_floor()


## Sem a tocha acesa, uma parede invisível fica logo adiante dele. Para trás, o
## caminho é livre: se o fogo acabar lá dentro, ele volta tateando.
func _stop_in_the_dark() -> void:
	var depth := depth_of(_player)
	if _player.torch.is_lit or depth >= DARK_TO:
		_limit = INF
	elif _limit == INF or depth > _limit:
		_limit = maxf(DARK_FROM, depth + BLIND_STEP)
	_barrier_shape.disabled = _limit == INF
	if _limit == INF:
		return
	_barrier.position = Vector3(bend(_limit), 1.0, -_limit)
	if depth > _limit - NEAR and _silence <= 0.0:
		_silence = REPEAT
		_player.notice.emit("NOTICE_BLIND")
