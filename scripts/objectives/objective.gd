class_name Objective
extends Resource
## A definição permanente de um objetivo. Cada um é um arquivo .tres com o
## nome do id.
##
## Só descreve: não sabe se está ativo ou concluído. Isso depende da partida e
## será calculado a partir dos fatos.

enum Category { MAIN, SIDE }

const FIRST_CHAPTER := 1
const LAST_CHAPTER := 5

## Identificador interno, em inglês. Não muda, mesmo que o roteiro mude de ordem.
@export var id: StringName
@export_range(1, 5) var chapter := FIRST_CHAPTER
@export var category := Category.MAIN
## Entre objetivos do mesmo momento, o de número menor aparece primeiro.
@export var priority := 0
## Onde ele se cumpre. Em outra região, deixa de ser mostrado.
@export var region := &"first_area"

@export_group("Textos")
@export var title_key: String
@export var description_key: String

@export_group("Condições")
## Objetivos que precisam estar concluídos antes deste.
@export var after: Array[StringName] = []
## Fatos que o liberam, além dos objetivos em "after".
@export var unlock_facts: Array[StringName] = []
## Fatos que o concluem. São precisos todos.
@export var goal_facts: Array[StringName] = []
## Liberado, já começa. Falso: fica disponível até o jogador iniciá-lo.
@export var starts_alone := true


## O que está errado nesta definição, para testes e ferramentas; vazio se nada.
## As ligações entre objetivos dependem do conjunto: veja test_objectives.gd.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id.is_empty():
		found.append("sem id")
	elif resource_path and String(id) != resource_path.get_file().get_basename():
		found.append("id diferente do nome do arquivo")
	if chapter < FIRST_CHAPTER or chapter > LAST_CHAPTER:
		found.append("capítulo fora de 1 a 5")
	if category not in Category.values():
		found.append("categoria inválida")
	if title_key.is_empty() or description_key.is_empty():
		found.append("sem chave de texto")
	if goal_facts.is_empty():
		found.append("sem fato de conclusão")
	if after.has(&"") or unlock_facts.has(&"") or goal_facts.has(&""):
		found.append("nome vazio em uma condição")
	return found
