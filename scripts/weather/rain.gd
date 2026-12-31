class_name Rain
extends Node3D
## Gotas, respingos e sons do tempo. Acompanha a câmera: só chove perto dela.

## Raios lançados por instante de física para achar onde as gotas batem.
const SPLASH_RAYS := 9
const SPLASH_RADIUS := 9.0
const ROOF_HEIGHT := 7.0
const WORLD_AND_WATER := 9
## Volume, em decibéis, a menos sob um teto.
const SHELTERED := -9.0
const SILENCE := -60.0

@export var player: Player
@export var clock: DayCycle
@export var weather: Weather

## De 0 (céu aberto) a 1 (sob um teto), com mudança gradual.
var _cover := 0.0

@onready var _drops: GPUParticles3D = $Drops
@onready var _splashes: GPUParticles3D = $Splashes
@onready var _rain_sound: AudioStreamPlayer = $RainSound
@onready var _wind_sound: AudioStreamPlayer = $WindSound
@onready var _night_sound: AudioStreamPlayer = $NightSound
@onready var _thunder: AudioStreamPlayer = $Thunder


func _ready() -> void:
	weather.rain_coming.connect(_thunder.play)


func _physics_process(delta: float) -> void:
	var rain := weather.rain
	_drops.emitting = weather.is_raining()
	_drops.amount_ratio = clampf(rain, 0.05, 1.0)
	_cover = move_toward(_cover, 1.0 if is_covered(player.global_position) else 0.0, delta * 2.0)
	player.rain_exposure = rain * (1.0 - _cover)
	if weather.is_raining():
		_splash(ceili(SPLASH_RAYS * rain))
	_update_sounds()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		# Um pouco à frente, onde o jogador olha.
		_drops.global_position = camera.global_position - camera.global_basis.z * 5.0 + Vector3.UP * 5.0


## Verdadeiro se houver pedra ou destroço por cima. Folhas não contam.
func is_covered(point: Vector3) -> bool:
	var from := point + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF_HEIGHT, 1, [player.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Cada raio desce do alto e marca o que achar primeiro: chão, água ou teto.
func _splash(count: int) -> void:
	var space := get_world_3d().direct_space_state
	for i in count:
		var angle := randf() * TAU
		var away := sqrt(randf()) * SPLASH_RADIUS
		var top := player.global_position + Vector3(cos(angle) * away, ROOF_HEIGHT, sin(angle) * away)
		var query := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * ROOF_HEIGHT * 2.0, WORLD_AND_WATER)
		var hit := space.intersect_ray(query)
		if hit and hit.normal.y > 0.5:
			var place := Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.02)
			_splashes.emit_particle(place, Vector3.ZERO, Color.WHITE, Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION)


func _update_sounds() -> void:
	var roof := _cover * SHELTERED
	_set_volume(_rain_sound, weather.rain, -13.0 + roof)
	_set_volume(_wind_sound, weather.clouds, -17.0 + roof)
	# Os insetos cantam do anoitecer ao amanhecer e se calam com a chuva.
	var hour := clock.hour()
	var dark := maxf(smoothstep(17.6, 19.0, hour), 1.0 - smoothstep(5.0, 6.2, hour))
	_set_volume(_night_sound, dark * (1.0 - weather.clouds), -17.0)


func _set_volume(sound: AudioStreamPlayer, amount: float, loudest: float) -> void:
	sound.volume_db = maxf(loudest + linear_to_db(maxf(amount, 0.0001)), SILENCE)
	if amount > 0.01 and not sound.playing:
		sound.play(randf() * sound.stream.get_length())
	elif amount <= 0.01 and sound.playing:
		sound.stop()
