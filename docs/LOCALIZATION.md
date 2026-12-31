# Localização

O português brasileiro é o idioma inicial. O inglês está preparado, mas desativado.

## Regra

Nenhum texto visível ao jogador fica escrito em cenas ou scripts. Usa-se uma **chave**, e o Godot a troca pela tradução. A exceção é o nome HOLD OUT, que não é traduzido.

## Como funciona

1. Os textos ficam em `translations/ui.csv`, com uma coluna por idioma:

   ```csv
   keys,pt_BR,en
   UI_DEVELOPED_BY,Desenvolvido por Eduardo Wenzel Brião,Developed by Eduardo Wenzel Brião
   ```

2. Ao importar, o Godot gera um arquivo `.translation` por idioma. Esses arquivos vão para o Git, ao contrário do que a [documentação do Godot](https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html) recomenda. O motivo está em [T5](DECISIONS.md#t5-traduções-em-csv-com-os-arquivos-compilados-no-git).
3. O `project.godot` registra só o português e o define como idioma padrão. Por isso, o jogo aparece em português em qualquer sistema.

Nós de interface, como `Label`, traduzem a chave sozinhos. Em scripts, use `tr("CHAVE")`.

## Adicionar um texto

1. Crie uma linha no CSV, com o texto nos dois idiomas. Se o texto tiver vírgula, coloque-o entre aspas.
2. Abra o editor ou rode `godot --headless --path . --import`.
3. Use a chave na cena ou no script.
4. Inclua no mesmo commit o CSV e os dois arquivos `.translation`. O `test_foundation.gd` acusa se eles estiverem diferentes.

## Nomes das chaves

Formato: `CATEGORIA_ASSUNTO_DETALHE`, em inglês e maiúsculas.

| Prefixo | Uso | Exemplo |
|---|---|---|
| `UI_` | Interface geral | `UI_DEVELOPED_BY` |
| `HUD_` | Indicadores durante o jogo | `HUD_STAMINA` |
| `MENU_` | Menus | `MENU_NEW_GAME` |
| `ITEM_` | Itens | `ITEM_CLOTH_DESCRIPTION` |
| `ANIMAL_` | Animais | `ANIMAL_JAGUAR_DESCRIPTION` |
| `PLANT_` | Plantas | `PLANT_ACAI_DESCRIPTION` |
| `WARNING_` | Comando que não pôde ser feito | `WARNING_TOO_TIRED_TO_JUMP` |
| `NOTICE_` | Algo que aconteceu ou que o corpo sente | `NOTICE_THIRST_LOW` |
| `PROMPT_` | Comando disponível | `PROMPT_DRINK` |
| `BAG_`, `PLACE_` | Tela da bolsa e lugares para revistar | `BAG_DROP` |
| `PROLOGUE_` | Texto da abertura | `PROLOGUE_ARTHUR` |
| `BUTTON_` | Nome dos botões | `BUTTON_INTERACT_KEYBOARD` |
| `DEATH_`, `CAUSE_` | Tela de morte | `CAUSE_THIRST` |
| `OBJECTIVE_` | Título de um objetivo; com `_DESCRIPTION`, o texto dele | `OBJECTIVE_FIND_SHELTER` |

Ainda não há textos `ANIMAL_` nem `PLANT_`.

## Frases com valores

Use marcadores com nome, porque a ordem das palavras muda entre idiomas:

```gdscript
tr("UI_ITEM_COUNT").format({"count": 3})
```

## Ativar o inglês

Em **Projeto > Configurações do Projeto > Localização**, adicione `ui.en.translation`. Cenas e scripts não mudam. A escolha de idioma pelo jogador ainda precisará de uma opção no menu.
