class_name Player
extends CharacterBody3D
## Movimento do personagem: andar, correr, pular, subir degraus e rastejar.
## A animação e a câmera ficam em nós filhos, com scripts próprios.

## Emitido quando o pulo é aceito e o corpo começa a agachar.
signal jump_started
## Emitido quando os pés saem do chão.
signal jumped
## Emitido quando o jogador pede um pulo e falta força.
signal jump_denied
signal landed
## Emitido quando ele tenta comer sem fome.
signal not_hungry
signal not_thirsty
## Emitido quando ele tenta fazer um curativo sem precisar.
signal not_wounded
## Emitido depois de um curativo, ou de enfraquecer o veneno.
signal treated(was_venom: bool)
## Emitido ao abrir ou fechar a bolsa.
signal browsing_changed
## Emitido quando um item não cabe na bolsa.
signal bag_full
signal bottle_empty
## Emitido depois de comer ou beber algo, com o que resta na garrafa.
signal consumed(data: ItemData, left: int)
signal bottle_filled
## Emitido com a chave de um aviso para a tela.
signal notice(key: String)
## Emitido quando ele se deita em uma cama.
signal bed_used(bed: LeafBed)
## Emitido ao revistar um lugar, com o que ele levou.
signal searched(stash: Stash, taken: Array[ItemData])
## Emitido ao examinar algo que não se leva.
signal examined(clue: Clue)
## Emitido ao largar um item. Quem cuida do lugar o põe no chão.
signal item_dropped(data: ItemData, charge: int, place: Vector3)

## Folga usada ao procurar um degrau à frente, em metros.
const STEP_PROBE := 0.06
## Espaço livre exigido em cima do degrau, em metros.
const STEP_CLEARANCE := 0.1
## Tempo, em segundos, para o corpo chegar ao apoio depois de subir um degrau.
const STEP_SECONDS := 0.4
## Onde um degrau falhou, só tenta de novo depois de se afastar isto, em metros.
const STEP_RETRY := 0.35
## Tempo de queda, em segundos, até o personagem deixar de rastejar.
const CRAWL_FALL_TIME := 0.25
## Acima desta parte do máximo, ele recusa comida.
const FULL_RATIO := 0.95
## Tempo sem ouvir comandos depois de fechar a bolsa, em segundos. O botão
## que a fechou também agacha: sem isto, faria as duas coisas.
const CLOSE_BAG_DELAY := 0.1
## Tempo parado, em segundos, que conta como repouso.
const REST_DELAY := 3.0

@export var config: MovementConfig

## Onde a mão põe o que está sendo largado.
var drop_place := Vector3.ZERO
var _drop_amount := 0
var _has_dropped := false
var _swapping_for: PickupItem
var is_running := false
var is_asleep := false
## O item escolhido na faixa: enquanto houver um, o botão de ação o usa.
var chosen: ItemStack
## Verdadeiro com a bolsa aberta: o mundo segue, mas ele fica parado.
var is_browsing := false:
	set(value):
		is_browsing = value
		_deaf_left = CLOSE_BAG_DELAY
		browsing_changed.emit()

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _time_off_floor := 0.0
var _denied_time_left := 0.0
## Verdadeiro depois de o corpo sem vida já ter se deitado.
var _has_fallen := false
## Tempo até o impulso; negativo quando não há pulo em preparo.
var _windup_left := -1.0
var _deaf_left := 0.0
## Tempo que resta para firmar o pé no degrau; zero fora de um passo.
var _step_left := 0.0
var _failed_step := Vector3.INF
var _still_time := 0.0
## Há quanto tempo o botão está pressionado; negativo quando não conta.
var _food_hold := -1.0
var _bottle_hold := -1.0

@onready var stamina: Stamina = $Stamina
@onready var posture: Posture = $Posture
@onready var interactor: Interactor = $Interactor
@onready var wading: Wading = $Wading
@onready var health: Health = $Health
@onready var thirst: Need = $Thirst
@onready var hunger: Need = $Hunger
@onready var drinking: Drinking = $Drinking
@onready var inventory: Inventory = $Inventory
@onready var hand_use: HandUse = $HandUse
@onready var condition: Condition = $Condition
@onready var building: Building = $Building
@onready var torch: Torch = $Torch
@onready var wounds: Wounds = $Body/Wounds
@onready var _signs: BodySigns = $Body/Signs
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _body: PlayerBody = $Body
@onready var _capsule: CapsuleShape3D = $Collision.shape


## O giro dado na cena passa para o corpo. A câmera já o leu, e o jogador
## fica sem giro próprio: só o corpo e a câmera giram.
func _ready() -> void:
	_body.rotation.y += rotation.y
	rotation = Vector3.ZERO
	health.hurt.connect(_on_hurt)
	health.died.connect(_on_died)
	interactor.picked.connect(_on_picked)
	interactor.touched.connect(_on_touched)
	hand_use.done.connect(_on_hand_use_done)
	hand_use.ended.connect(_on_hand_use_ended)
	drinking.filled.connect(_fill_bottle)


func _physics_process(delta: float) -> void:
	_denied_time_left = maxf(_denied_time_left - delta, 0.0)
	if not is_browsing:
		_deaf_left = maxf(_deaf_left - delta, 0.0)
	var was_on_floor := is_on_floor()
	_time_off_floor = 0.0 if was_on_floor else _time_off_floor + delta
	if health.is_dead:
		_lie_dead(delta)
		return
	_finish_step(was_on_floor, delta)
	if not was_on_floor and _step_left <= 0.0:
		velocity.y -= _gravity * delta

	_still_time = _still_time + delta if velocity.length() < 0.1 else 0.0
	condition.advance(delta, is_running, is_resting(), wading.depth)
	_update_interaction(delta)
	var direction := _wanted_direction()
	var look := direction
	if interactor.is_busy():
		direction = interactor.approach_direction()
		look = interactor.facing()
	elif building.is_going():
		direction = building.going_direction()
		look = direction
	elif drinking.is_busy():
		direction = Vector3.ZERO
		look = Vector3.ZERO
	elif hand_use.is_busy() and (posture.is_crawling() or hand_use.kind in [HandUse.Kind.CATCH_RAIN, HandUse.Kind.TREAT, HandUse.Kind.BUILD, HandUse.Kind.DROP]):
		# Anda enquanto come, mas não com a mão no chão, aparando a chuva,
		# cuidando de um ferimento ou construindo.
		direction = Vector3.ZERO
		look = Vector3.ZERO
	_update_posture()
	if posture.is_crawling():
		direction = _crawl(direction, look, delta)
	_update_running(direction, delta)
	if _pressed("jump"):
		_try_jump()
	_update_windup(delta)
	_accelerate(direction, delta)
	_climb_step(delta)
	move_and_slide()

	if posture.is_crawling():
		_body.lean_on(get_floor_normal() if is_on_floor() else Vector3.UP, delta)
	else:
		# Ao se abaixar para pegar algo, acompanha metade da ladeira.
		var bending := interactor.is_reaching() and is_on_floor()
		_body.lean_on((Vector3.UP + get_floor_normal()).normalized() if bending else Vector3.UP, delta)
		_body.face(look, config.turn_rate, delta)
	if is_on_floor() and not was_on_floor and _time_off_floor > 0.2:
		landed.emit()


## Leva o personagem a um lugar, de pé e recuperado. Usado depois da morte.
func return_to(place: Transform3D) -> void:
	posture.reset()
	_step_left = 0.0
	_failed_step = Vector3.INF
	interactor.forget()
	global_position = place.origin
	velocity = Vector3.ZERO
	_time_off_floor = 0.0
	condition.reset()
	stamina.refill()
	health.revive()
	for need: Need in [thirst, hunger]:
		need.reset()
		need.set_physics_process(true)
	reset_physics_interpolation()
	_camera_rig.snap()


## Cai no chão, virado para onde a câmera olha. Usado no despertar.
func lie_down() -> void:
	_body.rotation = Vector3(0.0, _camera_rig.yaw + PI, 0.0)
	posture.change_to(Posture.Kind.CRAWLING, _body.basis)


## Deita-se em uma cama, de uma vez: a tela está escura.
func lie_on(bed: Node3D) -> void:
	global_position = bed.global_position + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	_body.rotation = Vector3(0.0, bed.global_rotation.y, 0.0)
	_body.is_sleeping = true
	posture.change_to(Posture.Kind.CRAWLING, _body.basis)
	reset_physics_interpolation()
	_camera_rig.snap()


func stand_up() -> void:
	_body.is_sleeping = false
	posture.rise(_body.basis)


## Ergue o olhar aos poucos até esta inclinação; não o abaixa.
func raise_view(pitch: float, step: float) -> void:
	_camera_rig.pitch = maxf(_camera_rig.pitch, move_toward(_camera_rig.pitch, pitch, step))


## Direção da câmera, na horizontal.
func view_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _camera_rig.yaw)


## O que um ponto salvo guarda do personagem. Números em listas: o arquivo é JSON.
func save_state() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"facing": _body.rotation.y,
		"look": [_camera_rig.yaw, _camera_rig.pitch],
		"health": health.value,
		"thirst": thirst.value,
		"hunger": hunger.value,
		"condition": condition.save_state(),
		"wounds": wounds.save_state(),
	}


## Volta ao estado de um ponto salvo, com pelo menos "minimum" de cada valor.
func load_state(state: Dictionary, minimum: float) -> void:
	var at: Array = state.position
	_camera_rig.yaw = state.look[0]
	_camera_rig.pitch = state.look[1]
	_body.rotation = Vector3(0.0, state.facing, 0.0)
	return_to(Transform3D(Basis.IDENTITY, Vector3(at[0], at[1], at[2])))
	health.revive(maxf(state.health, minimum))
	thirst.reset(maxf(state.thirst, minimum))
	hunger.reset(maxf(state.hunger, minimum))
	# Pontos gravados antes destes estados existirem voltam com o corpo são.
	if state.has("condition"):
		condition.load_state(state.condition, minimum)
		wounds.load_state(state.wounds)
	stamina.refill()


## Confere os tipos e os números antes de confiar em um arquivo.
static func is_state(state: Variant) -> bool:
	if not state is Dictionary or not state.get("position") is Array or not state.get("look") is Array:
		return false
	if state.position.size() != 3 or state.look.size() != 2:
		return false
	if state.has("condition") and not (Condition.is_state(state.condition) and Wounds.is_state(state.get("wounds"))):
		return false
	var numbers: Array = state.position + state.look
	for key: String in ["facing", "health", "thirst", "hunger"]:
		numbers.append(state.get(key))
	return numbers.all(func(number: Variant) -> bool: return number is float and is_finite(number))


## Verdadeiro quando ele está bem, de pé e sem fazer nada: hora boa de salvar.
func is_settled() -> bool:
	return can_interact() and not is_occupied() and not posture.is_low() and not health.is_poisoned() and not health.is_staggered()


## O golpe interrompe o que ele fazia.
func _on_hurt(_attack: Attack, _from: Vector3) -> void:
	_windup_left = -1.0
	drinking.cancel()
	hand_use.cancel()
	building.cancel()
	if interactor.is_busy():
		interactor.cancel()


## Come na hora ou guarda. O espaço já foi conferido antes de pegar.
func _on_picked(data: ItemData) -> void:
	if interactor.is_eating:
		_consume(data)
	else:
		inventory.add(data, interactor.picked_charge)


func _on_touched(place: Interactable) -> void:
	if place is Stash:
		searched.emit(place, place.search(inventory))
	elif place is Campfire:
		_tend(place)
	elif place is LeafBed:
		bed_used.emit(place)
	elif place is Clue:
		notice.emit(place.notice_key)
		examined.emit(place)


## Põe um galho no fogo ou o acende de novo.
func _tend(fire: Campfire) -> void:
	var branch := inventory.find("dry_branch")
	if fire.is_lit and not fire.can_feed():
		notice.emit("NOTICE_FIRE_FULL")
	elif not fire.is_lit and not building.has_flame():
		notice.emit("NOTICE_NEEDS_FLAME")
	elif not fire.is_lit and condition.rain > 0.05:
		notice.emit("NOTICE_TOO_WET")
	elif branch == null:
		notice.emit("NOTICE_NEEDS_BRANCH")
	else:
		inventory.remove(branch)
		fire.light(fire.config.branch_seconds)


func _consume(data: ItemData, left := 0) -> void:
	hunger.restore(data.nutrition)
	thirst.restore(data.hydration)
	consumed.emit(data, left)


## Usa algo da bolsa: come, bebe, cuida de um ferimento, faz
## a fogueira ou a cama. O que ainda não tem uso, ele só examina.
func use(stack: ItemStack) -> void:
	if not can_use_hands():
		return
	if stack.data.is_food():
		if hunger.ratio() > FULL_RATIO:
			not_hungry.emit()
		else:
			hand_use.start(stack, HandUse.Kind.EAT)
	elif stack == inventory.bottle():
		if stack.charge == 0:
			bottle_empty.emit()
		elif thirst.ratio() > FULL_RATIO:
			not_thirsty.emit()
		else:
			hand_use.start(stack, HandUse.Kind.SIP)
	elif stack.data.is_remedy():
		if can_treat(stack.data):
			hand_use.start(stack, HandUse.Kind.TREAT)
		else:
			not_wounded.emit()
	elif stack.data.id == Torch.ITEM:
		torch.toggle()
	elif building.can_make_torch(stack.data):
		building.make_torch()
	elif building.kind_using(stack.data):
		var kind := building.kind_using(stack.data)
		if kind.needs_fire and interactor.target is Campfire:
			interactor.pick()
		else:
			building.start(kind)
	else:
		notice.emit(stack.data.description_key)


## O curativo pede um ferimento; o kit também serve contra o veneno.
func can_treat(data: ItemData) -> bool:
	return condition.needs_bandage() or data.venom_relief > 0.0 and health.is_poisoned()


## Enche a garrafa na água à frente ou na chuva.
func fill_bottle() -> void:
	if not can_fill_bottle():
		return
	if drinking.can_fill:
		drinking.fill()
	else:
		hand_use.start(inventory.bottle(), HandUse.Kind.CATCH_RAIN)


func can_fill_bottle() -> bool:
	var bottle := inventory.bottle()
	if bottle == null or bottle.is_full() or not can_use_hands():
		return false
	return drinking.can_fill or condition.rain >= inventory.config.rain_needed


## Larga todos os iguais de uma vez, para abrir espaço. Diante de um item que
## não cabia, também o pega: é uma troca.
func drop_all(stack: ItemStack) -> void:
	drop(stack, stack.amount)


## O item à frente que só caberia no lugar deste; nulo se não for o caso.
func swap_target(stack: ItemStack) -> PickupItem:
	if not is_instance_valid(interactor.target) or not interactor.target is PickupItem or stack.data.is_story():
		return null
	var item := interactor.target as PickupItem
	var free := inventory.capacity() - inventory.used() + stack.data.spaces
	return item if not inventory.can_add(item.data) and item.data.spaces <= free else null


## Abaixa-se e põe no chão, à frente. Um golpe interrompe, e nada é largado.
func drop(stack: ItemStack, amount := 1) -> void:
	if stack.data.is_story():
		notice.emit("NOTICE_KEEP")
		return
	if not can_use_hands():
		return
	_swapping_for = swap_target(stack) if amount == stack.amount else null
	_drop_amount = amount
	drop_place = _ground_ahead(0.0)
	hand_use.start(stack, HandUse.Kind.DROP)


## O chão à frente; se houver algo no caminho, aos pés. O giro espalha um
## pouco os que caem juntos.
func _ground_ahead(turn: float) -> Vector3:
	var chest := global_position + Vector3.UP * 0.35
	var ahead := chest + _body.forward() * 0.6
	var space := get_world_3d().direct_space_state
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, ahead + _body.forward() * 0.15, collision_mask, [get_rid()])):
		ahead = chest
	ahead += Vector3.FORWARD.rotated(Vector3.UP, turn) * (0.18 if turn > 0.0 else 0.0)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 2.0, collision_mask, [get_rid()]))
	return hit.position if hit else global_position


func _leave_on_ground(stack: ItemStack) -> void:
	for i in _drop_amount:
		inventory.remove(stack)
		item_dropped.emit(stack.data, stack.charge, _ground_ahead(i * TAU / 5.0) + Vector3.UP * 0.05)
	_has_dropped = true


## Largado o que ocupava o lugar, pega o outro.
func _on_hand_use_ended() -> void:
	if _has_dropped and is_instance_valid(_swapping_for):
		interactor.pick_item(_swapping_for)
	_has_dropped = false
	_swapping_for = null


func _on_hand_use_done(stack: ItemStack, kind: HandUse.Kind) -> void:
	match kind:
		HandUse.Kind.EAT:
			inventory.remove(stack)
			_consume(stack.data)
		HandUse.Kind.SIP:
			inventory.set_charge(stack, stack.charge - 1)
			_consume(stack.data, stack.charge)
		HandUse.Kind.CATCH_RAIN:
			_fill_bottle()
		HandUse.Kind.DROP:
			_leave_on_ground(stack)
		HandUse.Kind.TREAT:
			_treat(stack)
		HandUse.Kind.BUILD:
			building.finish()
			if building.current() == building.torch:
				torch.light()


## Com veneno no corpo, o kit cuida dele; senão, vira curativo.
func _treat(stack: ItemStack) -> void:
	var data := stack.data
	var is_venom := health.is_poisoned() and data.venom_relief > 0.0
	if is_venom:
		health.weaken_venom(data.venom_relief)
	else:
		condition.bandage(data.pain_relief)
		wounds.dress()
	inventory.spend(stack)
	treated.emit(is_venom)


func _fill_bottle() -> void:
	inventory.set_charge(inventory.bottle(), inventory.bottle().data.charges)
	bottle_filled.emit()


## Parado há alguns segundos, em qualquer posição.
func is_resting() -> bool:
	return _still_time > REST_DELAY


func _on_died(_cause_key: String) -> void:
	is_running = false
	_has_fallen = false
	drinking.cancel()
	hand_use.cancel()
	building.cancel()
	if interactor.is_busy():
		interactor.cancel()
	interactor.forget()
	for need: Need in [thirst, hunger]:
		need.set_physics_process(false)


## Sem comando: para, cai se estiver no ar e se deita quando puder.
func _lie_dead(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif not _has_fallen and posture.transition_left <= 0.0:
		# Tenta uma vez só: em lugar apertado, fica como está.
		_has_fallen = true
		posture.change_to(Posture.Kind.CRAWLING, _body.basis_on(get_floor_normal()))
	_accelerate(Vector3.ZERO, delta)
	move_and_slide()


## Direção pedida pelo jogador, relativa à câmera e sem inclinação vertical.
func _wanted_direction() -> Vector3:
	if not _listens():
		return Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return Basis(Vector3.UP, _camera_rig.yaw) * Vector3(input.x, 0.0, input.y)


## Com a bolsa aberta, os botões são dela.
func _listens() -> bool:
	return not is_browsing and _deaf_left <= 0.0


func _pressed(action: StringName) -> bool:
	return _listens() and Input.is_action_just_pressed(action)


## Verdadeiro enquanto pega algo, bebe ou come.
func is_occupied() -> bool:
	return is_asleep or interactor.is_busy() or drinking.is_busy() or hand_use.is_busy() or building.is_going()


## Verdadeiro quando ele pode pegar algo do mundo ou beber da água.
func can_interact() -> bool:
	return not is_asleep and not is_browsing and _is_steady() and not drinking.is_busy() and not hand_use.is_busy() and not building.is_going()


## Verdadeiro quando ele pode usar algo da bolsa, aberta ou não.
func can_use_hands() -> bool:
	return _is_steady() and not is_occupied()


## Vivo, no chão e sem estar mudando de posição.
func _is_steady() -> bool:
	return not health.is_dead and is_on_floor() and _windup_left < 0.0 and _denied_time_left <= 0.0 and posture.transition_left <= 0.0


func _update_interaction(delta: float) -> void:
	if is_occupied() and _time_off_floor > CRAWL_FALL_TIME:
		interactor.cancel()
		drinking.cancel()
		hand_use.cancel()
		building.cancel()
	interactor.step(delta)
	hand_use.step(delta)
	# Um item ao alcance tem preferência sobre a água.
	drinking.step(delta, interactor.target == null and _is_steady() and not is_occupied())
	_update_bottle(delta)
	if _pressed("use_kit") and inventory.kit():
		use(inventory.kit())
	_update_food_hold(delta)
	if _pressed("drop_item") and can_use_hands():
		if chosen:
			drop_all(chosen)
		else:
			notice.emit("NOTICE_CHOOSE_DROP")
		return
	if uses_chosen() and _pressed("interact"):
		use(chosen)
		return
	if not _pressed("interact") or not can_interact():
		return
	if interactor.target == null:
		drinking.start()
	elif _aims_at_food():
		_food_hold = 0.0
	else:
		_store_target()


## Junto da cama, a ação é dormir, mesmo com um item escolhido; mas a marca de
## uma construção à vista vem antes.
func uses_chosen() -> bool:
	return chosen != null and (building.shows_spot or not interactor.target is LeafBed)


func _aims_at_food() -> bool:
	var item := interactor.target as PickupItem
	return item != null and item.data.is_food()


## Diante de comida, um toque guarda e segurar come.
func _update_food_hold(delta: float) -> void:
	if _food_hold < 0.0:
		return
	_food_hold += delta
	if not _aims_at_food() or not can_interact() or not _listens():
		_food_hold = -1.0
	elif not Input.is_action_pressed("interact"):
		_food_hold = -1.0
		_store_target()
	elif _food_hold >= inventory.config.hold_time:
		_food_hold = -1.0
		if hunger.ratio() > FULL_RATIO:
			not_hungry.emit()
		else:
			interactor.pick(true)


func _store_target() -> void:
	var item := interactor.target as PickupItem
	if item and not inventory.can_add(item.data):
		bag_full.emit()
	else:
		interactor.pick()


## Atalho da garrafa: um toque bebe e segurar enche.
func _update_bottle(delta: float) -> void:
	if _pressed("use_bottle") and inventory.bottle():
		_bottle_hold = 0.0
	if _bottle_hold < 0.0:
		return
	_bottle_hold += delta
	if not _listens():
		_bottle_hold = -1.0
	elif not Input.is_action_pressed("use_bottle"):
		_bottle_hold = -1.0
		use(inventory.bottle())
	elif _bottle_hold >= inventory.config.hold_time:
		_bottle_hold = -1.0
		fill_bottle()


func _update_posture() -> void:
	stamina.recovery_factor = (posture.config.crawl_recovery if posture.is_crawling() else 1.0) * condition.breath_factor()
	if posture.is_crawling() and _time_off_floor > CRAWL_FALL_TIME:
		posture.rise(_body.basis)
	elif posture.is_crawling() and posture.transition_left <= 0.0 and not _can_crawl_here():
		# Chegou à água: levanta-se antes de afundar o rosto.
		wading.crawl_denied.emit()
		posture.rise(_body.basis)
	if not is_on_floor() or _windup_left >= 0.0 or _denied_time_left > 0.0 or posture.transition_left > 0.0:
		return
	if is_occupied():
		return
	if _pressed("crouch"):
		var wanted := Posture.Kind.CROUCHING
		if posture.kind == Posture.Kind.CROUCHING:
			wanted = Posture.Kind.STANDING
		posture.change_to(wanted, _body.basis)
	elif _pressed("crawl"):
		if posture.is_crawling():
			posture.rise(_body.basis)
		elif not _can_crawl_here():
			wading.crawl_denied.emit()
		else:
			posture.change_to(Posture.Kind.CRAWLING, _body.basis_on(get_floor_normal()))


func _can_crawl_here() -> bool:
	return wading.can_crawl(global_position + _body.forward() * posture.config.head_reach)


## Deitado, o corpo só anda na direção em que aponta. Um pedido para trás
## faz recuar sem girar, o que permite sair de uma passagem estreita.
## Se as pernas baterem ao girar, ele avança em arco até haver espaço.
func _crawl(direction: Vector3, look: Vector3, delta: float) -> Vector3:
	if look.length() < 0.1 or posture.transition_left > 0.0:
		return Vector3.ZERO
	var backwards := look.normalized().dot(_body.forward()) < -0.5
	var before := _body.rotation
	var room := posture.leg_room(_body.basis)
	if backwards and room < 1.0:
		return Vector3.ZERO
	_body.face(-look if backwards else look, posture.config.crawl_turn_rate, delta)
	if not posture.aim_head(_body.basis):
		_body.rotation = before
	elif not backwards and posture.leg_room(_body.basis) < room:
		_body.rotation = before
		posture.aim_head(_body.basis)
		return (_body.forward() + look.normalized()).normalized() * direction.length()
	return _body.forward() * direction.dot(_body.forward())


func _update_running(direction: Vector3, delta: float) -> void:
	is_running = (
		Input.is_action_pressed("run")
		and direction.length() > 0.5
		and stamina.can_run()
		and not posture.is_low()
		and not is_occupied()
		and _denied_time_left <= 0.0
		and not health.is_staggered()
	)
	stamina.run_factor = inventory.run_factor()
	if is_running and is_on_floor():
		stamina.spend_running(delta)


func _try_jump() -> void:
	# No ar, o pedido é ignorado: não é falta de força, é falta de chão.
	if is_occupied() or _windup_left >= 0.0 or _time_off_floor > config.ledge_tolerance or velocity.y > 0.5:
		return
	if posture.is_low():
		# Abaixado, o botão de pulo serve para se levantar.
		if posture.transition_left <= 0.0:
			posture.rise(_body.basis)
	elif stamina.try_spend_jump():
		_windup_left = config.jump_windup
		jump_started.emit()
	else:
		_denied_time_left = config.denied_recovery
		jump_denied.emit()


## Conta o agachamento e aplica o impulso no fim dele.
func _update_windup(delta: float) -> void:
	if _windup_left < 0.0:
		return
	_windup_left -= delta
	if _windup_left < 0.0:
		velocity.y = sqrt(2.0 * _gravity * config.jump_height)
		_step_left = 0.0
		_time_off_floor = config.ledge_tolerance + 1.0
		jumped.emit()


## Tempo no ar de um pulo em terreno plano, em segundos.
func jump_duration() -> float:
	return 2.0 * sqrt(2.0 * config.jump_height / _gravity)


func _accelerate(direction: Vector3, delta: float) -> void:
	var speed := _posture_speed()
	if _denied_time_left > 0.0:
		speed *= 0.15
	if health.is_staggered():
		speed *= 0.35
	speed *= _slope_factor(direction) * wading.speed_factor() * condition.speed_factor()

	var target := direction * speed
	var current := Vector3(velocity.x, 0.0, velocity.z)
	var rate := config.acceleration if target.length() > current.length() else config.deceleration
	if not is_on_floor() and _step_left <= 0.0:
		rate = config.air_acceleration
	current = current.move_toward(target, rate * delta)
	velocity.x = current.x
	velocity.z = current.z


func _posture_speed() -> float:
	if posture.transition_left > 0.0:
		return 0.0
	match posture.kind:
		Posture.Kind.CROUCHING:
			return posture.config.crouch_speed
		Posture.Kind.CRAWLING:
			return posture.config.crawl_speed
	# Mancar muda o passo, e a animação segue a velocidade: o pé não desliza.
	return (config.run_speed if is_running else config.walk_speed) * _signs.step_rhythm()


## 1.0 no plano e nas descidas; menor quanto mais íngreme a subida.
func _slope_factor(direction: Vector3) -> float:
	if not is_on_floor() or direction.is_zero_approx():
		return 1.0
	var steepness := -direction.normalized().dot(get_floor_normal())
	return 1.0 - clampf(steepness, 0.0, 1.0) * config.uphill_slowdown


## Depois de subir um degrau, o corpo avança sem cair até ter onde se apoiar.
## Se o apoio não vier, guarda o lugar, para não subir e cair sem parar.
func _finish_step(was_on_floor: bool, delta: float) -> void:
	if _step_left <= 0.0:
		return
	if was_on_floor and _step_left < STEP_SECONDS:
		_step_left = 0.0
		return
	_step_left -= delta
	_time_off_floor = 0.0
	if _step_left <= 0.0:
		_failed_step = global_position


## Sobe degraus e raízes baixas. O Godot trata a quina como parede,
## então procuramos um piso logo à frente e erguemos o corpo até ele.
## Em uma ladeira que dá para subir andando, não há quina: quem cuida é o
## move_and_slide(). Erguer o corpo ali faria o personagem saltitar.
func _climb_step(delta: float) -> void:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length() < 0.001 or _time_off_floor > config.ledge_tolerance or velocity.y > 0.1:
		return
	var bump := KinematicCollision3D.new()
	if global_position.distance_to(_failed_step) < STEP_RETRY:
		return
	if not test_move(global_transform, motion, bump) or bump.get_angle() <= floor_max_angle:
		return

	var step_height := posture.config.crawl_step_height if posture.is_crawling() else config.max_step_height
	var ahead := motion.normalized() * (_capsule.radius + STEP_PROBE)
	var top := global_position + ahead + Vector3.UP * (step_height + 0.01)
	var query := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * step_height, collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.angle_to(Vector3.UP) > floor_max_angle:
		return

	var rise: float = hit.position.y - global_position.y + 0.005
	var raised := global_transform.translated(Vector3.UP * rise)
	# Lá em cima, precisa haver espaço para avançar de verdade. Sem isto, contra
	# a base de um tronco, ele subiria e cairia sem parar.
	var advance := motion.normalized() * maxf(motion.length(), STEP_CLEARANCE)
	if rise < 0.02 or test_move(global_transform, Vector3.UP * rise) or test_move(raised, advance):
		return
	global_position.y += rise
	velocity.y = 0.0
	_step_left = STEP_SECONDS
	_body.absorb_step(rise)
	_camera_rig.absorb_step(rise)
