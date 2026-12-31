class_name ContactShadow
extends Decal
## Sombra leve sob o corpo. Na mata quase não há sol direto, e sem ela o
## personagem pareceria flutuar.
##
## O Decal pinta só a camada visual 1, a do cenário. O corpo fica na camada 2,
## para a sombra não manchar as próprias botas.

## Largura e comprimento da sombra em pé, em metros.
@export var standing_size := Vector2(1.5, 1.35)
@export var crouching_size := Vector2(1.6, 1.7)
@export var crawling_size := Vector2(1.6, 2.9)
@export_range(0.0, 1.0) var strength := 0.95
## Altura, em metros, em que a sombra some durante um pulo.
@export var fade_height := 0.9

var _ground := 0.0

@onready var _player: Player = owner


func _process(delta: float) -> void:
	var wanted := standing_size
	match _player.posture.kind:
		Posture.Kind.CROUCHING:
			wanted = crouching_size
		Posture.Kind.CRAWLING:
			wanted = crawling_size
	var weight := 1.0 - exp(-6.0 * delta)
	size.x = lerpf(size.x, wanted.x, weight)
	size.z = lerpf(size.z, wanted.y, weight)

	# No ar, a sombra fica no chão e enfraquece com a altura.
	var feet := _player.get_global_transform_interpolated().origin
	if _player.is_on_floor():
		_ground = feet.y
	else:
		_ground = _floor_below(feet)
	global_position.y = _ground
	albedo_mix = strength * clampf(1.0 - (feet.y - _ground) / fade_height, 0.0, 1.0)


func _floor_below(feet: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.1, feet + Vector3.DOWN * fade_height, _player.collision_mask, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	return feet.y - fade_height if hit.is_empty() else hit.position.y
