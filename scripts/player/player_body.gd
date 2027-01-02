class_name PlayerBody
extends Node3D
## Aparência do personagem: giro do corpo, animações e som da respiração.

## Velocidades para as quais as passadas foram desenhadas (ver tools/).
const WALK_ANIMATION_SPEED := 1.5
const RUN_ANIMATION_SPEED := 4.5
const CROUCH_ANIMATION_SPEED := 1.0
const CRAWL_ANIMATION_SPEED := 0.45
## Trocas entre andar e correr, em m/s. A diferença evita que a animação
## fique alternando perto do limite, como ao correr dentro da água.
const WALK_TO_RUN_SPEED := 2.5
const RUN_TO_WALK_SPEED := 1.9
const BLEND := 0.18
## Passagem entre em pé e agachado, em segundos.
const CROUCH_BLEND := 0.3
## Altura mínima da junta dos dedos do pé, em metros.
## Comprimento de Arthur na cama, e a altura das costas sobre as folhas.
const SLEEPER_LENGTH := 1.75
const SLEEPER_HEIGHT := 0.17
const TOE_CLEARANCE := 0.015
## Distância entre o punho e o centro da palma, em metros.
const PALM := 0.10
## Lugar da boca em relação ao osso da cabeça, em metros.
const MOUTH := Vector3(0.0, 0.05, 0.11)
## Tempo para levar a comida do chão à boca, em segundos.
const EAT_RAISE_TIME := 0.55
## Distância entre a palma e a boca ao beber da garrafa, em metros.
const BOTTLE_REACH := 0.095
## O gargalo encosta no lábio de baixo, um pouco abaixo do centro da boca.
const LIP_DROP := 0.015
## Tempo para se abaixar até o chão, ao construir, e para se erguer, em segundos.
const WORK_BEND_TIME := BuildWork.BEND
## Quanto o tronco acompanha as mãos ao construir, em radianos.
const WORK_LEAN := 0.14
const WORK_TWIST := 0.16
## Tempo para se abaixar ao largar algo, e para se erguer.
const DROP_BEND_TIME := 0.5
## Lugar da mochila em relação ao osso do peito, com o corpo em pé.
const BACKPACK_PLACE := Vector3(0.0, -0.245, -0.2)
const BANDAGE_MATERIAL := preload("res://resources/materials/bandage.tres")
## Punho esquerdo em relação ao ombro, com o antebraço à frente do peito.
const HELD_ARM := Vector3(-0.17, -0.25, 0.27)
## Tempo para o braço esquerdo subir ou descer, em segundos.
const HELD_ARM_TIME := 0.55
## Onde o punho esquerdo segura a tocha, a partir do ombro.
const TORCH_ARM := Vector3(0.10, -0.07, 0.40)
## Partes do curativo em que a faixa começa e termina de ser enrolada.
const WRAP_START := 0.18
const WRAP_END := 0.8
## Quanto a cabeça baixa para olhar o braço, em radianos.
const LOOK_AT_ARM := 0.4
## Parte da animação de pegar em que a mão está mais baixa.
const PICK_LOWEST := 0.45
const PICK_ANIMATIONS: Dictionary[Interactor.Reach, StringName] = {
	Interactor.Reach.LOW: &"pick_low",
	Interactor.Reach.MID: &"pick_mid",
	Interactor.Reach.HIGH: &"pick_high",
	Interactor.Reach.CROUCH: &"pick_crouch",
	Interactor.Reach.CRAWL: &"pick_crawl",
}
## Acima desta velocidade, o pouso segue direto para a passada.
const RUNNING_LANDING_SPEED := 2.0

var _one_shot_left := 0.0
var _step_offset := 0.0
## Força das ondas em volta das pernas, de 0 a 1.
var _ripple := 0.0
var _blend := BLEND
var _hand: BoneAttachment3D
var _arm_ik: TwoBoneIK3D
var _hand_target: Node3D
var _arm_tween: Tween
## O braço esquerdo, que se ergue para receber o curativo.
var _left_ik: TwoBoneIK3D
var _left_target: Node3D
var _bandage: Bandage
var _backpack: Node3D
var _work: BuildWork
## A tocha na mão esquerda, só como imagem; a luz sai dela.
var _torch: PickupItem
## Item para o qual a mão se estende; nulo depois de pego.
var _reaching_for: Interactable
## Algo da bolsa que aparece na mão enquanto é usado.
var _held: Node3D
## Quanto a mão já foi do item até a boca, de 0 a 1, ao comer.
var _to_mouth := 0.0
var _is_eating := false
## De onde a mão parte ao levar a comida à boca.
var _grab_point := Vector3.ZERO

## Dormindo em uma cama, de costas.
var is_sleeping := false

@onready var _player: Player = owner
# Os filhos ficam prontos antes do pai; por isso a busca é direta, sem _player.stamina.
@onready var _stamina: Stamina = owner.get_node("Stamina")
@onready var _posture: Posture = owner.get_node("Posture")
@onready var _wading: Wading = owner.get_node("Wading")
@onready var _model: Node3D = $Model
@onready var _interactor: Interactor = owner.get_node("Interactor")
@onready var _thirst: Need = owner.get_node("Thirst")
@onready var _hunger: Need = owner.get_node("Hunger")
@onready var _drinking: Drinking = owner.get_node("Drinking")
@onready var _hand_use: HandUse = owner.get_node("HandUse")
@onready var _inventory: Inventory = owner.get_node("Inventory")
@onready var _condition: Condition = owner.get_node("Condition")
@onready var _animation: AnimationPlayer = $Model.find_child("AnimationPlayer")
@onready var _skeleton: Skeleton3D = $Model.find_children("*", "Skeleton3D", true, false)[0]
@onready var _toes: Array[int] = [_skeleton.find_bone("LeftToes"), _skeleton.find_bone("RightToes")]
@onready var _breath: AudioStreamPlayer3D = $Breath
@onready var _denied_sound: AudioStreamPlayer3D = $DeniedSound
@onready var _gulp_sound: AudioStreamPlayer3D = $GulpSound
@onready var _bite_sound: AudioStreamPlayer3D = $BiteSound
@onready var _work_sound: AudioStreamPlayer3D = $WorkSound
@onready var _wounds: Wounds = $Wounds
@onready var _left_hand: int = _skeleton.find_bone("LeftHand")
@onready var _chest: int = _skeleton.find_bone("Chest")
@onready var _head: int = _skeleton.find_bone("Head")


func _ready() -> void:
	_animation.mixer_applied.connect(_keep_feet_above_ground)
	_build_arm()
	_build_backpack()
	_build_torch()
	_work = BuildWork.new()
	add_child(_work)
	_interactor.reach_started.connect(_on_reach_started)
	_interactor.grabbed.connect(_on_grabbed)
	_interactor.gave_up.connect(_on_gave_up)
	_interactor.picked.connect(_on_picked)
	_interactor.touched.connect(_on_touched)
	_hand_use.started.connect(_on_hand_use_started)
	_hand_use.done.connect(_on_hand_use_done)
	_hand_use.ended.connect(_on_hand_use_ended)
	# Um golpe novo desfaz a faixa, mesmo que traga veneno.
	(owner.get_node("Health") as Health).hurt.connect(func(_attack: Attack, _from: Vector3) -> void: _bandage.part = 0.0)
	_drinking.started.connect(_on_drinking_started)
	_drinking.gulped.connect(_gulp_sound.play)
	_drinking.ended.connect(_on_drinking_ended)
	_player.jump_started.connect(_on_jump_started)
	_player.jumped.connect(_on_jumped)
	_player.landed.connect(_on_landed)
	_player.jump_denied.connect(_on_jump_denied)
	_posture.changed.connect(_on_posture_changed)
	_stamina.tired_changed.connect(_on_tired_changed)
	_breath.finished.connect(_on_breath_finished)


func _process(delta: float) -> void:
	_one_shot_left -= delta
	# Desfaz aos poucos o salto de altura causado por um degrau.
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-14.0 * delta))
	position.y = _step_offset
	if _is_eating:
		_to_mouth = minf(_to_mouth + delta / EAT_RAISE_TIME, 1.0)
	_update_animation()
	_update_bandage()
	_update_work()
	_raise_left_arm(delta)
	_aim_torch()
	_aim_hand()
	_aim_held()
	_stir_water(delta)


## Gira o corpo aos poucos até a direção do movimento.
func face(direction: Vector3, turn_rate: float, delta: float) -> void:
	if direction.length() < 0.1:
		return
	var target := atan2(direction.x, direction.z)
	rotation.y = lerp_angle(rotation.y, target, 1.0 - exp(-turn_rate * delta))


## Direção para a qual o corpo aponta.
func forward() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))


## Inclina o corpo para acompanhar o terreno; usado ao rastejar.
func lean_on(floor_normal: Vector3, delta: float) -> void:
	rotation.x = lerp_angle(rotation.x, _slope_angle(floor_normal), 1.0 - exp(-8.0 * delta))


## Orientação que o corpo teria deitado neste piso, sem esperar o giro gradual.
func basis_on(floor_normal: Vector3) -> Basis:
	return Basis.from_euler(Vector3(_slope_angle(floor_normal), rotation.y, 0.0))


func _slope_angle(floor_normal: Vector3) -> float:
	return atan2(floor_normal.dot(forward()), floor_normal.y)


func absorb_step(rise: float) -> void:
	_step_offset -= rise


func _update_animation() -> void:
	_lie_back()
	if is_sleeping:
		_play("idle", 0.7)
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if not _player.is_on_floor() and (_player.velocity.y > 0.5 or _player.velocity.y < -2.0):
		# Depois do pulo completo, ou ao cair de uma borda.
		if _animation.current_animation != "jump_flight":
			_one_shot_left = 0.0
			_play("fall", 1.0)
	elif _drinking.is_busy():
		_hold_bent(_drinking.time, _drinking.duration(), _drinking.config.bend_time, _drinking.config.rise_time)
	elif _is_bent() and not _posture.is_crawling():
		_hold_bent(_hand_use.time, _hand_use.duration(), _bend_time(), _bend_time())
	elif _one_shot_left > 0.0:
		return
	elif _posture.is_crawling():
		# Avanço real, medido ao longo da ladeira, para os apoios não deslizarem.
		# Negativo ao recuar: a animação toca de trás para a frente.
		var advance := _player.get_real_velocity().dot(global_basis.z)
		if absf(advance) < 0.05:
			_play("crawl_idle", 1.0)
		else:
			_play("crawl", advance / CRAWL_ANIMATION_SPEED)
	elif _posture.is_low():
		if speed < 0.15:
			_play("crouch_idle", 1.0)
		else:
			_play("crouch_walk", speed / CROUCH_ANIMATION_SPEED)
	elif speed < 0.15:
		_play("idle_tired" if _stamina.is_tired or _is_weak() or _is_worn() else "idle", 1.0)
	elif speed < (RUN_TO_WALK_SPEED if _animation.current_animation == "run" else WALK_TO_RUN_SPEED):
		# A cadência acompanha a velocidade real, para o pé não deslizar.
		var backing := _interactor.is_busy() and _player.velocity.dot(forward()) < 0.0
		_play("walk", (-speed if backing else speed) / WALK_ANIMATION_SPEED)
	else:
		_play("run", speed / RUN_ANIMATION_SPEED)


## Dormindo, a pose em pé, que respira, fica deitada de costas. Entra e sai
## dela com a tela escura.
func _lie_back() -> void:
	_model.rotation.x = -PI / 2.0 if is_sleeping else 0.0
	_model.position.z = SLEEPER_LENGTH / 2.0 if is_sleeping else 0.0
	_show_backpack()


## Ao misturar duas animações, o pé pode descer abaixo do chão no caminho.
## O modelo sobe só o necessário, logo depois de a pose ser aplicada.
func _keep_feet_above_ground() -> void:
	if _is_working():
		# O tronco vai com as mãos: gira para a pilha e se inclina no contato.
		var twist := Quaternion(Vector3.UP, (_work.lean - 0.5) * WORK_TWIST) * Quaternion(Vector3.RIGHT, _work.press * WORK_LEAN)
		_skeleton.set_bone_pose_rotation(_chest, _skeleton.get_bone_pose_rotation(_chest) * twist)
	elif _left_ik.influence > 0.0:
		_skeleton.set_bone_pose_rotation(_head, _skeleton.get_bone_pose_rotation(_head) * Quaternion(Vector3.RIGHT, LOOK_AT_ARM * _left_ik.influence))
	var to_model := _model.global_transform.affine_inverse() * _skeleton.global_transform
	var lowest := TOE_CLEARANCE
	for toe in _toes:
		lowest = minf(lowest, (to_model * _skeleton.get_bone_global_pose(toe).origin).y)
	_model.position.y = SLEEPER_HEIGHT if is_sleeping else TOE_CLEARANCE - lowest


## O shader da água desenha as ondas em volta do personagem. Parado, a
## correnteza ainda forma algumas em volta das pernas.
func _stir_water(delta: float) -> void:
	var wanted := 0.0
	if _wading.depth > 0.03:
		wanted = clampf(0.25 + _player.velocity.length() * 0.45, 0.0, 1.0)
	_ripple = lerpf(_ripple, wanted, 1.0 - exp(-5.0 * delta))
	RenderingServer.global_shader_parameter_set(&"player_ripple", _ripple)


func _play(animation: StringName, speed: float) -> void:
	_animation.speed_scale = speed
	if _animation.current_animation != animation:
		_animation.play(animation, _blend)
		_blend = BLEND


## Cria a mão que segura o item e a cinemática inversa do braço direito:
## a animação leva a mão até perto, e a IK a leva ao ponto exato.
func _build_arm() -> void:
	_hand = BoneAttachment3D.new()
	_hand.bone_name = "RightHand"
	_skeleton.add_child(_hand)
	var palm := Marker3D.new()
	palm.name = "Palm"
	palm.position = Vector3(0.0, PALM, 0.0)
	_hand.add_child(palm)

	_hand_target = _new_target()
	_arm_ik = _new_arm_ik("Right", _hand_target, Vector3(-1.2, 0.5, -0.4))

	_left_target = _new_target()
	_left_ik = _new_arm_ik("Left", _left_target, Vector3(1.0, 0.6, 0.1))
	var forearm := BoneAttachment3D.new()
	forearm.bone_name = "LeftLowerArm"
	_skeleton.add_child(forearm)
	_bandage = Bandage.new()
	_bandage.name = "Bandage"
	_bandage.layers = 2
	_bandage.material_override = BANDAGE_MATERIAL
	forearm.add_child(_bandage)


## A mochila nas costas: a mesma do chão, só como imagem.
func _build_backpack() -> void:
	var back := BoneAttachment3D.new()
	back.bone_name = "UpperChest"
	_skeleton.add_child(back)
	_backpack = _picture_of(ItemData.by_id(Inventory.BACKPACK))
	_backpack.position = BACKPACK_PLACE
	back.add_child(_backpack)
	for mesh: MeshInstance3D in _backpack.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = 2
	_inventory.changed.connect(_show_backpack)
	_show_backpack()


func _show_backpack() -> void:
	_backpack.visible = _inventory.has_backpack and not is_sleeping


func _build_torch() -> void:
	var hand := BoneAttachment3D.new()
	hand.bone_name = "LeftHand"
	_skeleton.add_child(hand)
	_torch = _picture_of(ItemData.by_id(Torch.ITEM))
	_torch.position = Vector3(0.0, PALM, 0.0)
	_torch.visible = false
	hand.add_child(_torch)
	# O corpo fica pronto antes do jogador, que ainda não tem "torch".
	(_player.get_node("Torch") as Torch).changed.connect(func() -> void:
		_torch.visible = _player.torch.is_lit
		(_torch.get_node("Fire") as Node3D).visible = _player.torch.is_lit
		if _player.torch.is_lit:
			_work_sound.play(0.0)
			get_tree().create_timer(0.3).timeout.connect(_work_sound.stop))


## De pé na mão, um pouco para a frente. Com as mãos ocupadas, só a luz fica.
func _aim_torch() -> void:
	if not _torch.visible:
		return
	_torch.global_basis = Basis(Quaternion(Vector3.UP, (Vector3.UP + forward() * 0.22).normalized()))
	var is_held := _holds_torch()
	(_torch.get_node("Model") as Node3D).visible = is_held
	(_torch.get_node("Fire/Flames") as Node3D).visible = is_held


func _holds_torch() -> bool:
	return _player.torch.is_lit and not (_is_treating() or _is_working()) and not _posture.is_crawling()


func _picture_of(data: ItemData) -> PickupItem:
	var item: PickupItem = data.scene().instantiate()
	item.collision_layer = 0
	return item


func _new_target() -> Node3D:
	var target := Node3D.new()
	target.top_level = true
	add_child(target)
	return target


## O cotovelo dobra para o lado de elbow, um ponto em relação ao corpo.
func _new_arm_ik(side: String, target: Node3D, elbow: Vector3) -> TwoBoneIK3D:
	var pole := Node3D.new()
	pole.position = elbow
	add_child(pole)
	var ik := TwoBoneIK3D.new()
	_skeleton.add_child(ik)
	ik.setting_count = 1
	ik.set_root_bone_name(0, side + "UpperArm")
	ik.set_middle_bone_name(0, side + "LowerArm")
	ik.set_end_bone_name(0, side + "Hand")
	ik.set_target_node(0, ik.get_path_to(target))
	ik.set_pole_node(0, ik.get_path_to(pole))
	ik.influence = 0.0
	ik.active = false
	return ik


func _on_reach_started(item: Interactable, reach: Interactor.Reach) -> void:
	var seconds := _interactor.config.pick_time
	_play_once(PICK_ANIMATIONS[reach], seconds, 0.15)
	_reaching_for = item
	_aim_hand()
	_arm_ik.active = true
	# Chega um pouco antes, para a mão já estar no item ao fechar.
	_blend_arm(1.0, seconds * _interactor.config.grab_ratio * 0.85)


## A IK move o punho. O alvo desconta a palma, na direção atual da mão.
func _aim_hand() -> void:
	if _drinking.is_busy():
		_hand_target.global_position = _water_wrist().lerp(_mouth_wrist(), _drinking.hand_raise())
	elif _hand_use.is_busy():
		_hand_target.global_position = to_global(_grab_point).lerp(_use_wrist(), _hand_use.hand_raise())
	elif _is_eating:
		_hand_target.global_position = _grab_point.lerp(_mouth_wrist(), smoothstep(0.0, 1.0, _to_mouth))
	elif _reaching_for:
		var fingers := _hand.global_basis.y.normalized()
		_hand_target.global_position = _reaching_for.reach_point(_player.global_position) + Vector3.UP * _reaching_for.grip - fingers * PALM


func _on_grabbed(item: PickupItem) -> void:
	_reaching_for = null
	item.take(_hand.get_node("Palm"))
	if _interactor.is_eating:
		_is_eating = true
		_to_mouth = 0.0
		_grab_point = _hand.global_position
	else:
		_blend_arm(0.0, 0.35)


func _on_picked(_data: ItemData) -> void:
	if _is_eating:
		_is_eating = false
		_bite_sound.play()
		_blend_arm(0.0, 0.35)


func _on_touched(_place: Interactable) -> void:
	_reaching_for = null
	_blend_arm(0.0, 0.35)


func _on_hand_use_started(stack: ItemStack, kind: HandUse.Kind) -> void:
	if _is_bent() and not _posture.is_crawling():
		_play_once(&"pick_crouch" if _posture.is_low() else &"pick_low", 0.0, 0.15)
	# A mão parte da cintura, como quem tira algo da bolsa.
	_grab_point = Vector3(-0.2, 0.85, 0.2) if not _posture.is_low() else to_local(_hand.global_position)
	if kind == HandUse.Kind.BUILD:
		_work_sound.play()
		_work.begin(_player.building.current(), _player.building.site())
	# O curativo não mostra o item: só a faixa, que sai da mão.
	if kind != HandUse.Kind.TREAT:
		_hold(stack.data)
	_aim_hand()
	_arm_ik.active = true
	_blend_arm(1.0, 0.25)


func _on_hand_use_done(_stack: ItemStack, kind: HandUse.Kind) -> void:
	match kind:
		HandUse.Kind.EAT:
			_bite_sound.play()
			_let_go()
		HandUse.Kind.SIP:
			_gulp_sound.play()
		HandUse.Kind.DROP:
			_let_go()


func _on_hand_use_ended() -> void:
	_work_sound.stop()
	_work.clear()
	_let_go()
	_one_shot_left = 0.0
	_blend = CROUCH_BLEND
	_blend_arm(0.0, 0.3)


## Mostra na mão um item da bolsa, só como imagem.
func _hold(data: ItemData) -> void:
	_let_go()
	_held = _picture_of(data)
	# Aberta para beber ou encher: a tampa sai.
	var cap := _held.get_node_or_null("Cap") as Node3D
	if cap:
		cap.visible = false
	_hand.get_node("Palm").add_child(_held)
	_aim_held()


func _let_go() -> void:
	if is_instance_valid(_held):
		_held.queue_free()
	_held = null


## A garrafa fica de pé e se inclina para a boca, ou para a água.
func _aim_held() -> void:
	if not is_instance_valid(_held):
		return
	var up := Vector3.UP
	if _drinking.is_busy():
		up = (forward() + Vector3.DOWN * 0.25).normalized()
	elif _hand_use.is_busy() and _hand_use.kind == HandUse.Kind.SIP:
		var to_mouth := _mouth() + Vector3.DOWN * LIP_DROP - _held.global_position
		up = Vector3.UP.slerp(to_mouth.normalized(), clampf(_hand_use.hand_raise() * 1.2 - 0.2, 0.0, 1.0))
	_held.global_basis = global_basis if _is_working() else Basis(Quaternion(Vector3.UP, up))


## Lugar do punho no ponto alto do gesto.
func _use_wrist() -> Vector3:
	match _hand_use.kind:
		HandUse.Kind.SIP:
			# Mais longe do rosto: o gargalo é que chega à boca.
			var away := (forward() + Vector3.UP * 0.12 - global_basis.x * 0.15).normalized()
			return _mouth() + Vector3.DOWN * LIP_DROP + away * BOTTLE_REACH - _hand.global_basis.y.normalized() * PALM
		HandUse.Kind.CATCH_RAIN:
			return _mouth() + forward() * 0.42 - global_basis.x * 0.12 + Vector3.DOWN * 0.12
		HandUse.Kind.TREAT:
			return _wrap_wrist()
		HandUse.Kind.DROP:
			return _player.drop_place + Vector3.UP * 0.06 - _hand.global_basis.y.normalized() * PALM
		HandUse.Kind.BUILD:
			return _work.right_palm - _hand.global_basis.y.normalized() * PALM
	return _mouth_wrist()


## A mão dá voltas em torno do antebraço esquerdo, levando a faixa.
func _wrap_wrist() -> Vector3:
	var place := _bandage.hand_place(_wrap_part())
	if _posture.is_crawling():
		# Com o braço no chão, a mão só passa por cima.
		var arm := _bandage.global_position
		place.y = maxf(place.y, arm.y + 0.06)
	return place - _hand.global_basis.y.normalized() * PALM


func _is_treating() -> bool:
	return _hand_use.is_busy() and _hand_use.kind == HandUse.Kind.TREAT


## Quanto da faixa já foi enrolada, de 0 a 1.
func _wrap_part() -> float:
	return clampf(inverse_lerp(WRAP_START, WRAP_END, _hand_use.time / _hand_use.duration()), 0.0, 1.0)


## A faixa cresce durante o gesto e fica no braço enquanto o cuidado valer.
func _update_bandage() -> void:
	if _is_treating():
		var part := _wrap_part()
		_bandage.show_part(part, (_hand.get_node("Palm") as Node3D).global_position if part < 1.0 else Vector3.INF)
	elif _condition.bandage_left > 0.0 or _bandage.part >= 1.0 and _player.health.is_poisoned():
		if not _bandage.visible or _bandage.part < 1.0:
			_bandage.show_part(1.0)
	else:
		_bandage.visible = false
		_bandage.part = 0.0


## Deitado, o braço já está no chão, à frente: não se ergue.
func _raise_left_arm(delta: float) -> void:
	var is_raised := (_is_treating() or _is_working()) and not _posture.is_crawling() and _hand_use.time < _hand_use.duration() - HELD_ARM_TIME
	is_raised = is_raised or _holds_torch()
	_left_ik.influence = move_toward(_left_ik.influence, float(is_raised), delta / HELD_ARM_TIME)
	_left_ik.active = _left_ik.influence > 0.0
	_left_target.global_position = _joint("LeftUpperArm") + global_basis * (TORCH_ARM if _holds_torch() else HELD_ARM)
	if _is_working():
		var fingers := (_skeleton.global_basis * _skeleton.get_bone_global_pose(_left_hand).basis.y).normalized()
		_left_target.global_position = _work.left_palm - fingers * PALM


func _joint(bone_name: String) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name)).origin


func _mouth() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_head) * MOUTH


func _is_working() -> bool:
	return _hand_use.is_busy() and _hand_use.kind == HandUse.Kind.BUILD


## Troca o que a mão segura conforme a etapa da construção.
func _update_work() -> void:
	if not _is_working():
		return
	var palm := _hand.get_node("Palm") as Node3D
	_work.step(_hand_use.time, _hand_use.duration(), self, _held.global_transform if is_instance_valid(_held) else palm.global_transform)
	var now: ItemData = (_held as PickupItem).data if is_instance_valid(_held) else null
	if _work.held != now:
		if _work.held:
			_hold(_work.held)
		else:
			_let_go()


## Trabalha abaixado.
func _is_bent() -> bool:
	return _hand_use.is_busy() and _hand_use.kind in [HandUse.Kind.BUILD, HandUse.Kind.DROP]


func _bend_time() -> float:
	return DROP_BEND_TIME if _hand_use.kind == HandUse.Kind.DROP else WORK_BEND_TIME


## Cansaço, dor ou reserva baixa: ele não para mais com a postura inteira.
func _is_worn() -> bool:
	return [Condition.Kind.PAIN, Condition.Kind.FATIGUE, Condition.Kind.RESERVE].any(_condition.is_felt)


## Falta grave de água ou comida: a postura abatida avisa antes de a vida cair.
func _is_weak() -> bool:
	return _thirst.level >= Need.Level.CRITICAL or _hunger.level >= Need.Level.CRITICAL


func _on_drinking_started() -> void:
	_play_once(&"pick_crouch" if _posture.is_low() else &"pick_low", 0.0, 0.15)
	if _drinking.is_filling:
		_hold(_inventory.bottle().data)
	_aim_hand()
	_arm_ik.active = true
	_blend_arm(1.0, _drinking.config.bend_time * 0.9)


func _on_drinking_ended() -> void:
	_let_go()
	_one_shot_left = 0.0
	_blend = CROUCH_BLEND
	_blend_arm(0.0, 0.2)


## Abaixa-se com a animação de pegar, segura no ponto mais baixo e se ergue.
## Só o ritmo muda: saltar de ponto em ponto congelaria a mistura das poses.
func _hold_bent(time: float, duration: float, bend_time: float, rise_time: float) -> void:
	var length := _animation.current_animation_length
	if time > duration - rise_time:
		_animation.speed_scale = (1.0 - PICK_LOWEST) * length / rise_time
		if _arm_ik.influence >= 1.0:
			_blend_arm(0.0, rise_time * 0.6)
	elif _animation.current_animation_position < PICK_LOWEST * length:
		_animation.speed_scale = PICK_LOWEST * length / bend_time
	else:
		_animation.speed_scale = 0.0


## Lugar do punho para os dedos tocarem a água.
func _water_wrist() -> Vector3:
	return _drinking.water_point - _hand.global_basis.y.normalized() * PALM


## Lugar do punho para a palma chegar à boca, vinda de baixo.
func _mouth_wrist() -> Vector3:
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head)
	return head * (MOUTH + Vector3(0.0, -0.05, 0.06))


func _on_gave_up() -> void:
	_reaching_for = null
	_is_eating = false
	_one_shot_left = 0.0
	_blend_arm(0.0, 0.2)


func _blend_arm(influence: float, seconds: float) -> void:
	if _arm_tween:
		_arm_tween.kill()
	_arm_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	_arm_tween.tween_property(_arm_ik, "influence", influence, seconds)
	if influence == 0.0:
		_arm_tween.tween_callback(func() -> void: _arm_ik.active = false)


## Toca uma vez. Com seconds, ajusta o ritmo para durar esse tempo.
func _play_once(animation: StringName, seconds := 0.0, blend := 0.06) -> void:
	var length := _animation.get_animation(animation).length
	if seconds <= 0.0:
		seconds = length
	_animation.speed_scale = length / seconds
	_animation.play(animation, blend)
	_animation.seek(0.0)
	_one_shot_left = seconds


func _on_jump_started() -> void:
	_play_once("jump_windup", _player.config.jump_windup)


func _on_jumped() -> void:
	# O encolher das pernas acompanha a altura configurada para o pulo.
	_play_once("jump_flight", _player.jump_duration())


func _on_landed() -> void:
	_one_shot_left = 0.0
	if _posture.is_low():
		return
	if Vector2(_player.velocity.x, _player.velocity.z).length() < RUNNING_LANDING_SPEED:
		_play_once("land")


func _on_posture_changed(kind: Posture.Kind, previous: Posture.Kind) -> void:
	_one_shot_left = 0.0
	_blend = CROUCH_BLEND
	if kind == Posture.Kind.CRAWLING:
		_play_once("lie_down", _posture.config.lie_down_time, 0.2)
	elif previous == Posture.Kind.CRAWLING:
		_play_once("get_up", _posture.config.lie_down_time, 0.1)


func _on_jump_denied() -> void:
	_play_once("jump_denied")
	_denied_sound.play()


func _on_tired_changed(is_tired: bool) -> void:
	if is_tired and not _breath.playing:
		_breath.play()


func _on_breath_finished() -> void:
	# Repete só enquanto o cansaço durar, sem cortar a respiração no meio.
	if _stamina.is_tired:
		_breath.play()
