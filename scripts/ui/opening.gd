class_name Opening
extends CanvasLayer
## Começo de um jogo novo: o prólogo e o despertar depois da queda.
##
## O prólogo pausa o jogo e espera quem lê. O despertar dura WAKE_SECONDS, com
## o jogo já correndo: primeiro pelos olhos de Arthur, caído; depois, de fora,
## enquanto ele se levanta. Quem continua um jogo salvo não passa por aqui.

signal finished

enum Stage { OFF, PROLOGUE, WAKING }

const LINES: Array[String] = ["PROLOGUE_ARTHUR", "PROLOGUE_EMANUELLE", "PROLOGUE_FLIGHT", "PROLOGUE_STORM", "PROLOGUE_FALL"]
const FADE_SECONDS := 1.2
## Leitura sem pressa, em letras por segundo, e o tempo mínimo de cada trecho.
const LETTERS_PER_SECOND := 17.0
const LEAST_SECONDS := 2.5

const WAKE_SECONDS := 5.0
## Abertura dos olhos ao longo do despertar: [segundo, de 0 a 1].
const EYES: Array[Vector2] = [
	Vector2(0.5, 0.0), Vector2(1.0, 0.28), Vector2(1.4, 0.0),
	Vector2(1.7, 0.0), Vector2(2.3, 0.7), Vector2(2.9, 0.75), Vector2(3.15, 0.0),
]
## Aqui, com os olhos fechados, a vista passa para fora dele.
const CUT := 3.2
const RISE := 3.7
## Altura dos olhos e inclinação da cabeça de quem está caído de lado.
const EYE_HEIGHT := 0.2
const HEAD_TILT := 62.0
const RAIN_VOLUME := -16.0

@export var player: Player
@export var save_game: SaveGame
@export var start_panel: StartPanel
## O que só aparece quando ele já está de pé.
@export var interface: Array[CanvasLayer] = []

var stage := Stage.OFF

var _shown := 0
var _time := 0.0
var _has_groaned := false
var _has_risen := false

@onready var _shade: ColorRect = %Shade
@onready var _page: Control = %Page
@onready var _text: VBoxContainer = %Text
@onready var _hint: Label = %Hint
@onready var _eyelids: ColorRect = %Eyelids
@onready var _eyes: Camera3D = %Eyes
@onready var _groan: AudioStreamPlayer = %Groan
@onready var _rain: AudioStreamPlayer = %Rain


func _ready() -> void:
	visible = false
	set_process(false)
	start_panel.new_game_started.connect(play)
	# Como no salvamento: testes e ferramentas abrem esta cena dentro de outra
	# e não passam pela abertura.
	if get_tree().current_scene == owner and not save_game.has_saved_game():
		play.call_deferred()


func play() -> void:
	stage = Stage.PROLOGUE
	visible = true
	set_process(true)
	get_tree().paused = true
	_show_interface(false)
	_shade.visible = true
	_shade.modulate.a = 1.0
	_page.visible = true
	_page.modulate.a = 1.0
	_eyelids.visible = false
	for line in _text.get_children():
		line.free()
	for key in LINES:
		var label := Label.new()
		label.text = key
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 21)
		label.add_theme_color_override("font_color", Color(0.86, 0.87, 0.82))
		label.modulate.a = 0.0
		_text.add_child(label)
	_shown = 0
	_time = 0.0
	_hint.text = "PROLOGUE_HINT"
	_rain.volume_db = RAIN_VOLUME
	_rain.play()


## Enquanto dura, nenhum comando chega ao jogo nem à faixa de itens.
func _input(event: InputEvent) -> void:
	if stage == Stage.OFF:
		return
	get_viewport().set_input_as_handled()
	if stage != Stage.PROLOGUE or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_cancel"):
		_wake()
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		advance()


## Mostra o próximo trecho; depois do último, acorda.
func advance() -> void:
	if _shown >= LINES.size() - 1:
		_wake()
		return
	(_text.get_child(_shown) as Label).modulate.a = 1.0
	_shown += 1
	_time = 0.0


func _process(delta: float) -> void:
	_time += delta
	if stage == Stage.PROLOGUE:
		_read()
	else:
		_open_eyes(delta)


## O último trecho espera: quem lê devagar não perde o fim.
func _read() -> void:
	var line := _text.get_child(_shown) as Label
	line.modulate.a = smoothstep(0.0, FADE_SECONDS, _time)
	var is_last := _shown == LINES.size() - 1
	if is_last:
		_hint.text = "PROLOGUE_START_HINT"
	elif _time > maxf(tr(line.text).length() / LETTERS_PER_SECOND, LEAST_SECONDS) + FADE_SECONDS:
		advance()


func _wake() -> void:
	stage = Stage.WAKING
	_time = 0.0
	_has_groaned = false
	_has_risen = false
	_page.visible = false
	_eyelids.visible = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.is_browsing = true
	player.lie_down()
	var way := player.view_direction()
	_eyes.global_position = player.global_position + way * 1.0 + Vector3.UP * EYE_HEIGHT
	_eyes.make_current()


func _open_eyes(delta: float) -> void:
	var material := _eyelids.material as ShaderMaterial
	material.set_shader_parameter(&"open", _eyes_at(_time))
	material.set_shader_parameter(&"blur", 4.0 * (1.0 - smoothstep(0.8, 2.8, _time)))
	_rain.volume_db -= delta * 12.0
	var way := player.view_direction()
	# A cabeça se endireita um pouco, balançando.
	var tilt := HEAD_TILT - 18.0 * smoothstep(1.5, 3.0, _time) + sin(_time * 2.3) * 2.0
	_eyes.global_basis = Basis.looking_at(way + Vector3.UP * 0.1) * Basis(Vector3.BACK, deg_to_rad(tilt))
	if _time > 0.5 and not _has_groaned:
		_has_groaned = true
		_groan.play()
	# A cortina preta só volta para cobrir a troca de câmera.
	_shade.modulate.a = 0.0 if _time < CUT - 0.05 else 1.0 - smoothstep(CUT + 0.05, CUT + 0.6, _time)
	if _time >= CUT and _eyelids.visible:
		_eyelids.visible = false
		_eyes.clear_current()
	if _time >= RISE and not _has_risen:
		_has_risen = true
		player.stand_up()
	if _time >= WAKE_SECONDS:
		_finish()


func _eyes_at(time: float) -> float:
	for i in range(1, EYES.size()):
		if time < EYES[i].x:
			return lerpf(EYES[i - 1].y, EYES[i].y, smoothstep(EYES[i - 1].x, EYES[i].x, time))
	return 0.0


func _finish() -> void:
	stage = Stage.OFF
	visible = false
	set_process(false)
	_rain.stop()
	player.is_browsing = false
	_show_interface(true)
	finished.emit()


func _show_interface(shown: bool) -> void:
	for layer in interface:
		layer.visible = shown
