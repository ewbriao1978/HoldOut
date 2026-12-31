class_name Sleep
extends CanvasLayer
## Dormir em uma cama de folhas: a tela escurece, a noite passa e ele acorda.
##
## As horas dormidas são simuladas de segundo em segundo com as mesmas classes
## do jogo: relógio, tempo, fogo e corpo. Por isso, a chuva ou a sede acordam.

signal woke(reason: String)

enum Stage { AWAKE, CLOSING, DARK, OPENING }

const CLOSE_SECONDS := 1.6
const DARK_SECONDS := 2.6
const OPEN_SECONDS := 2.4
## Momento, ao abrir os olhos, em que ele se levanta.
const RISE := 0.9
## Nenhum sono passa disto, em segundos do relógio do jogo.
const LONGEST := 1500
const POINT := "Bed"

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

@onready var _shade: ColorRect = %Shade
@onready var _text: Label = %Text


func _ready() -> void:
	visible = false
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
	if save_game.is_danger_near():
		return "NOTICE_SLEEP_DANGER"
	if camp.rain_at(bed.global_position) > 0.0:
		return "NOTICE_SLEEP_RAIN"
	if player.thirst.level == Need.Level.EMPTY or player.hunger.level == Need.Level.EMPTY:
		return "NOTICE_SLEEP_NEED"
	if not clock.is_night() and player.condition.awake_minutes < config.sleepy_after:
		return "NOTICE_NOT_SLEEPY"
	return ""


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
				_sleep()
				_go(Stage.DARK)
		Stage.DARK:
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


## Passa as horas até ele acordar, descansado ou por algum motivo.
func _sleep() -> void:
	# Trovões e avisos do que aconteceu dormindo não tocam todos de uma vez.
	weather.set_block_signals(true)
	clock.set_block_signals(true)
	player.condition.is_asleep = true
	var thirst := player.thirst.level
	var hunger := player.hunger.level
	var seconds := 0
	var reason := ""
	while reason == "" and seconds < LONGEST:
		seconds += 1
		clock.advance(1.0)
		weather.advance(1.0)
		camp.advance(1.0)
		exposure.update()
		player.condition.advance(1.0, false, true)
		player.thirst.advance(1.0)
		player.hunger.advance(1.0)
		player.health.advance(1.0)
		if camp.rain_at(_bed.global_position) > 0.0:
			reason = "SLEEP_RAIN"
		elif player.thirst.level > thirst and player.thirst.level >= Need.Level.CRITICAL:
			reason = "SLEEP_THIRST"
		elif player.hunger.level > hunger and player.hunger.level >= Need.Level.CRITICAL:
			reason = "SLEEP_HUNGER"
		elif player.condition.awake_minutes <= 0.0 and not clock.is_night():
			reason = "SLEEP_RESTED"
	player.condition.is_asleep = false
	weather.set_block_signals(false)
	clock.set_block_signals(false)
	player.stamina.refill()
	atmosphere.refresh()
	_text.text = tr("SLEEP_HOUR").format({"hour": int(clock.hour())}) + "\n" + tr(reason if reason else "SLEEP_RESTED")
	woke.emit(reason)


func _go(next: Stage) -> void:
	stage = next
	_time = 0.0


## Um golpe acorda na hora.
func _interrupt() -> void:
	if stage == Stage.AWAKE:
		return
	if stage != Stage.CLOSING and not _has_risen and not player.health.is_dead:
		player.stand_up()
	_bed = null
	_finish()


func _finish() -> void:
	stage = Stage.AWAKE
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
