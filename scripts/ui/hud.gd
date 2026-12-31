class_name Hud
extends CanvasLayer
## Barras de vida, água, comida e stamina, avisos e comando do botão de ação.
## Só escuta os Signals do jogador; nenhuma regra do jogo fica aqui.

const NORMAL_COLOR := Color(0.86, 0.84, 0.72)
const TIRED_COLOR := Color(0.90, 0.48, 0.22)
const HEALTHY_COLOR := Color(0.72, 0.80, 0.62)
const CRITICAL_COLOR := Color(0.84, 0.24, 0.17)
const POISONED_COLOR := Color(0.66, 0.68, 0.22)
const NEED_COLORS: Array[Color] = [NORMAL_COLOR, TIRED_COLOR, CRITICAL_COLOR, CRITICAL_COLOR]
const WARNING_SECONDS := 2.0
## Altura do comando acima do item, em metros.
const PROMPT_LIFT := 0.22

@export var player: Player
## Opcionais: a área de testes não tem salvamento nem tempo.
@export var save_game: SaveGame
@export var clock: DayCycle
@export var weather: Weather

var _pulse: Tween
var _warning_fade: Tween
var _pain_fade: Tween
var _death_fade: Tween
var _save_fade: Tween
var _target: PickupItem
var _using_gamepad := false

@onready var _bar: ProgressBar = %StaminaBar
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _thirst_bar: ProgressBar = %ThirstBar
@onready var _hunger_bar: ProgressBar = %HungerBar
@onready var _pain: TextureRect = %Pain
@onready var _death: ColorRect = %Death
@onready var _cause: Label = %Cause
@onready var _warning: Label = %Warning
@onready var _prompt: Label = %Prompt
@onready var _save_notice: Label = %SaveNotice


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
	player.drinking.available_changed.connect(_on_water_changed)
	player.not_hungry.connect(_show_warning.bind("NOTICE_NOT_HUNGRY"))
	_watch_need(player.thirst, _thirst_bar)
	_watch_need(player.hunger, _hunger_bar)
	_save_notice.modulate.a = 0.0
	if save_game:
		save_game.saved.connect(_show_save_notice.bind("NOTICE_SAVED"))
		save_game.failed.connect(_show_save_notice.bind("NOTICE_SAVE_FAILED"))
		save_game.damage_found.connect(_show_save_notice.bind("NOTICE_SAVE_DAMAGED"))
	if weather:
		weather.rain_coming.connect(_show_warning.bind("NOTICE_RAIN_COMING"))
	if clock:
		clock.night_changed.connect(_on_night_changed)
	_pain.modulate.a = 0.0
	_death.visible = false
	_on_health_changed(player.health.value, player.health.config.maximum)
	_on_target_changed(null)
	_on_stamina_changed(player.stamina.value, player.stamina.config.maximum)
	_on_tired_changed(player.stamina.is_tired)


func _process(_delta: float) -> void:
	if not _prompt.visible:
		return
	var place := _target.global_position if _target else player.drinking.water_point
	var camera := get_viewport().get_camera_3d()
	var point := camera.unproject_position(place + Vector3.UP * PROMPT_LIFT)
	_prompt.position = point - Vector2(_prompt.size.x / 2.0, _prompt.size.y)


## Mostra o botão do aparelho que o jogador está usando.
func _input(event: InputEvent) -> void:
	var gamepad := event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5
	var keyboard := event is InputEventKey or event is InputEventMouse
	if gamepad != _using_gamepad and (gamepad or keyboard):
		_using_gamepad = gamepad
		_update_prompt()


func _on_target_changed(item: PickupItem) -> void:
	_target = item
	_update_prompt()


func _on_water_changed(_is_available: bool) -> void:
	_update_prompt()


## Diz o que o botão de ação faz agora: pegar, comer ou beber.
func _update_prompt() -> void:
	_prompt.visible = _target != null or player.drinking.is_available
	if not _prompt.visible:
		return
	var key := "PROMPT_DRINK"
	if _target:
		key = "PROMPT_EAT" if _target.data.is_food() else "PROMPT_PICK_UP"
	_prompt.text = tr(key).format({
		"button": tr("BUTTON_INTERACT_GAMEPAD" if _using_gamepad else "BUTTON_INTERACT_KEYBOARD"),
		"item": tr(_target.data.name_key) if _target else "",
	})
	_prompt.reset_size()


func _on_picked(data: ItemData) -> void:
	_show_warning(tr("NOTICE_ATE" if data.is_food() else "NOTICE_PICKED_UP").format({"item": tr(data.name_key)}))


## A barra acompanha a necessidade, e um aviso aparece quando ela piora.
func _watch_need(need: Need, bar: ProgressBar) -> void:
	var refresh := func(value: float, maximum: float) -> void:
		bar.max_value = maximum
		bar.value = value
	var react := func(level: Need.Level, previous: Need.Level) -> void:
		bar.self_modulate = NEED_COLORS[level]
		if level > previous:
			_show_warning(need.notice_key())
	need.changed.connect(refresh)
	need.level_changed.connect(react)
	refresh.call(need.value, need.config.maximum)
	bar.self_modulate = NEED_COLORS[need.level]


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


func _on_night_changed(is_night: bool) -> void:
	_show_warning("NOTICE_NIGHT" if is_night else "NOTICE_MORNING")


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


## Fica no canto, longe dos avisos do corpo: salvar não pede reação.
func _show_save_notice(key: String) -> void:
	_save_notice.text = key
	if _save_fade:
		_save_fade.kill()
	_save_notice.modulate.a = 1.0
	_save_fade = create_tween()
	_save_fade.tween_interval(WARNING_SECONDS if key == "NOTICE_SAVED" else 6.0)
	_save_fade.tween_property(_save_notice, "modulate:a", 0.0, 0.8)
