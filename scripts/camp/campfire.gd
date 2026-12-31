class_name Campfire
extends Interactable
## Uma fogueira: queima galhos, aquece, clareia e afasta cobras e aranhas.
## Quem conta o tempo e a chuva é Camp.

signal went_out

const GROUP := &"campfire"

@export var config: CampConfig

## Segundos de fogo que restam.
var fuel := 0.0
var is_lit := false

var _soaked := 0.0
var _time := randf() * 10.0

@onready var _light: OmniLight3D = $Light
@onready var _brightness := _light.light_energy
@onready var _flames: GPUParticles3D = $Flames
@onready var _embers: MeshInstance3D = $Embers
@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _hiss: AudioStreamPlayer3D = $Hiss


func _ready() -> void:
	add_to_group(GROUP)
	_show_fire()


func _process(delta: float) -> void:
	if not is_lit:
		return
	_time += delta
	var flicker := 0.86 + 0.09 * sin(_time * 11.0) + 0.05 * sin(_time * 23.7 + 1.3)
	# No fim da lenha, a luz diminui: é hora de pôr outro galho.
	_light.light_energy = _brightness * flicker * lerpf(0.35, 1.0, clampf(fuel / 60.0, 0.0, 1.0))


func light(seconds: float) -> void:
	fuel = minf(fuel + seconds, config.longest_fire)
	is_lit = true
	_soaked = 0.0
	_show_fire()


func can_feed() -> bool:
	return fuel + config.branch_seconds <= config.longest_fire + 1.0


## Queima a lenha. "rain" é a chuva que cai direto no fogo.
func advance(seconds: float, rain: float) -> void:
	if not is_lit:
		return
	fuel = maxf(fuel - seconds, 0.0)
	_soaked = _soaked + seconds * rain if rain > 0.05 else 0.0
	if _soaked >= config.rain_seconds:
		_hiss.play()
		_put_out()
	elif fuel <= 0.0:
		_put_out()


## Distância até a fogueira acesa mais próxima; INF se não houver.
static func nearest(tree: SceneTree, point: Vector3) -> float:
	var best := INF
	for fire: Campfire in tree.get_nodes_in_group(GROUP):
		if fire.is_lit:
			best = minf(best, fire.global_position.distance_to(point))
	return best


func prompt_key() -> String:
	return "PROMPT_FEED_FIRE" if is_lit else "PROMPT_LIGHT_FIRE"


func save_state() -> Array:
	return [fuel, is_lit]


func load_state(state: Array) -> void:
	fuel = state[0]
	is_lit = state[1]
	_show_fire()


func _put_out() -> void:
	is_lit = false
	_show_fire()
	went_out.emit()


func _show_fire() -> void:
	_light.visible = is_lit
	_flames.emitting = is_lit
	_embers.visible = is_lit
	if is_lit != _sound.playing:
		_sound.playing = is_lit


func _model() -> Node:
	return $Model
