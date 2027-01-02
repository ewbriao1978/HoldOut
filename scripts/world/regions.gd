class_name Regions
extends Node
## Carrega as regiões e troca de uma para a outra, sem parar o jogo.
##
## Enquanto Arthur anda no túnel, a próxima é lida do disco e montada aos
## poucos, escondida. Passada a curva, uma some e a outra aparece. Ao descer o
## degrau, a troca vale: a região de trás dorme, invisível, sem física e sem
## bichos. Ela não sai da memória, porque uma morte pode levar de volta a ela.
##
## Não conhece os outros sistemas: quem depende da região escuta os Signals.

## A região em que o jogo acontece mudou, a pé ou por um ponto salvo.
signal entered(region: Node3D)
## Ele chegou a uma região nova a pé. Vem depois de "entered".
signal crossed(id: StringName)

## Tempo de montagem por quadro, em milissegundos.
const BUDGET := 3.0
## Um nó simples com mais filhos do que isto é montado filho a filho.
const SPLIT := 3

@export var player: Player
## A região que já está na cena, e o nome dela nos pontos salvos.
@export var first: Node3D
@export var first_id := &"first_area"
@export var passage: Passage
## Caminhos, e não cenas: uma PackedScene aqui carregaria tudo no começo.
@export var scenes: Dictionary[StringName, String] = {}

var current: Node3D
var id: StringName

var _loaded: Dictionary[StringName, Node3D] = {}
## A que está a caminho: lida do disco, depois criada, depois montada.
var _coming := &""
var _task := -1
## Escrito pela outra linha de execução: só vale depois de a tarefa terminar.
var _result: Node3D
var _made: Node3D
## O que falta pôr na árvore: [pai, filho].
var _pieces: Array[Array] = []
## Partes da região de trás que ainda vão dormir, e como cada uma estava.
var _drowsy: Array[Node] = []
var _modes: Dictionary[Node, Node.ProcessMode] = {}


func _ready() -> void:
	current = first
	id = first_id
	_loaded[first_id] = first


func _exit_tree() -> void:
	if _coming:
		finish(_coming)


func _physics_process(_delta: float) -> void:
	if id == passage.leads_to:
		return
	var depth := passage.depth_of(player)
	if depth > 0.0:
		prepare(passage.leads_to)
	var is_beyond := depth > Passage.TURN
	if is_beyond:
		finish(passage.leads_to)
	current.visible = not is_beyond
	if _loaded.has(passage.leads_to):
		_loaded[passage.leads_to].visible = is_beyond
	if is_beyond and passage.has_dropped(player):
		go_to(passage.leads_to)
		crossed.emit(id)


func _process(_delta: float) -> void:
	if _coming:
		_advance()
	var start := Time.get_ticks_usec()
	while not _drowsy.is_empty() and Time.get_ticks_usec() - start < BUDGET * 1000.0:
		_put_to_sleep(_drowsy.pop_front())


func has(region: StringName) -> bool:
	return region == first_id or scenes.has(region)


func items() -> ItemArea:
	return current.get_node("Items")


## Começa a trazer uma região, sem esperar por ela.
func prepare(region: StringName) -> void:
	if _loaded.has(region):
		_wake(_loaded[region])
	elif _coming != region:
		_coming = region
		ResourceLoader.load_threaded_request(scenes[region])


## Traz o que faltar, de uma vez. Trava a tela se ela não estava a caminho.
func finish(region: StringName) -> void:
	prepare(region)
	while _coming:
		_advance(true)


## Passa a jogar em outra região. Quem chama põe o jogador no lugar.
func go_to(region: StringName) -> void:
	if region == id:
		return
	finish(region)
	var behind := current
	current = _loaded[region]
	id = region
	current.visible = true
	behind.visible = false
	# Tirar toda a física de uma vez daria um tranco.
	_drowsy = _parts_of(behind)
	(behind.get_node("Items") as ItemArea).is_active = false
	items().is_active = true
	entered.emit(current)


## Verdadeiro quando a região inteira já parou.
func is_asleep(region: Node3D) -> bool:
	return _parts_of(region).all(func(part: Node) -> bool: return not part.can_process())


func _put_to_sleep(part: Node) -> void:
	if not is_instance_valid(part):
		return
	_modes[part] = part.process_mode
	part.process_mode = Node.PROCESS_MODE_DISABLED


func _wake(region: Node3D) -> void:
	for part in _parts_of(region):
		_drowsy.erase(part)
		if _modes.has(part):
			part.process_mode = _modes[part]
			_modes.erase(part)


## Os filhos da região; os dos nós simples com muitos filhos, um a um.
func _parts_of(region: Node3D) -> Array[Node]:
	var parts: Array[Node] = []
	for child in region.get_children():
		if _is_split(child):
			parts.append_array(child.get_children())
		parts.append(child)
	return parts


func _is_split(node: Node) -> bool:
	return node.get_script() == null and node.get_class() == "Node3D" and node.get_child_count() > SPLIT


## Um passo do carregamento. Com pressa, vai até o fim de cada etapa.
func _advance(in_hurry := false) -> void:
	if _made == null:
		if not in_hurry and ResourceLoader.load_threaded_get_status(scenes[_coming]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if _task < 0:
			var packed: PackedScene = ResourceLoader.load_threaded_get(scenes[_coming])
			_task = WorkerThreadPool.add_task(func() -> void: _result = packed.instantiate())
		if not in_hurry and not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_made = _result
		_result = null
		_take_apart()
	var start := Time.get_ticks_usec()
	while not _pieces.is_empty() and (in_hurry or Time.get_ticks_usec() - start < BUDGET * 1000.0):
		var piece: Array = _pieces.pop_front()
		piece[0].add_child(piece[1])
	if _pieces.is_empty():
		_loaded[_coming] = _made
		_made = null
		_coming = &""


## Separa os filhos, para entrarem na árvore aos poucos.
func _take_apart() -> void:
	(_made.get_node("Items") as ItemArea).is_active = false
	for child in _made.get_children():
		_pieces.append([_made, child])
		if _is_split(child):
			for grandchild in child.get_children():
				_pieces.append([child, grandchild])
	for piece in _pieces:
		piece[1].owner = null
		piece[0].remove_child(piece[1])
	_made.visible = false
	get_parent().add_child(_made)
