extends SceneTree
## Verifica a fundação do projeto.
## Uso: godot --headless --path . --script res://tests/test_foundation.gd

const KEYS: Array[String] = ["UI_FOUNDATION_STATUS", "UI_DEVELOPED_BY"]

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
	_check(scene.has_node("Camera"), "a cena principal tem câmera")
	_check(scene.has_node("Ground/Collision"), "o chão tem colisão")
	scene.free()


func _test_translations() -> void:
	var portuguese := load("res://translations/ui.pt_BR.translation") as Translation
	var english := load("res://translations/ui.en.translation") as Translation
	_check(portuguese != null and english != null, "os dois idiomas foram importados")
	if portuguese == null or english == null:
		return
	# O inglês ainda não está ativo: qualquer outro idioma cai no português.
	TranslationServer.set_locale("en")
	for key in KEYS:
		var expected := portuguese.get_message(key)
		_check(expected != "", "%s existe em português" % key)
		_check(english.get_message(key) != "", "%s existe em inglês" % key)
		_check(TranslationServer.translate(key) == expected, "%s usa o português como padrão" % key)
	# Simula a ativação futura do inglês, sem mudar cenas nem scripts.
	TranslationServer.add_translation(english)
	_check(TranslationServer.translate(KEYS[0]) == english.get_message(KEYS[0]), "o inglês pode ser ativado")


func _check(condition: bool, description: String) -> void:
	print("%s %s" % ["[ok]" if condition else "[FALHA]", description])
	if not condition:
		_failures += 1
