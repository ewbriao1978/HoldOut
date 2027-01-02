class_name Torch
extends Node
## A tocha que ele leva: acende, apaga e gasta. Os minutos que restam são os
## usos do item na bolsa. Quem a mostra na mão é PlayerBody.

signal changed
signal burnt_out

const ITEM := "torch"
const GROUP := &"torch"
## Chuva mais fraca do que isto não a apaga.
const RAIN_FELT := 0.05

@export var config: CampConfig

var is_lit := false
## Segundos gastos do minuto atual.
var _spent := 0.0

@onready var _player: Player = owner
@onready var _bag: Inventory = owner.get_node("Inventory")


func _ready() -> void:
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	if not is_lit:
		return
	var stack := _bag.find(ITEM)
	if stack == null or _player.is_asleep or _player.health.is_dead or _player.posture.is_crawling():
		put_out()
		return
	# A chuva só a apaga: seca, ela acende de novo.
	if _player.condition.rain > RAIN_FELT:
		put_out()
		_player.notice.emit("NOTICE_TORCH_RAIN")
		return
	_spent += seconds
	if _spent < 60.0:
		return
	_spent -= 60.0
	if stack.charge > 1:
		_bag.set_charge(stack, stack.charge - 1)
	else:
		_bag.remove(stack)
		put_out()
		burnt_out.emit()
		_player.notice.emit("NOTICE_TORCH_OUT")


func light() -> void:
	if not is_lit and _bag.find(ITEM):
		is_lit = true
		changed.emit()


func put_out() -> void:
	if is_lit:
		is_lit = false
		changed.emit()


## Acende ou apaga, com a tocha escolhida na roda.
func toggle() -> void:
	if is_lit:
		put_out()
	elif _player.posture.is_crawling():
		_player.notice.emit("NOTICE_TORCH_LOW")
	elif _player.condition.rain > RAIN_FELT:
		_player.notice.emit("NOTICE_TOO_WET")
	elif not _player.building.has_flame():
		_player.notice.emit("NOTICE_NEEDS_FLAME")
	else:
		light()


## Distância até a tocha acesa; INF se não houver.
static func nearest(tree: SceneTree, point: Vector3) -> float:
	var torch: Torch = tree.get_first_node_in_group(GROUP)
	return torch._player.global_position.distance_to(point) if torch and torch.is_lit else INF
