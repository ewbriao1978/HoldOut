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
## Tempo dos detalhes do objetivo; o título fica sempre, mais apagado. Com Tab
## ou a bolsa aberta, os detalhes ficam enquanto durar.
const OBJECTIVE_SECONDS := 12.0
const TITLE_REST := 0.7
const CONDITION_NOTICES: Dictionary[Condition.Kind, String] = {
	Condition.Kind.PAIN: "NOTICE_PAIN",
	Condition.Kind.COLD: "NOTICE_COLD",
	Condition.Kind.HEAT: "NOTICE_HEAT",
	Condition.Kind.FATIGUE: "NOTICE_FATIGUE",
	Condition.Kind.RESERVE: "NOTICE_RESERVE",
}
## Altura do comando acima do item, em metros.
const PROMPT_LIFT := 0.22

@export var player: Player
## Opcionais: a área de testes não tem salvamento nem tempo.
@export var save_game: SaveGame
@export var clock: DayCycle
@export var weather: Weather
@export var objectives: ObjectiveManager

var _pulse: Tween
var _warning_fade: Tween
var _pain_fade: Tween
var _pain_notice: Tween
var _death_fade: Tween
var _save_fade: Tween
var _objective_fade: Tween
## Títulos dos objetivos concluídos que ainda não foram mostrados.
var _done: Array[String] = []
var _is_objective_due := false
var _is_peeking := false
var _target: Interactable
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
@onready var _objective: Control = %Objective
## A reserva não tem ícone: aparece no corpo e, depois, no diário.
@onready var _condition_icons: Dictionary[Condition.Kind, TextureRect] = {
	Condition.Kind.PAIN: %PainIcon,
	Condition.Kind.COLD: %ColdIcon,
	Condition.Kind.HEAT: %HeatIcon,
	Condition.Kind.FATIGUE: %FatigueIcon,
}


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
	player.searched.connect(_on_searched)
	player.consumed.connect(_on_consumed)
	player.bag_full.connect(func() -> void:
		_on_notice("NOTICE_BAG_FULL" if player.inventory.has_backpack else "NOTICE_POCKETS_FULL"))
	player.inventory.changed.connect(_update_prompt)
	player.bottle_empty.connect(_show_warning.bind("WARNING_BOTTLE_EMPTY"))
	player.notice.connect(_on_notice)
	player.bottle_filled.connect(_show_warning.bind("NOTICE_BOTTLE_FULL"))
	player.interactor.gave_up.connect(_show_warning.bind("WARNING_OUT_OF_REACH"))
	player.health.changed.connect(_on_health_changed)
	player.health.venom_changed.connect(_on_venom_changed)
	player.health.hurt.connect(_on_hurt)
	player.health.died.connect(_on_died)
	player.health.revived.connect(_on_revived)
	player.drinking.available_changed.connect(_on_water_changed)
	player.drinking.fill_changed.connect(_on_water_changed)
	player.not_hungry.connect(_show_warning.bind("NOTICE_NOT_HUNGRY"))
	player.not_thirsty.connect(_show_warning.bind("NOTICE_NOT_THIRSTY"))
	player.browsing_changed.connect(_update_prompt)
	player.not_wounded.connect(_show_warning.bind("NOTICE_NOT_WOUNDED"))
	player.treated.connect(_on_treated)
	player.condition.felt_changed.connect(_on_felt_changed)
	for kind in _condition_icons:
		_condition_icons[kind].visible = player.condition.is_felt(kind)
	_watch_need(player.thirst, _thirst_bar)
	_watch_need(player.hunger, _hunger_bar)
	_save_notice.modulate.a = 0.0
	if save_game:
		save_game.saved.connect(_show_save_notice.bind("NOTICE_SAVED"))
		save_game.failed.connect(_show_save_notice.bind("NOTICE_SAVE_FAILED"))
		save_game.damage_found.connect(_show_save_notice.bind("NOTICE_SAVE_DAMAGED"))
	if weather:
		weather.rain_coming.connect(_show_warning.bind("NOTICE_RAIN_COMING"))
	(%DayDial as DayDial).clock = clock
	if clock:
		clock.night_changed.connect(_on_night_changed)
	if objectives:
		objectives.state_changed.connect(_on_objective_changed)
		objectives.restored.connect(_on_objectives_restored)
		# Volta a aparecer depois do despertar e do sono.
		visibility_changed.connect(func() -> void:
			if visible:
				_show_objective())
	_pain.modulate.a = 0.0
	_death.visible = false
	_on_health_changed(player.health.value, player.health.config.maximum)
	_on_target_changed(null)
	_on_stamina_changed(player.stamina.value, player.stamina.config.maximum)
	_on_tired_changed(player.stamina.is_tired)


func _process(_delta: float) -> void:
	_peek_objective()
	if not _prompt.visible:
		return
	var place := _target.global_position if is_instance_valid(_target) else player.drinking.water_point
	var camera := get_viewport().get_camera_3d()
	var point := camera.unproject_position(place + Vector3.UP * PROMPT_LIFT)
	# Com um item escolhido, o botão de ação é dele.
	_prompt.modulate.a = 0.0 if player.chosen and not _target is LeafBed else 1.0
	# Um lugar fora da vista ainda vale: o texto fica na borda da tela.
	var screen := get_viewport().get_visible_rect().size
	if camera.is_position_behind(place):
		point = screen * Vector2(0.5, 0.75)
	var corner := point - Vector2(_prompt.size.x / 2.0, _prompt.size.y)
	_prompt.position = corner.clamp(Vector2(24.0, 170.0), screen - _prompt.size - Vector2(24.0, 130.0))


## Mostra o botão do aparelho que o jogador está usando.
func _input(event: InputEvent) -> void:
	var gamepad := event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5
	var keyboard := event is InputEventKey or event is InputEventMouse
	if gamepad != _using_gamepad and (gamepad or keyboard):
		_using_gamepad = gamepad
		_update_prompt()


func _on_target_changed(item: Interactable) -> void:
	_target = item
	_update_prompt()


func _on_water_changed(_is_available: bool) -> void:
	_update_prompt()


## Diz o que os botões fazem agora: pegar, revistar, beber ou encher.
func _update_prompt() -> void:
	var lines: Array[String] = []
	# O alvo pode ter sumido do mundo antes de o aviso chegar.
	if not is_instance_valid(_target):
		_target = null
	if _target is Stash:
		lines.append(_prompt_line(_target.prompt_key(), "INTERACT", _target.name_key))
	elif _target is CampSpot:
		var kind := (_target as CampSpot).kind
		lines.append(_prompt_line(_target.prompt_key(), "INTERACT").format({"have": mini(player.inventory.count(kind.item), kind.amount), "need": kind.amount}))
	elif _target and not _target is PickupItem:
		lines.append(_prompt_line(_target.prompt_key(), "INTERACT"))
	elif _target:
		if not player.inventory.can_add(_target.data):
			lines.append(tr("PROMPT_NO_ROOM"))
		lines.append(_prompt_line("PROMPT_FOOD" if _target.data.is_food() else "PROMPT_PICK_UP", "INTERACT", _target.data.name_key))
	else:
		if player.drinking.is_available:
			lines.append(_prompt_line("PROMPT_DRINK", "INTERACT"))
		if player.drinking.can_fill:
			lines.append(_prompt_line("PROMPT_FILL", "BOTTLE"))
	# Com a bolsa aberta, estes botões são dela.
	_prompt.visible = not lines.is_empty() and not player.is_browsing
	_prompt.text = "\n".join(lines)
	_prompt.reset_size()


func _prompt_line(key: String, button: String, name_key := "") -> String:
	return tr(key).format({
		"button": tr("BUTTON_%s_%s" % [button, "GAMEPAD" if _using_gamepad else "KEYBOARD"]),
		"item": tr(name_key) if name_key else "",
	})


func _on_picked(data: ItemData) -> void:
	if data.id == Inventory.BACKPACK:
		_on_notice("NOTICE_BACKPACK")
	elif not player.interactor.is_eating:
		_show_warning(tr("NOTICE_PICKED_UP").format({"item": tr(data.name_key)}))


func _on_consumed(data: ItemData, left: int) -> void:
	_show_warning(tr("NOTICE_ATE" if data.is_food() else "NOTICE_DRANK").format({"item": tr(data.name_key), "left": left}))


## Conta o que saiu do lugar revistado e se algo ficou por falta de espaço.
func _on_searched(stash: Stash, taken: Array[ItemData]) -> void:
	var parts: Array[String] = []
	if stash.notice_key:
		parts.append(tr(stash.notice_key))
	var names: Array[String] = []
	for data in taken:
		var count := taken.count(data)
		var text := tr(data.name_key) if count == 1 else tr("UI_AMOUNT").format({"item": tr(data.name_key), "count": count})
		if text not in names:
			names.append(text)
	if not names.is_empty():
		parts.append(tr("NOTICE_PICKED_UP").format({"item": ", ".join(names)}) + ".")
	if not stash.remaining.is_empty():
		parts.append(tr("WARNING_BAG_FULL") + "." if taken.is_empty() else tr("NOTICE_LEFT_BEHIND"))
		if not player.inventory.has_backpack:
			parts.append(tr("NOTICE_NEED_BACKPACK"))
	_show_warning(" ".join(parts), 5.0)


func _on_treated(was_venom: bool) -> void:
	_show_warning("NOTICE_VENOM_WEAKENED" if was_venom else "NOTICE_BANDAGED")


## O ícone fica enquanto o problema durar; o aviso, só na chegada.
func _on_felt_changed(kind: Condition.Kind, is_felt: bool) -> void:
	if _condition_icons.has(kind):
		_condition_icons[kind].visible = is_felt
	# Logo após um golpe, a dor espera o aviso dele: veja _on_hurt().
	if is_felt and (kind != Condition.Kind.PAIN or not player.health.is_staggered()):
		_show_warning(CONDITION_NOTICES[kind], 3.0)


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
	if _pain_notice:
		_pain_notice.kill()
	_pain_notice = create_tween()
	_pain_notice.tween_interval(WARNING_SECONDS + 0.4)
	_pain_notice.tween_callback(_tell_pain)
	if _pain_fade:
		_pain_fade.kill()
	_pain.modulate.a = 0.7
	_pain_fade = create_tween()
	_pain_fade.tween_interval(0.15)
	_pain_fade.tween_property(_pain, "modulate:a", 0.0, 1.2)


func _tell_pain() -> void:
	if player.condition.is_felt(Condition.Kind.PAIN) and not player.health.is_dead:
		_show_warning(CONDITION_NOTICES[Condition.Kind.PAIN], 3.0)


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


## Um texto mais comprido fica mais tempo.
func _on_notice(text: String) -> void:
	_show_warning(text, maxf(WARNING_SECONDS, tr(text).length() * 0.06))


## Mostra um aviso por alguns segundos. O Label traduz sozinho, se for uma chave.
func _show_warning(text: String, seconds := WARNING_SECONDS) -> void:
	_warning.text = text
	if _warning_fade:
		_warning_fade.kill()
	_warning.modulate.a = 1.0
	_warning_fade = create_tween()
	_warning_fade.tween_interval(seconds)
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


## Uma ação pode mudar vários objetivos de uma vez: espera todos e mostra só
## uma mensagem.
func _on_objective_changed(id: StringName, state: ObjectiveManager.State) -> void:
	if state == ObjectiveManager.State.COMPLETED:
		for objective in objectives.objectives:
			if objective.id == id:
				_done.append(objective.title_key)
	if state in [ObjectiveManager.State.COMPLETED, ObjectiveManager.State.ACTIVE] and not _is_objective_due:
		_is_objective_due = true
		_tell_objective.call_deferred()


## Escondida, a interface guarda a notícia para quando voltar.
func _tell_objective() -> void:
	_is_objective_due = false
	if visible:
		_show_objective()


func _on_objectives_restored() -> void:
	_done.clear()
	_show_objective()


func _show_objective() -> void:
	_fill_objective()
	_objective.modulate.a = 1.0
	for label: Control in _objective.get_children():
		label.modulate.a = 1.0
	if not _is_peeking:
		_fade_objective(OBJECTIVE_SECONDS)


func _fade_objective(delay: float) -> void:
	if _objective_fade:
		_objective_fade.kill()
	_objective_fade = create_tween()
	_objective_fade.tween_interval(delay)
	_objective_fade.tween_property(%ObjectiveDone, "modulate:a", 0.0, 0.8)
	_objective_fade.parallel().tween_property(%ObjectiveText, "modulate:a", 0.0, 0.8)
	_objective_fade.parallel().tween_property(%ObjectiveTitle, "modulate:a", TITLE_REST, 0.8)


## Quem esqueceu o que fazer olha a bolsa.
func _peek_objective() -> void:
	# Escondida, como no sono, não conta: ao voltar, a notícia dura o tempo todo.
	var wants := visible and objectives != null and (player.is_browsing or Input.is_action_pressed(&"show_cursor"))
	if wants == _is_peeking:
		return
	_is_peeking = wants
	if wants:
		if _objective_fade:
			_objective_fade.kill()
		if (%ObjectiveText as Label).modulate.a < 1.0 or _objective.modulate.a < 1.0:
			_show_objective()
	else:
		_fade_objective(0.0)


## O que acabou de ser feito e o próximo passo.
func _fill_objective() -> void:
	var done: Label = %ObjectiveDone
	var titles := _done.map(func(key: String) -> String: return tr("HUD_OBJECTIVE_DONE").format({"title": tr(key)}))
	var current := _current_objective()
	if current and not titles.is_empty():
		titles.append(tr("HUD_NEW_OBJECTIVE"))
	done.text = "\n".join(titles)
	done.visible = not titles.is_empty()
	_done.clear()
	for label: Label in [%ObjectiveTitle, %ObjectiveText]:
		label.visible = current != null or _is_finished()
	if current == null:
		(%ObjectiveTitle as Label).text = "OBJECTIVE_END"
		(%ObjectiveText as Label).text = "OBJECTIVE_END_DESCRIPTION"
	else:
		(%ObjectiveTitle as Label).text = current.title_key
		(%ObjectiveText as Label).text = current.description_key


## Verdadeiro quando não resta nenhum objetivo principal: a versão acaba ali.
func _is_finished() -> bool:
	return objectives.objectives.all(func(objective: Objective) -> bool:
		return objective.category == Objective.Category.SIDE or objectives.state_of(objective.id) == ObjectiveManager.State.COMPLETED)


## Entre os ativos, o de prioridade menor.
func _current_objective() -> Objective:
	var current: Objective = null
	for objective in objectives.objectives:
		if objectives.state_of(objective.id) == ObjectiveManager.State.ACTIVE and (current == null or objective.priority < current.priority):
			current = objective
	return current
