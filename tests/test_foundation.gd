extends SceneTree
## Verifica a fundação do projeto.
## Uso: godot --headless --path . --script res://tests/test_foundation.gd

var _failures := 0


func _initialize() -> void:
	_test_main_scene()
	_test_translations()
	print("Resultado: %s" % ("APROVADO" if _failures == 0 else "%d falha(s)" % _failures))
	quit(0 if _failures == 0 else 1)


func _test_main_scene() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed := load(path) as PackedScene
	_check(packed != null, "a cena principal carrega")
	if packed == null:
		return
	var scene := packed.instantiate()
	_check(scene.has_node("Player"), "a cena principal tem o personagem")
	_check(scene.has_node("Hud"), "a cena principal tem a interface")
	_check(scene.has_node("FirstArea/Terrain/Ground/Collision"), "o chão tem colisão")
	scene.free()


func _test_translations() -> void:
	var portuguese := load("res://translations/ui.pt_BR.translation") as Translation
	var english := load("res://translations/ui.en.translation") as Translation
	_check(portuguese != null and english != null, "os dois idiomas foram importados")
	if portuguese == null or english == null:
		return
	# O inglês ainda não está ativo: qualquer outro idioma cai no português.
	TranslationServer.set_locale("en")
	var rows := _read_rows()
	var keys := rows.keys()
	var outdated: Array[String] = []
	for key: String in keys:
		if portuguese.get_message(key) != rows[key][0] or english.get_message(key) != rows[key][1]:
			outdated.append(key)
	_check(outdated.is_empty(), "as traduções importadas estão iguais ao CSV %s" % ("" if outdated.is_empty() else "(importe de novo: %s)" % ", ".join(outdated)))
	_check(keys.size() > 0, "há textos para traduzir")
	for key in keys:
		var expected := portuguese.get_message(key)
		_check(expected != "", "%s existe em português" % key)
		_check(english.get_message(key) != "", "%s existe em inglês" % key)
		_check(TranslationServer.translate(key) == expected, "%s usa o português como padrão" % key)
	# Simula a ativação futura do inglês, sem mudar cenas nem scripts.
	TranslationServer.add_translation(english)
	_check(TranslationServer.translate(keys[0]) == english.get_message(keys[0]), "o inglês pode ser ativado")


## Lê o CSV, sem o cabeçalho: cada chave leva aos textos em português e inglês.
func _read_rows() -> Dictionary[String, PackedStringArray]:
	var rows: Dictionary[String, PackedStringArray] = {}
	var file := FileAccess.open("res://translations/ui.csv", FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line[0] != "":
			rows[line[0]] = PackedStringArray([line[1].c_unescape(), line[2].c_unescape()])
	return rows


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
