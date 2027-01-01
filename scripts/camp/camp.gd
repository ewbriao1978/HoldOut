class_name Camp
extends Node3D
## O que o jogador construiu: põe no mundo, queima a lenha e guarda no ponto salvo.

@export var player: Player
@export var weather: Weather
@export var rain: Rain
@export var kinds: Array[Buildable]


func _ready() -> void:
	player.building.built.connect(build)


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	for thing in get_children():
		if thing is Campfire and thing.is_lit:
			thing.advance(seconds, rain_at(thing.global_position))


## A chuva que cai direto naquele ponto.
func rain_at(point: Vector3) -> float:
	return weather.rain if weather.is_raining() and not rain.is_covered(point) else 0.0


func build(kind: Buildable, place: Transform3D) -> Node3D:
	var thing: Node3D = kind.scene.instantiate()
	thing.set_meta("kind", String(kind.id))
	add_child(thing)
	thing.global_transform = place
	if thing is Campfire:
		thing.went_out.connect(player.notice.emit.bind("NOTICE_FIRE_OUT"))
		if kind.needs_fire:
			thing.light(kind.amount * thing.config.branch_seconds)
	return thing


func clear() -> void:
	for thing in get_children():
		remove_child(thing)
		thing.queue_free()


## Cada coisa: [tipo, [x, y, z], giro, estado do fogo].
func save_state() -> Array:
	return get_children().map(func(thing: Node3D) -> Array:
		var at := thing.global_position
		return [thing.get_meta("kind"), [at.x, at.y, at.z], thing.global_rotation.y, thing.save_state() if thing is Campfire else []])


func load_state(state: Array) -> void:
	clear()
	for saved: Array in state:
		for kind in kinds:
			if String(kind.id) == saved[0]:
				var at: Array = saved[1]
				var thing := build(kind, Transform3D(Basis(Vector3.UP, saved[2]), Vector3(at[0], at[1], at[2])))
				if thing is Campfire:
					thing.load_state(saved[3])
	_part_fires_from_beds()


## Jogos salvos antes de haver área reservada podem ter o fogo sobre a cama.
## Ele passa para o lado dela que estiver mais livre.
func _part_fires_from_beds() -> void:
	for fire in get_children():
		for bed in get_children():
			if not (fire is Campfire and bed is LeafBed):
				continue
			var gap: Vector3 = bed.global_transform.affine_inverse() * fire.global_position
			if absf(gap.x) > 0.95 or absf(gap.z) > 1.4:
				continue
			var from: Vector3 = bed.global_position + Vector3.UP * 0.5
			var side: Vector3 = bed.global_basis.x.normalized() * 1.2
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + side * 1.5, 1))
			fire.global_position = bed.global_position + (side if hit.is_empty() else -side)


static func is_state(state: Variant) -> bool:
	return state is Array and state.all(_is_thing)


static func _is_thing(saved: Variant) -> bool:
	if not (saved is Array and saved.size() == 4 and saved[0] is String and saved[1] is Array and saved[1].size() == 3 and saved[3] is Array):
		return false
	var numbers: Array = saved[1] + [saved[2]]
	if saved[0] == "campfire":
		if saved[3].size() != 2 or not saved[3][1] is bool:
			return false
		numbers.append(saved[3][0])
	return numbers.all(func(number: Variant) -> bool: return number is float and is_finite(number))
