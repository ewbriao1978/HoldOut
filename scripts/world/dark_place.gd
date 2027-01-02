class_name DarkPlace
extends Area3D
## Um lugar escuro demais para seguir sem fogo. Com a tocha acesa, ele passa.

## Emitido na primeira vez em que ele entra com luz.
signal crossed

const GROUP := &"dark_place"

var _inside: Player
var _is_crossed := false


func _ready() -> void:
	add_to_group(GROUP)
	body_entered.connect(_on_entered)
	body_exited.connect(func(_body: Node3D) -> void: _inside = null)


func _physics_process(_delta: float) -> void:
	if _inside and _inside.torch.is_lit and not _is_crossed:
		_is_crossed = true
		crossed.emit()


func _on_entered(body: Node3D) -> void:
	_inside = body as Player
	_is_crossed = false
	if _inside and not _inside.torch.is_lit:
		_inside.notice.emit("NOTICE_TOO_DARK")
