extends SceneTree
## Testa a fogueira, a cama e o sono, e passa uma noite inteira na região 1
## só com o que se acha nela.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tests/test_camp.gd

const SHELTER := Vector2(11.4, -65.4)
const OPEN := Vector2(-47, 44)
const FOLDER := "user://saves_test_camp"

var _failures := 0
var _main: Node
var _player: Player
var _bag: Inventory
var _camp: Camp
var _sleep: Sleep
var _clock: DayCycle
var _weather: Weather
var _game: SaveGame
var _notices: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await _open()
	await _test_night()
	await _test_fire()
	await _test_lighter()
	await _test_refusals()
	await _test_wake_ups()
	await _test_bed_reach()
	await _test_animals()
	_test_saves()
	_main.free()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	OS.delay_msec(100)
	await process_frame
	quit(0 if _failures == 0 else 1)


## O caminho completo: achar, construir, dormir, salvar, morrer e voltar.
func _test_night() -> void:
	_dry()
	await _search("CrashSite/Suitcase/Stash")
	_bag.add(_data("backpack"))
	await _search("CrashSite/PilotCoat/Stash")
	_check(_bag.find("lighter") != null, "o isqueiro está no casaco do piloto")
	await _pick("WaterBottle")
	await _pick("FirstAidKit")
	for item: String in ["DryBranch", "DryBranch3", "DryBranch4"]:
		await _pick(item)
	for item in _nearest("palm_leaf", 4):
		await _pick(item)
	_check(_bag.count(_data("dry_branch")) == 3 and _bag.count(_data("palm_leaf")) == 4 and _bag.used() <= _bag.capacity(), "garrafa, kit e o material de uma noite cabem na mochila (%d de %d)" % [_bag.used(), _bag.capacity()])
	_clock.set_hour(18.5)
	await _place(SHELTER)
	var notes := _bag.count(_data("money"))
	_notices.clear()
	_player.building.start(_kind("campfire"))
	_check(_notices == ["NOTICE_USE_SPOT"] and not _player.hand_use.is_busy(), "longe do lugar marcado, diz para chegar mais perto")
	var marks := _main.get_node("FirstArea/CampSpots")
	await _place(Vector2(11.9, -66.4))
	_check(_shown(marks) == "", "perto dos dois lugares, sem nada escolhido na roda, o chão fica limpo")
	await _choose("lighter")
	_check(_shown(marks) == "Fire", "com o isqueiro escolhido, aparece só o lugar da fogueira (%s)" % _shown(marks))
	await _wait(BagPanel.PICK_SECONDS + 1.0)
	_check(_shown(marks) == "Fire" and _player.chosen == _bag.find("lighter"), "a escolha espera enquanto a marca está à vista")
	await _choose("palm_leaf")
	_check(_shown(marks) == "Bed", "com a folha escolhida, aparece só o lugar da cama (%s)" % _shown(marks))
	await _place(Vector2(12.0, -64.6))
	await _choose("lighter")
	_check(_shown(marks) == "", "a mais de dois metros, a marca some")
	await _place(Vector2(12.0, -65.9))
	await _choose("lighter")
	_check(_shown(marks) == "Fire", "a menos de dois metros, ela aparece")
	await _interact()
	_check(_player.building.is_going(), "E o leva até a fogueira")
	await _wait(1.5)
	var gap_to_fire := _flat(_player.global_position).distance_to(_flat(marks.get_node("Fire").global_position))
	_check(gap_to_fire > 0.55 and gap_to_fire < 1.0, "ele para à distância de trabalho (%.2f m)" % gap_to_fire)
	_check(_player.hand_use.is_busy(), "começa a fogueira no abrigo de pedra")
	await _watch_work("campfire")
	var fire := _fire()
	_check(fire != null and fire.is_lit and _bag.find("dry_branch") == null and _bag.count(_data("money")) == notes - 1, "gasta 3 galhos e 1 maço de dinheiro, e acende")
	await _choose("lighter")
	_check(_shown(marks) == "", "feita a fogueira, o isqueiro não marca mais nada")
	await _place(SHELTER)
	var body: Node3D = _player.get_node("Body")
	var facing := body.rotation.y
	var ways := 0
	for turn in 12:
		body.rotation.y = facing + turn * TAU / 12.0
		ways += int(_player.building._find_place(_kind("leaf_bed")))
	_check(ways == 12, "com a fogueira acesa, a cama cabe ao lado em %d de 12 direções" % ways)
	for turn in 12:
		body.rotation.y = facing + turn * TAU / 12.0
		if _player.building._find_place(_kind("leaf_bed")):
			break
	await _place(Vector2(12.2, -66.0))
	await _choose("palm_leaf")
	await _interact()
	while _player.building.is_going():
		await physics_frame
	await _watch_work("leaf_bed")
	var bed := _bed()
	if bed == null:
		print("       avisos: ", _notices)
	_check(bed != null and _bag.find("palm_leaf") == null, "4 folhas viram uma cama")
	if fire == null or bed == null:
		return
	var gap := bed.global_transform.affine_inverse() * fire.global_position
	_check((absf(gap.x) > 0.85 or absf(gap.z) > 1.4) and absf(gap.y) < 0.25, "a fogueira fica ao lado da cama, no mesmo chão (%.1f m)" % Vector2(gap.x, gap.z).length())
	var over := 0
	for turn in 12:
		body.rotation.y = turn * TAU / 12.0
		if _player.building._find_place(_kind("campfire")):
			var near := bed.global_transform.affine_inverse() * _player.building._place.origin
			over += int(absf(near.x) < 0.8 and absf(near.z) < 1.2)
	_check(_main.get_node("Rain").is_covered(bed.global_position + bed.global_basis.z) and _main.get_node("Rain").is_covered(bed.global_position - bed.global_basis.z), "a cama inteira fica sob o teto")
	_check(over == 0, "outra fogueira também não cai sobre a cama")
	# O comando na cama, com a tecla do jogo.
	_clock.set_hour(18.5)
	var rig := _player.get_node("CameraRig") as CameraRig
	var look := Vector2(rig.yaw, rig.pitch)
	var spot := Vector3.INF
	# Dos lados e dos pés: uma parede ou o fogo podem ocupar alguns.
	var offers := 0
	for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1.6), Vector3(0, 0, -1.6)]:
		await _place(_flat(bed.global_transform * side))
		await _look_at(bed)
		if _player.interactor.target == bed:
			offers += 1
			spot = bed.global_transform * side
	_check(offers == 4, "perto da cama, a tela oferece dormir (em %d de 4 lados)" % offers)
	await _place(_flat(spot))
	await _look_at(bed)
	await _interact()
	await _wait(2.0)
	_check(_player.is_asleep, "E deita na cama, mesmo fora da distância exata")
	_player.health.take(preload("res://resources/fauna/goliath_bite.tres"), Vector3.ZERO)
	await _wait(1.5)
	_check(not _player.is_asleep and _sleep.stage == Sleep.Stage.AWAKE and not _sleep._watcher.current, "um golpe no meio do sono devolve a câmera e o comando")
	_player.health.revive()
	rig.yaw = look.x
	rig.pitch = look.y
	await _place(SHELTER)
	_check(_sleep.is_peaceful(bed), "teto e fogo aceso: dorme em paz")
	_clock.set_hour(10.5)
	_player.condition.awake_minutes = 1.0
	_check(_sleep.refusal(bed) == "", "e, em paz, a qualquer hora")
	_clock.set_hour(18.5)
	_player.condition.awake_minutes = 40.0
	_player.condition.wetness = 0.8
	var before := [_player.thirst.value, _player.hunger.value, _player.condition.reserve, _clock.day()]
	_game.open(FOLDER)
	_sleep.start(bed)
	_check(_player.is_asleep and not _player.can_use_hands(), "deita-se, e os comandos param")
	await _wait(Sleep.CLOSE_SECONDS + Sleep.PASS_SECONDS / 2.0)
	var hour := _clock.hour()
	_check(_clock.is_night() and hour < 6.0 and _sleep._watcher.current and _sleep._dial.visible, "no meio do sono, a câmera mostra a noite passando (%.1f h)" % hour)
	await _sleep_over()
	print("       acordou às %.1f h; água %.0f → %.0f, comida %.0f → %.0f" % [_clock.hour(), before[0], _player.thirst.value, before[1], _player.hunger.value])
	_check(not _player.is_asleep and _clock.day() == before[3] + 1 and _clock.hour() < 7.0, "acorda ao amanhecer")
	_check(_player.condition.awake_minutes < 1.0 and _player.condition.wetness < 0.05, "descansado e seco")
	_check(before[0] - _player.thirst.value < 20.0 and _player.condition.reserve >= before[2] - 0.1 and _player.health.value > 90.0, "a noite gasta pouca água e nenhuma reserva")
	_check(_player.posture.kind != Posture.Kind.CRAWLING and not _player.is_browsing, "de pé e no comando")
	_check(not fire.is_lit, "o fogo queimou a lenha durante a noite")
	_check(_game._current.point == Sleep.POINT, "e o jogo foi salvo")
	# Outra fogueira depois de salvar: a morte volta ao amanhecer, sem ela.
	_camp.build(_kind("campfire"), Transform3D(Basis.IDENTITY, fire.global_position + Vector3(0, 0, 3)))
	_player.health._set_value(0.0, "")
	await _wait(6.5)
	_check(_camp.get_child_count() == 2 and _bed() != null and not _fire().is_lit and not _player.health.is_dead, "a morte volta à manhã, com a cama e a fogueira")


## Escolhe o isqueiro na faixa e aperta o botão de ação, como na mão.
func _test_lighter() -> void:
	var panel: BagPanel = _main.get_node("BagPanel")
	_dry()
	_camp.clear()
	await _place(OPEN)
	_bag.clear()
	for id: String in ["lighter", "palm_leaf", "dry_branch", "dry_branch", "dry_branch"]:
		_bag.add(_data(id))
	await _wait(0.1)
	var lighter: Button = null
	for tile in panel._item_tiles():
		if tile.get_meta("stack") == _bag.find("lighter"):
			lighter = tile
	_check(lighter.get_meta("key") > 0, "o isqueiro tem número na faixa (%d)" % lighter.get_meta("key"))
	panel._pick(lighter)
	await _wait(0.1)
	var tip: String = (panel.get_node("%TipText") as Label).text
	_check(tip == "Isqueiro  ·  [E] Acender fogueira (3 de 3 galhos)", "escolhido, a tela diz o que E faz (%s)" % tip)
	await _interact()
	_check(_player.hand_use.is_busy() and _player.hand_use.kind == HandUse.Kind.BUILD, "E começa a fogueira")
	_check(_player.chosen == null, "e o item se solta")
	await _wait(_kind("campfire").seconds + 0.5)
	_check(_fire() != null and _fire().is_lit, "e ela acende")
	# Apagada e à frente, o isqueiro a acende de novo, em vez de fazer outra.
	_fire()._put_out()
	_bag.add(_data("dry_branch"))
	(_player.get_node("CameraRig") as CameraRig).pitch = -0.6
	await _wait(0.4)
	_check(_player.interactor.target == _fire(), "a fogueira apagada está ao alcance")
	for tile in panel._item_tiles():
		if tile.get_meta("stack") == _bag.find("lighter"):
			panel._pick(tile)
	await _wait(0.1)
	await _interact()
	await _wait(3.0)
	_check(_fire().is_lit and _bag.find("dry_branch") == null, "o isqueiro reacende a mesma fogueira")
	_camp.clear()


## As peças vão ao lugar uma a uma, e as duas mãos trabalham.
func _watch_work(id: String) -> void:
	var body := _player.get_node("Body") as PlayerBody
	var laid: Array[int] = []
	var stops := 0
	var left := AABB(body.to_local(body._work.left_palm), Vector3.ZERO)
	while _player.hand_use.is_busy():
		if body._work._laid > 0 and not laid.has(body._work._laid):
			laid.append(body._work._laid)
		if _player.hand_use.time > 1.0 and _player.hand_use.time < 4.0:
			left = left.expand(body.to_local(body._work.left_palm)) if stops else AABB(body.to_local(body._work.left_palm), Vector3.ZERO)
			stops += 1
		await physics_frame
	await _wait(0.5)
	_check(laid == range(1, _kind(id).amount + 1), "%s: as peças são postas uma a uma (%s)" % [id, laid])
	_check(left.size.length() > 0.1, "%s: a mão esquerda também trabalha" % id)
	_check(body._work.get_child_count() == 0 and not is_instance_valid(body._held), "%s: no fim, não sobra peça solta nem na mão" % id)


## De todos os lados e em cima da cama: a opção não pisca e E sempre deita.
func _test_bed_reach() -> void:
	_dry()
	_camp.clear()
	_bag.clear()
	_clock.set_hour(10.5)
	_player.condition.reset()
	var spot: CampSpot = _main.get_node("FirstArea/CampSpots/Bed")
	var bed := _camp.build(_kind("leaf_bed"), spot.global_transform) as LeafBed
	_bag.add(_data("stone"))
	var gave := [0, 0]
	var on_change := func(_item: Interactable) -> void: gave[1] += 1
	_player.interactor.gave_up.connect(func() -> void: gave[0] += 1)
	var slept := 0
	for turn in 8:
		var at := bed.global_position + Vector3(sin(turn * TAU / 8.0), 0.0, cos(turn * TAU / 8.0)) * (1.2 if turn % 2 else 0.1)
		await _place(_flat(at))
		_player.interactor.target_changed.connect(on_change)
		await _wait(0.5)
		_player.interactor.target_changed.disconnect(on_change)
		# Um item escolhido na roda não pode roubar a tecla.
		await _choose("stone")
		await _interact()
		await _wait(0.9)
		slept += int(_player.is_asleep)
		_sleep._interrupt()
		await _wait(1.2)
	_check(slept == 8 and gave == [0, 0], "de 8 lugares, de manhã e sem fogo, E deita em %d; desistiu %d, piscou %d" % [slept, gave[0], gave[1]])
	_bag.clear()
	_camp.clear()


## Escolhe o item como a roda do mouse faz.
func _choose(id: String) -> void:
	var panel: BagPanel = _main.get_node("BagPanel")
	for tile in panel._item_tiles():
		if (tile.get_meta("stack") as ItemStack).data.id == id:
			panel._pick(tile)
	await _wait(CampSpot.FADE_SECONDS + 0.2)


## Os lugares com a marca à vista.
func _shown(marks: Node) -> String:
	var names := marks.get_children().filter(func(spot: CampSpot) -> bool: return (spot.get_node("Glass") as Node3D).visible)
	return " ".join(names.map(func(spot: Node) -> String: return spot.name))


func _look_at(thing: Node3D) -> void:
	var to := thing.global_position - _player.global_position
	var rig := _player.get_node("CameraRig") as CameraRig
	rig.yaw = atan2(-to.x, -to.z)
	rig.pitch = -0.6
	await _wait(0.4)


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## Espera o sono acabar, com um limite.
func _sleep_over() -> void:
	for i in 1500:
		if _sleep.stage == Sleep.Stage.AWAKE:
			break
		await physics_frame
	await _wait(0.1)


func _interact() -> void:
	Input.action_press("interact")
	await _wait(0.05)
	Input.action_release("interact")
	await _wait(0.05)


func _test_fire() -> void:
	_dry()
	_camp.clear()
	await _place(OPEN)
	_bag.clear()
	_bag.add(_data("dry_branch"))
	_notices.clear()
	_player.building.start(_kind("campfire"))
	_check(_notices == ["Galho seco: tenho 1, preciso de 3."], "com um galho só, diz quantos faltam (%s)" % ", ".join(_notices))
	for i in 2:
		_bag.add(_data("dry_branch"))
	_notices.clear()
	_player.building.start(_kind("campfire"))
	_bag.add(_data("lighter"))
	_player.building.start(_kind("campfire"))
	_check(_notices == ["NOTICE_NEEDS_FLAME", "NOTICE_NEEDS_TINDER"], "sem isqueiro ou sem algo seco, diz o que falta")
	_bag.add(_data("palm_leaf"))
	_rain()
	await _wait(0.2)
	_notices.clear()
	_player.building.start(_kind("campfire"))
	_check(_notices == ["NOTICE_TOO_WET"], "na chuva, a céu aberto, recusa")
	_dry()
	await _wait(0.2)
	_player.building.start(_kind("campfire"))
	await _wait(1.0)
	_player.health.take(preload("res://resources/fauna/goliath_bite.tres"), _player.global_position)
	await _wait(0.2)
	_check(not _player.hand_use.is_busy() and _bag.count(_data("dry_branch")) == 3 and _fire() == null, "um golpe interrompe sem gastar nada")
	_check((_player.get_node("Body") as PlayerBody)._work.get_child_count() == 0, "e as peças já postas somem")
	_player.health.revive()
	await _wait(1.0)
	_notices.clear()
	_player.building.start(_kind("campfire"))
	await _wait(5.6)
	var fire := _fire()
	_check(fire != null and fire.is_lit, "acende em lugar seco")
	if fire == null:
		return
	_player.condition.wetness = 1.0
	_player.condition.warmth = -0.8
	await _wait(0.2)
	_check(_player.condition.fire > 0.9, "perto do fogo, ele se aquece")
	_player.condition.advance(100.0)
	_check(_player.condition.wetness < 0.25 and _player.condition.warmth > -0.1, "e seca em menos de dois minutos")
	# Pôr um galho com o comando do jogo.
	_bag.add(_data("dry_branch"))
	await _wait(0.4)
	_check(_player.interactor.target == fire, "a fogueira pode ser usada")
	var fuel := fire.fuel
	_player.interactor.pick()
	await _wait(3.0)
	_check(fire.fuel > fuel + 150.0 and _bag.find("dry_branch") == null, "pôr um galho dá mais 3 min de fogo")
	fire.advance(60.0, 0.0)
	_check(fire.is_lit, "sem chuva, continua")
	_rain()
	_camp.advance(20.0)
	_check(fire.is_lit, "a chuva demora a apagar")
	_camp.advance(10.0)
	_check(not fire.is_lit and fire.fuel > 0.0, "mas apaga, e a lenha fica")
	# Sob a pedra, a chuva não apaga.
	await _place(SHELTER)
	var dry := _camp.build(_kind("campfire"), Transform3D(Basis.IDENTITY, _player.global_position + Vector3(0.9, 0, 0))) as Campfire
	_rain()
	await _wait(0.1)
	_camp.advance(60.0)
	_check(dry.is_lit, "no abrigo, o fogo resiste à chuva")
	_camp.clear()


func _test_refusals() -> void:
	_dry()
	await _place(OPEN)
	_clock.set_hour(10.0)
	_player.condition.reset()
	var bed := _camp.build(_kind("leaf_bed"), Transform3D(Basis.IDENTITY, _player.global_position)) as LeafBed
	await _wait(0.1)
	_check(_sleep.refusal(bed) == "NOTICE_NOT_SLEEPY", "de manhã e descansado, não tem sono")
	_player.condition.awake_minutes = 30.0
	_check(_sleep.refusal(bed) == "", "cansado, dorme até de dia")
	_rain()
	await _wait(0.1)
	_check(_sleep.refusal(bed) == "NOTICE_SLEEP_RAIN", "não dorme na chuva")
	_dry()
	await _wait(0.1)
	_player.thirst._set_value(0.0)
	_check(_sleep.refusal(bed) == "NOTICE_SLEEP_NEED", "nem sem água nenhuma")
	_player.thirst.reset()
	_player.health.take(preload("res://resources/fauna/lancehead_bite.tres"), Vector3.ZERO)
	_check(_sleep.refusal(bed) == "NOTICE_SLEEP_VENOM", "nem envenenado")
	_player.health.revive()


func _test_wake_ups() -> void:
	var bed := _bed()
	await _wait(1.0)
	_clock.set_hour(20.0)
	_weather.load_state({"state": 0.0, "time_left": 150.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})
	var reasons: Array[String] = []
	_sleep.woke.connect(func(reason: String) -> void: reasons.append(reason))
	_sleep.start(bed)
	await _sleep_over()
	_check(reasons == ["SLEEP_RAIN"] and _clock.is_night() and _game._pending != Sleep.POINT, "a chuva acorda quem dorme sem teto, e o jogo não salva ali")
	_dry()
	await _wait(0.2)
	_player.thirst._set_value(20.0)
	reasons.clear()
	_sleep.start(bed)
	await _sleep_over()
	_check(reasons == ["SLEEP_THIRST"] and not _player.health.is_dead and _player.thirst.value > 5.0, "a sede acorda antes de fazer mal")
	_player.thirst.reset()
	_sleep.start(bed)
	await _wait(0.5)
	_player.health.take(preload("res://resources/fauna/goliath_bite.tres"), Vector3.ZERO)
	await _wait(0.2)
	_check(not _player.is_asleep and (_main.get_node("Hud") as CanvasLayer).visible, "um golpe acorda na hora")
	_player.health.revive()
	_camp.clear()


## Cobras e aranhas respeitam o fogo.
func _test_animals() -> void:
	_dry()
	var snake: Lancehead = _main.get_node("FirstArea/Fauna/Lancehead1")
	var spider: Goliath = _main.get_node("FirstArea/Fauna/Goliath1")
	for animal: Animal in [snake, spider]:
		var at := animal.global_position
		_player.health.revive()
		_player.global_position = at + Vector3(2.0, 0.3, 0.0)
		_player.reset_physics_interpolation()
		await _wait(1.0)
		_camp.build(_kind("campfire"), Transform3D(Basis.IDENTITY, animal._ground(at + Vector3(1.2, 0, 0))))
		await _wait(3.0)
		var health := _player.health.value
		await _wait(6.0)
		if animal is Lancehead:
			_check(animal._trail[0].distance_to(at) > 2.0 or animal.state == Lancehead.State.FLEEING, "a jararaca se afasta do fogo")
		else:
			_check(animal.state in [Goliath.State.HIDING, Goliath.State.FLEEING], "a golias fica na toca")
		_check(_player.health.value >= health, "e não ataca quem está junto dele")
		_camp.clear()


func _test_saves() -> void:
	_check(Camp.is_state([["campfire", [1.0, 2.0, 3.0], 0.0, [100.0, true]], ["leaf_bed", [1.0, 2.0, 3.0], 0.0, []]]), "aceita um acampamento correto")
	for bad: Variant in [3.0, [["campfire", [1.0, 2.0], 0.0, []]], [["campfire", [1.0, 2.0, 3.0], 0.0, []]], [["leaf_bed", [1.0, NAN, 3.0], 0.0, []]]]:
		_check(not Camp.is_state(bad), "recusa um acampamento estragado")
	var old := _game._capture("antigo")
	old.erase("camp")
	_check(_game._is_valid(old), "um jogo salvo antes desta versão ainda vale")
	_camp.build(_kind("leaf_bed"), Transform3D.IDENTITY)
	_game._current = old
	_game.restore()
	_check(_camp.get_child_count() == 0, "e volta sem acampamento")
	# O jogo salvo do Eduardo: a fogueira a 46 cm do centro da cama.
	_camp.load_state([["leaf_bed", [12.16, 6.55, -67.27], 2.96, []], ["campfire", [11.93, 6.54, -66.87], 3.08, [500.0, true]]])
	var gap := _bed().global_transform.affine_inverse() * _fire().global_position
	_check(absf(gap.x) > 1.0 and _fire().global_position.x > 10.3 and _fire().global_position.x < 13.8, "em um jogo antigo, a fogueira sai de cima da cama e fica dentro do abrigo")
	_camp.clear()


func _open() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	_bag = _player.get_node("Inventory")
	_camp = _main.get_node("Camp")
	_sleep = _main.get_node("Sleep")
	_clock = _main.get_node("DayCycle")
	_weather = _main.get_node("Weather")
	_game = _main.get_node("SaveGame")
	_player.notice.connect(func(key: String) -> void: _notices.append(key))
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	await _wait(0.5)


func _dry() -> void:
	_weather.load_state({"state": 0.0, "time_left": 5000.0, "strength": 1.0, "clouds": 0.0, "rain": 0.0, "wetness": 0.0})


func _rain() -> void:
	_weather.load_state({"state": 2.0, "time_left": 900.0, "strength": 1.0, "clouds": 1.0, "rain": 1.0, "wetness": 1.0})


func _search(path: String) -> void:
	var stash: Stash = _main.get_node("FirstArea/" + path)
	await _reach(stash)
	_player.interactor.pick()
	await _wait(3.0)
	_check(stash.remaining.size() < stash.contents.size(), "revista %s" % path)


func _pick(item: String) -> void:
	var node: PickupItem = _main.get_node("FirstArea/Items/" + item)
	await _reach(node)
	_player.interactor.pick()
	await _wait(3.0)
	_check(not is_instance_valid(node), "pega %s" % item)


## Põe o personagem ao lado, de frente, no lado em que o alvo é alcançável.
func _reach(goal: Interactable) -> void:
	for turn in 8:
		var away := Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0) * 0.9
		await _place(Vector2(goal.global_position.x + away.x, goal.global_position.z + away.z))
		(_player.get_node("CameraRig") as CameraRig).yaw = turn * TAU / 8.0
		(_player.get_node("CameraRig") as CameraRig).pitch = -0.6
		await _wait(0.4)
		if _player.interactor.target == goal:
			return


func _nearest(id: String, amount: int) -> Array[String]:
	var found: Array[String] = []
	for item: PickupItem in _main.get_node("FirstArea/Items").get_children():
		if item.data.id == id and found.size() < amount:
			found.append(String(item.name))
	return found


func _place(at: Vector2) -> void:
	var space := _player.get_world_3d().direct_space_state
	var from := 40.0
	# Dentro do abrigo, o raio parte de baixo da pedra.
	if at.distance_to(SHELTER) < 4.0:
		from = 8.4
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, from, at.y), Vector3(at.x, -10, at.y), 1, [_player.get_rid()]))
	_player.return_to(Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.05))
	await _wait(0.4)


func _kind(id: String) -> Buildable:
	return load("res://resources/camp/%s.tres" % id)


func _data(id: String) -> ItemData:
	return ItemData.by_id(id)


func _fire() -> Campfire:
	for thing in _camp.get_children():
		if thing is Campfire:
			return thing
	return null


func _bed() -> LeafBed:
	for thing in _camp.get_children():
		if thing is LeafBed:
			return thing
	return null


func _wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _check(passed: bool, description: String) -> void:
	print("  %s  %s" % ["ok   " if passed else "FALHA", description])
	if not passed:
		_failures += 1
