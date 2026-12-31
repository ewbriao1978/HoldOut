class_name SaveStore
extends RefCounted
## Guarda os três últimos pontos em disco. Só cuida de arquivos: não sabe o
## que há dentro de um ponto, e pergunta a "validator" se o conteúdo presta.
##
## Cada arquivo tem duas linhas: a soma SHA-256 e o texto JSON. Se um só
## caractere mudar, a soma não bate, e o arquivo é ignorado.

## Muda quando pontos antigos deixarem de servir, por exemplo com outro mapa.
const FORMAT := 1
const SLOTS := 3

## Verdadeiro se a última leitura encontrou um arquivo estragado.
var found_damage := false

var _folder: String
var _validator: Callable


func _init(folder: String, validator: Callable) -> void:
	_folder = folder
	_validator = validator


func path_of(slot: int) -> String:
	return _folder.path_join("ponto_%d.save" % slot)


## O ponto válido mais recente; vazio se não houver nenhum.
func latest() -> Dictionary:
	found_damage = false
	var best := {}
	for slot in SLOTS:
		var content := _read(path_of(slot))
		if content.is_empty():
			found_damage = found_damage or FileAccess.file_exists(path_of(slot))
		elif best.is_empty() or content.number > best.number:
			best = content
	return best.get("state", {})


## Grava em um arquivo à parte, confere e só então troca pelo mais antigo.
## Assim, uma falha no meio nunca estraga os pontos que já existiam.
## Com "alone", os outros pontos são apagados depois: é um novo jogo.
func write(state: Dictionary, alone := false) -> bool:
	var target := 0
	var oldest := INF
	var newest := 0.0
	for slot in SLOTS:
		var content := _read(path_of(slot))
		var number: float = content.get("number", -1.0)
		newest = maxf(newest, number)
		if number < oldest:
			oldest = number
			target = slot
	var text := JSON.stringify({"format": FORMAT, "number": newest + 1.0, "state": state}, "", true, true)
	var temporary := _folder.path_join("ponto.tmp")
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		return false
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text.sha256_text() + "\n" + text)
	file.close()
	if _read(temporary).is_empty():
		return false
	if DirAccess.rename_absolute(temporary, path_of(target)) != OK:
		return false
	if alone:
		for slot in SLOTS:
			if slot != target and FileAccess.file_exists(path_of(slot)):
				DirAccess.remove_absolute(path_of(slot))
	return true


## Conteúdo do arquivo; vazio se ele não existir ou não for válido.
func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	# Lê bytes: um arquivo estragado pode nem ser texto.
	var bytes := FileAccess.get_file_as_bytes(path)
	var end := bytes.find(10)
	if end != 64:
		return {}
	var body := bytes.slice(end + 1)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if body.is_empty() or context.update(body) != OK:
		return {}
	if context.finish().hex_encode() != bytes.slice(0, end).get_string_from_ascii():
		return {}
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	var content: Dictionary = json.data
	if content.get("format") != float(FORMAT) or not content.get("number") is float:
		return {}
	if not content.get("state") is Dictionary or not _validator.call(content.state):
		return {}
	return content
