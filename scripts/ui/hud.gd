class_name Hud
extends CanvasLayer
## Barra de stamina e avisos de falta de força e de espaço.
## Só escuta os Signals do jogador; nenhuma regra do jogo fica aqui.

const NORMAL_COLOR := Color(0.86, 0.84, 0.72)
const TIRED_COLOR := Color(0.90, 0.48, 0.22)
const WARNING_SECONDS := 2.0

@export var player: Player

var _pulse: Tween
var _warning_fade: Tween

@onready var _bar: ProgressBar = %StaminaBar
@onready var _warning: Label = %Warning


func _ready() -> void:
	_warning.modulate.a = 0.0
	_bar.pivot_offset = _bar.size / 2.0
	player.stamina.changed.connect(_on_stamina_changed)
	player.stamina.tired_changed.connect(_on_tired_changed)
	player.jump_denied.connect(_on_jump_denied)
	player.posture.blocked.connect(_show_warning.bind("WARNING_NO_ROOM"))
	_on_stamina_changed(player.stamina.value, player.stamina.config.maximum)
	_on_tired_changed(player.stamina.is_tired)


func _on_stamina_changed(value: float, maximum: float) -> void:
	_bar.max_value = maximum
	_bar.value = value


func _on_tired_changed(is_tired: bool) -> void:
	_bar.self_modulate = TIRED_COLOR if is_tired else NORMAL_COLOR


func _on_jump_denied() -> void:
	if _pulse:
		_pulse.kill()
	_bar.scale = Vector2.ONE
	_pulse = create_tween().set_loops(3)
	_pulse.tween_property(_bar, "scale", Vector2(1.06, 1.7), 0.12)
	_pulse.tween_property(_bar, "scale", Vector2.ONE, 0.18)
	_show_warning("WARNING_TOO_TIRED_TO_JUMP")


## Mostra um aviso por alguns segundos. O Label traduz a chave sozinho.
func _show_warning(key: String) -> void:
	_warning.text = key
	if _warning_fade:
		_warning_fade.kill()
	_warning.modulate.a = 1.0
	_warning_fade = create_tween()
	_warning_fade.tween_interval(WARNING_SECONDS)
	_warning_fade.tween_property(_warning, "modulate:a", 0.0, 0.4)
