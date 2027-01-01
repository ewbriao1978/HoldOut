class_name Sleep
extends CanvasLayer
## Dormir em uma cama de folhas: a noite passa acelerada, e ele acorda.
##
## Enquanto ele dorme, uma câmera parada mostra a cama, a luz que muda e o
## relógio girando. Sob um teto, dorme a qualquer hora.
##
## As horas dormidas são simuladas de segundo em segundo com as mesmas classes
## do jogo: relógio, tempo, fogo e corpo. Por isso, a chuva ou a sede acordam.

signal woke(reason: String)

enum Stage { AWAKE, CLOSING, PASSING, DARK, OPENING }

const RESTED := "SLEEP_RESTED"
const CLOSE_SECONDS := 1.2
## Quanto dura, na tela, a noite acelerada, e quanto leva para clarear ou escurecer.
const PASS_SECONDS := 8.0
const FADE_SECONDS := 0.8
const SKY_SECONDS := 0.2
const DARK_SECONDS := 2.6
const OPEN_SECONDS := 2.4
## Momento, ao abrir os olhos, em que ele se levanta.
const RISE := 0.9
## Nenhum sono passa disto, em segundos do relógio do jogo.
const LONGEST := 3000
const POINT := "Bed"
## Acorda com o dia já claro, um pouco depois de o sol nascer.
const WAKE_HOUR := 6.5

@export var player: Player
@export var clock: DayCycle
@export var weather: Weather
@export var exposure: Exposure
@export var atmosphere: Atmosphere
@export var camp: Camp
@export var save_game: SaveGame
@export var config: CampConfig
@export var interface: Array[CanvasLayer] = []

var stage := Stage.AWAKE

var _bed: LeafBed
var _time := 0.0
var _has_risen := false
var _reason := ""
var _slept := 0
## Segundos do jogo que passam por segundo na tela.
var _pace := 0.0
var _slack := 0.0
var _sky_time := 0.0
## Dorme até o próximo amanhecer, e não só até descansar.
var _until_dawn := false
var _first_day := 0
var _thirst := 0
var _hunger := 0
## A câmera do jogo, que volta ao acordar.
var _view: Camera3D

@onready var _shade: ColorRect = %Shade
@onready var _text: Label = %Text
@onready var _watcher: Camera3D = %Watcher
@onready var _dial: DayDial = %DayDial


func _ready() -> void:
	visible = false
	_dial.clock = clock
	_dial.visible = false
	player.bed_used.connect(start)
	player.health.hurt.connect(func(_attack: Attack, _from: Vector3) -> void: _interrupt())
	player.health.died.connect(func(_cause: String) -> void: _interrupt())


## Enquanto dorme, nenhum comando chega ao jogo.
func _input(_event: InputEvent) -> void:
	if stage != Stage.AWAKE:
		get_viewport().set_input_as_handled()


## Por que ele não pode dormir agora: a chave de um aviso, ou vazio.
func refusal(bed: LeafBed) -> String:
	if player.health.is_poisoned():
		return "NOTICE_SLEEP_VENOM"
	if save_game.is_danger_near() and not is_peaceful(bed):
		return "NOTICE_SLEEP_DANGER"
	if camp.rain_at(bed.global_position) > 0.0:
		return "NOTICE_SLEEP_RAIN"
	if player.thirst.level == Need.Level.EMPTY or player.hunger.level == Need.Level.EMPTY:
		return "NOTICE_SLEEP_NEED"
	if not clock.is_night() and not exposure.rain.is_covered(bed.global_position) and player.condition.awake_minutes < config.sleepy_after:
		return "NOTICE_NOT_SLEEPY"
	return ""


## Um teto e um fogo aceso ao lado: nem a chuva nem os bichos incomodam.
func is_peaceful(bed: LeafBed) -> bool:
	return exposure.rain.is_covered(bed.global_position) and Campfire.nearest(get_tree(), bed.global_position) < config.scares


func start(bed: LeafBed) -> void:
	var problem := refusal(bed)
	if stage != Stage.AWAKE or problem:
		player.notice.emit(problem)
		return
	_bed = bed
	player.is_asleep = true
	player.is_browsing = true
	_text.text = ""
	_shade.modulate.a = 0.0
	visible = true
	_show_interface(false)
	_go(Stage.CLOSING)


func _physics_process(delta: float) -> void:
	_time += delta
	match stage:
		Stage.CLOSING:
			_shade.modulate.a = smoothstep(0.0, CLOSE_SECONDS, _time)
			if _time >= CLOSE_SECONDS:
				player.lie_on(_bed)
				_begin()
				_go(Stage.PASSING)
		Stage.PASSING:
			_sleep(delta)
			_shade.modulate.a = 1.0 - smoothstep(0.0, FADE_SECONDS, _time)
			if _reason:
				_wake()
				_go(Stage.DARK)
		Stage.DARK:
			_shade.modulate.a = maxf(_shade.modulate.a, smoothstep(0.0, FADE_SECONDS, _time))
			if _shade.modulate.a >= 1.0:
				_stop_watching()
			_text.modulate.a = smoothstep(0.0, 0.5, _time) * (1.0 - smoothstep(DARK_SECONDS - 0.5, DARK_SECONDS, _time))
			if _time >= DARK_SECONDS:
				_has_risen = false
				_go(Stage.OPENING)
		Stage.OPENING:
			_shade.modulate.a = 1.0 - smoothstep(0.0, 1.4, _time)
			if _time >= RISE and not _has_risen:
				_has_risen = true
				player.stand_up()
			if _time >= OPEN_SECONDS:
				_finish()


func _begin() -> void:
	# Trovões e avisos do que aconteceu dormindo não tocam todos de uma vez.
	weather.set_block_signals(true)
	clock.set_block_signals(true)
	player.condition.is_asleep = true
	_thirst = player.thirst.level
	_hunger = player.hunger.level
	_until_dawn = clock.is_night() or exposure.rain.is_covered(_bed.global_position)
	_first_day = clock.day()
	_reason = ""
	_slept = 0
	_slack = 0.0
	var rest := player.condition.awake_minutes * 60.0 / player.condition.config.sleep_rest
	_pace = maxf(clock.seconds_to(WAKE_HOUR) if _until_dawn else rest, rest) / PASS_SECONDS
	_watcher.global_transform = _best_view()
	_view = get_viewport().get_camera_3d()
	_watcher.make_current()
	_dial.visible = true


## Passa as horas deste quadro, de segundo em segundo, até algo o acordar.
func _sleep(delta: float) -> void:
	_slack += _pace * delta
	while _slack >= 1.0 and _reason == "":
		_slack -= 1.0
		_slept += 1
		clock.advance(1.0)
		weather.advance(1.0)
		camp.advance(1.0)
		exposure.update()
		player.condition.advance(1.0, false, true)
		player.thirst.advance(1.0)
		player.hunger.advance(1.0)
		player.health.advance(1.0)
		_reason = _wake_reason()
	# O céu inteiro é caro de refazer: algumas vezes por segundo bastam.
	_sky_time += delta
	if _sky_time >= SKY_SECONDS:
		_sky_time = 0.0
		atmosphere.refresh()


func _wake_reason() -> String:
	if camp.rain_at(_bed.global_position) > 0.0:
		return "SLEEP_RAIN"
	if player.thirst.level > _thirst and player.thirst.level >= Need.Level.CRITICAL:
		return "SLEEP_THIRST"
	if player.hunger.level > _hunger and player.hunger.level >= Need.Level.CRITICAL:
		return "SLEEP_HUNGER"
	var is_day := not clock.is_night() and (not _until_dawn or clock.day() > _first_day and clock.hour() >= WAKE_HOUR)
	if _slept >= LONGEST or player.condition.awake_minutes <= 0.0 and is_day:
		return RESTED
	return ""


func _wake() -> void:
	_stop_sleeping()
	player.stamina.refill()
	atmosphere.refresh()
	_text.text = tr("SLEEP_HOUR").format({"hour": int(clock.hour())}) + "\n" + tr(_reason)
	woke.emit(_reason)


func _stop_sleeping() -> void:
	player.condition.is_asleep = false
	weather.set_block_signals(false)
	clock.set_block_signals(false)


func _stop_watching() -> void:
	if _watcher.current:
		_view.make_current()
	_dial.visible = false


## Procura em volta da cama o lugar de onde se vê Arthur e, atrás dele, o
## espaço mais aberto: no abrigo, a câmera fica no fundo e olha para a mata.
func _best_view() -> Transform3D:
	var space := player.get_world_3d().direct_space_state
	var head := _bed.global_position + Vector3.UP * 0.7
	var best := Transform3D(Basis.IDENTITY, head + Vector3(0.01, 2.0, 0.0)).looking_at(head)
	var most := -INF
	for i in 16:
		var way := Vector3.BACK.rotated(Vector3.UP, i * TAU / 16.0)
		var near := _free_length(space, head, (way + Vector3.UP * 0.25).normalized(), 2.8)
		var far := _free_length(space, head, -way, 12.0)
		if near >= 1.3 and near * 2.0 + far > most:
			most = near * 2.0 + far
			best = Transform3D(Basis.IDENTITY, head + (way + Vector3.UP * 0.25).normalized() * near).looking_at(head + Vector3.DOWN * 0.1)
	return best


## Até onde uma esfera passa: um vão estreito entre pedras não serve à câmera.
func _free_length(space: PhysicsDirectSpaceState3D, from: Vector3, way: Vector3, length: float) -> float:
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = from
	query.motion = way * length
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	return space.cast_motion(query)[0] * length


func _go(next: Stage) -> void:
	stage = next
	_time = 0.0


## Um golpe acorda na hora.
func _interrupt() -> void:
	if stage == Stage.AWAKE:
		return
	if stage == Stage.PASSING:
		_stop_sleeping()
	if stage != Stage.CLOSING and not _has_risen and not player.health.is_dead:
		player.stand_up()
	_bed = null
	_finish()


func _finish() -> void:
	stage = Stage.AWAKE
	_stop_watching()
	visible = false
	player.is_asleep = false
	player.is_browsing = false
	_show_interface(true)
	# Só um lugar coberto é seguro para marcar o ponto de volta.
	if is_instance_valid(_bed) and exposure.rain.is_covered(_bed.global_position):
		save_game.save_soon(POINT)


func _show_interface(shown: bool) -> void:
	for layer in interface:
		layer.visible = shown
