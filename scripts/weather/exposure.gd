class_name Exposure
extends Node
## Diz ao corpo do jogador o que o tempo e o lugar fazem com ele: chuva, teto,
## noite e sol. A copa das árvores dá sombra em toda a mata; só há sol forte
## nos lugares marcados com o grupo "open_ground".

const GROUP := &"open_ground"

@export var player: Player
@export var clock: DayCycle
@export var weather: Weather
@export var rain: Rain
@export var camp_config: CampConfig

var _open_places := 0


func _ready() -> void:
	for place: Area3D in get_tree().get_nodes_in_group(GROUP):
		place.body_entered.connect(func(_body: Node3D) -> void: _open_places += 1)
		place.body_exited.connect(func(_body: Node3D) -> void: _open_places -= 1)


func _physics_process(_delta: float) -> void:
	update()


func update() -> void:
	var hour := clock.hour()
	var body := player.condition
	body.is_covered = rain.is_covered(player.global_position)
	body.rain = 0.0 if body.is_covered else weather.rain
	body.night = maxf(smoothstep(17.5, 19.0, hour), 1.0 - smoothstep(5.0, 6.5, hour))
	body.fire = 1.0 - smoothstep(camp_config.warm_near, camp_config.warm_far, Campfire.nearest(get_tree(), player.global_position))
	var height := smoothstep(9.5, 11.5, hour) * (1.0 - smoothstep(14.5, 16.5, hour))
	body.sun = height * (1.0 - weather.clouds) if _open_places > 0 and not body.is_covered else 0.0
