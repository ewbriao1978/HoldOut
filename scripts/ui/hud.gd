class_name Hud
extends CanvasLayer
## Barras de vida e de stamina, avisos e comando para pegar itens.
## Só escuta os Signals do jogador; nenhuma regra do jogo fica aqui.

const NORMAL_COLOR := Color(0.86, 0.84, 0.72)
const TIRED_COLOR := Color(0.90, 0.48, 0.22)
const HEALTHY_COLOR := Color(0.72, 0.80, 0.62)
const CRITICAL_COLOR := Color(0.84, 0.24, 0.17)
const POISONED_COLOR := Color(0.66, 0.68, 0.22)
const WARNING_SECONDS := 2.0
## Altura do comando acima do item, em metros.
const PROMPT_LIFT := 0.22

@export var player: Player

var _pulse: Tween
var _warning_fade: Tween
var _pain_fade: Tween
var _death_fade: Tween
var _target: PickupItem
var _using_gamepad := false

@onready var _bar: ProgressBar = %StaminaBar
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _pain: TextureRect = %Pain
@onready var _death: ColorRect = %Death
@onready var _cause: Label = %Cause
@onready var _warning: Label = %Warning
@onready var _prompt: Label = %Prompt


func _ready() -> void:
	_warning.modulate.a = 0.0
	_bar.pivot_offset = _bar.size / 2.0
	player.stamina.changed.connect(_on_stamina_changed)
	player.stamina.tired_changed.connect(_on_tired_changed)
	player.jump_denied.connect(_on_jump_denied)
	player.posture.blocked.connect(_show_warning.bind("WARNING_NO_ROOM"))
	player.wading.crawl_denied.connect(_show_warning.bind("WARNING_NO_CRAWL_IN_WATER"))
	player.interactor.target_changed.connect(_on_target_changed)
	player.interactor.picked.connect(_on_picked)
	player.interactor.gave_up.connect(_show_warning.bind("WARNING_OUT_OF_REACH"))
	player.health.changed.connect(_on_health_changed)
	player.health.venom_changed.connect(_on_venom_changed)
	player.health.hurt.connect(_on_hurt)
	player.health.died.connect(_on_died)
	player.health.revived.connect(_on_revived)
	_pain.modulate.a = 0.0
	_death.visible = false
	_on_health_changed(player.health.value, player.health.config.maximum)
	_on_target_changed(null)
	_on_stamina_changed(player.stamina.value, player.stamina.config.maximum)
	_on_tired_changed(player.stamina.is_tired)


func _process(_delta: float) -> void:
	if _target == null:
		return
	var camera := get_viewport().get_camera_3d()
	var point := camera.unproject_position(_target.global_position + Vector3.UP * PROMPT_LIFT)
	_prompt.position = point - Vector2(_prompt.size.x / 2.0, _prompt.size.y)


## Mostra o botão do aparelho que o jogador está usando.
func _input(event: InputEvent) -> void:
	var gamepad := event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5
	var keyboard := event is InputEventKey or event is InputEventMouse
	if gamepad != _using_gamepad and (gamepad or keyboard):
		_using_gamepad = gamepad
		_on_target_changed(_target)


func _on_target_changed(item: PickupItem) -> void:
	_target = item
	_prompt.visible = item != null
	if item:
		_prompt.text = tr("PROMPT_PICK_UP").format({
			"button": tr("BUTTON_INTERACT_GAMEPAD" if _using_gamepad else "BUTTON_INTERACT_KEYBOARD"),
			"item": tr(item.data.name_key),
		})
		_prompt.reset_size()


func _on_picked(data: ItemData) -> void:
	_show_warning(tr("NOTICE_PICKED_UP").format({"item": tr(data.name_key)}))


func _on_stamina_changed(value: float, maximum: float) -> void:
	_bar.max_value = maximum
	_bar.value = value


func _on_tired_changed(is_tired: bool) -> void:
	_bar.self_modulate = TIRED_COLOR if is_tired else NORMAL_COLOR


func _on_health_changed(value: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = value
	var is_critical := value < maximum * player.health.config.critical_ratio
	var color := CRITICAL_COLOR if is_critical else HEALTHY_COLOR
	_health_bar.self_modulate = POISONED_COLOR if player.health.is_poisoned() and not is_critical else color
	if _pain_fade == null or not _pain_fade.is_running():
		_pain.modulate.a = _resting_pain()


func _on_venom_changed(_is_poisoned: bool) -> void:
	_on_health_changed(player.health.value, player.health.config.maximum)


## A borda da tela fica avermelhada enquanto a vida está baixa.
func _resting_pain() -> float:
	var health := player.health
	return 0.55 * clampf(1.0 - health.value / (health.config.maximum * health.config.critical_ratio), 0.0, 1.0)


func _on_hurt(attack: Attack, _from: Vector3) -> void:
	_show_warning(attack.notice_key)
	if _pain_fade:
		_pain_fade.kill()
	_pain.modulate.a = 0.7
	_pain_fade = create_tween()
	_pain_fade.tween_interval(0.15)
	_pain_fade.tween_property(_pain, "modulate:a", 0.0, 1.2)


func _on_died(cause_key: String) -> void:
	_cause.text = cause_key
	_death.modulate.a = 0.0
	_death.visible = true
	_death_fade = create_tween()
	_death_fade.tween_interval(1.2)
	_death_fade.tween_property(_death, "modulate:a", 1.0, 1.5)


func _on_revived() -> void:
	if _death_fade:
		_death_fade.kill()
	_death_fade = create_tween()
	_death_fade.tween_property(_death, "modulate:a", 0.0, 1.0)
	_death_fade.tween_callback(_death.hide)


func _on_jump_denied() -> void:
	if _pulse:
		_pulse.kill()
	_bar.scale = Vector2.ONE
	_pulse = create_tween().set_loops(3)
	_pulse.tween_property(_bar, "scale", Vector2(1.06, 1.7), 0.12)
	_pulse.tween_property(_bar, "scale", Vector2.ONE, 0.18)
	_show_warning("WARNING_TOO_TIRED_TO_JUMP")


## Mostra um aviso por alguns segundos. O Label traduz sozinho, se for uma chave.
func _show_warning(text: String) -> void:
	_warning.text = text
	if _warning_fade:
		_warning_fade.kill()
	_warning.modulate.a = 1.0
	_warning_fade = create_tween()
	_warning_fade.tween_interval(WARNING_SECONDS)
	_warning_fade.tween_property(_warning, "modulate:a", 0.0, 0.4)
