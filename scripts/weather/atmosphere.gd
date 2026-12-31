class_name Atmosphere
extends Node
## Transforma a hora e o tempo em luz, céu, névoa e chão molhado.
##
## Uma só luz faz o papel do sol e da lua. Elas se revezam no crepúsculo,
## quando a força é zero, e por isso a troca não aparece.

## Uma cor de céu nova obriga o Godot a refazer a luz refletida dele.
## Por isso, o céu muda em passos, e não a cada quadro.
const SKY_SECONDS := 1.0
## Horas em que a luz troca de astro.
const SUN_UP := 5.4
const SUN_DOWN := 18.6
## Abaixo desta altura, em graus, a luz atravessa muitas copas de uma vez, e
## desenhar as sombras custa o dobro. Um mapa menor as deixa mais suaves,
## como no fim da tarde, e devolve o desempenho.
const LOW_LIGHT := 46.0
## Com mais nuvens do que isto, a sombra mal aparece: também usa o menor.
const HEAVY_CLOUDS := 0.6
const LOW_SHADOWS := 1024

@export var clock: DayCycle
@export var weather: Weather
@export var sun: DirectionalLight3D
@export var world: WorldEnvironment
## Materiais que ignoram a luz e precisam escurecer à noite.
@export var unlit: Array[StandardMaterial3D]
@export var config: AtmosphereConfig

var _environment: Environment
var _sky: ProceduralSkyMaterial
var _sky_time := 0.0
var _shadow_size := 0


## Trabalha em cópias: o recurso da cena é compartilhado, e a noite de uma
## partida passaria para a seguinte.
func _ready() -> void:
	_environment = world.environment.duplicate()
	_environment.sky = _environment.sky.duplicate()
	_sky = _environment.sky.sky_material.duplicate()
	_environment.sky.sky_material = _sky
	_environment.ambient_light_color = config.night_ambient
	_environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	world.environment = _environment
	refresh()


func _process(delta: float) -> void:
	_sky_time += delta
	_update_light()
	if _sky_time > SKY_SECONDS:
		_update_sky()


## Aplica tudo na hora. Usado depois de um salto no tempo.
func refresh() -> void:
	_update_light()
	_update_sky()


func _update_light() -> void:
	var hour := clock.hour()
	var at := hour / 24.0
	var clouds := weather.clouds
	sun.rotation_degrees = _light_angle(hour)
	var is_soft := sun.rotation_degrees.x > -LOW_LIGHT or clouds > HEAVY_CLOUDS
	_set_shadow_size(LOW_SHADOWS if is_soft else _full_shadows())
	sun.light_color = config.light.sample(at)
	sun.light_energy = config.light_energy.sample(at) * lerpf(1.0, config.light_through_clouds, clouds)
	var ambient := config.ambient_energy.sample(at) * lerpf(1.0, config.ambient_through_clouds, clouds)
	_environment.ambient_light_energy = ambient
	_environment.ambient_light_sky_contribution = 1.0 - _darkness(at)
	_environment.fog_light_color = _clouded(config.fog.sample(at))
	_environment.fog_density = lerpf(config.clear_fog, config.rain_fog, maxf(clouds * 0.4, weather.rain))

	# O que os shaders desenham sem luz acompanha o brilho do horizonte.
	var noon := config.horizon.sample(0.5)
	var now := _clouded(config.horizon.sample(at))
	var tint := Color(now.r / noon.r, now.g / noon.g, now.b / noon.b)
	RenderingServer.global_shader_parameter_set(&"daylight", Vector3(tint.r, tint.g, tint.b))
	RenderingServer.global_shader_parameter_set(&"wetness", weather.wetness)
	RenderingServer.global_shader_parameter_set(&"rain", weather.rain)
	RenderingServer.global_shader_parameter_set(&"wind", lerpf(1.0, config.storm_wind, clouds))
	for material in unlit:
		material.albedo_color = Color(tint.r, tint.g, tint.b, material.albedo_color.a)


func _update_sky() -> void:
	_sky_time = 0.0
	var at := clock.hour() / 24.0
	var horizon := _clouded(config.horizon.sample(at))
	_sky.sky_top_color = _clouded(config.sky_top.sample(at)).lerp(horizon, weather.clouds * 0.7)
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	# As estrelas aparecem com o céu escuro e limpo.
	var dark := _darkness(at)
	_environment.fog_sky_affect = lerpf(config.day_haze, config.night_haze, dark * (1.0 - weather.clouds))
	_sky.sky_cover_modulate = Color(1.0, 1.0, 1.0) * dark * (1.0 - weather.clouds)


func _full_shadows() -> int:
	return ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")


func _set_shadow_size(size: int) -> void:
	if size != _shadow_size:
		_shadow_size = size
		RenderingServer.directional_shadow_atlas_set_size(size, true)


## De 0, com o céu claro, a 1, noite fechada.
func _darkness(at: float) -> float:
	return 1.0 - smoothstep(0.13, 0.45, config.horizon.sample(at).get_luminance())


## Com nuvens, a cor perde força e fica cinzenta.
func _clouded(color: Color) -> Color:
	var grey := color.get_luminance()
	return color.lerp(Color(grey, grey, grey) * Color(0.52, 0.56, 0.58), weather.clouds * 0.8)


## Inclinação e rumo da luz, em graus. Nunca fica rente ao chão: as sombras
## seriam compridas demais e tremeriam.
func _light_angle(hour: float) -> Vector3:
	var is_sun := hour > SUN_UP and hour < SUN_DOWN
	var way := inverse_lerp(SUN_UP, SUN_DOWN, hour)
	if not is_sun:
		way = fposmod(hour - SUN_DOWN, 24.0) / (24.0 - SUN_DOWN + SUN_UP)
	var height := lerpf(10.0, 58.0 if is_sun else 50.0, sin(way * PI))
	return Vector3(-height, lerpf(100.0, -20.0, way), 0.0)
