# Hold Out: instruções para o Claude Code

Jogo 3D de sobrevivência em Godot 4.8 e GDScript. O desenvolvedor é Eduardo Wenzel Brião, que quer **aprender Godot** durante o projeto, não apenas receber código.

## Antes de começar

1. Veja a fase atual em [docs/ROADMAP.md](docs/ROADMAP.md). Execute só a fase autorizada.
2. Leia o documento do assunto. O índice está no [README.md](README.md).
3. Respeite [docs/DECISIONS.md](docs/DECISIONS.md). Itens marcados como proposta ainda não estão aprovados.

## Exige autorização do Eduardo

- Commit, push ou deploy.
- Mudar a configuração do Git.
- Instalar pacotes, usar sudo ou alterar o sistema.
- Remover arquivos.
- Mudar uma decisão aprovada ou avançar de fase.

## Forma de trabalho

- Trabalhe em passos pequenos e valide cada um.
- Examine os arquivos antes de alterá-los e não crie duplicados.
- Diante de uma dúvida de arquitetura relevante, apresente alternativas antes de decidir.
- Prefira recursos nativos do Godot e código simples.
- Nunca afirme que algo foi testado sem ter executado. Relate falhas com a saída.
- Responda e documente em português brasileiro, com acentuação correta.

## Ao implementar um sistema

Explique a finalidade, os nós principais, os scripts, os Signals, como as cenas se comunicam e como testar. Registre as decisões importantes em `docs/DECISIONS.md`.

## Regras do código

- Textos visíveis ao jogador usam chaves de tradução. Veja [docs/LOCALIZATION.md](docs/LOCALIZATION.md).
- Valores de ajuste ficam em `Resource`, não no meio do código.
- Chamadas descem para os filhos e Signals sobem para o pai.
- Não crie um GameManager central nem Autoloads antecipados.
- Código em inglês, com tipos; comentários em português.
- Crie pastas só com o primeiro arquivo.

## Comandos

```bash
godot --headless --path . --import                                  # importar
godot --path .                                                      # executar
# testes
godot --headless --path . --script res://tests/test_foundation.gd
godot --headless --path . --script res://tests/test_stamina.gd
godot --headless --path . --script res://tests/test_objectives.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_player.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_posture.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_pickup.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_place.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_health.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_fauna.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_needs.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_save.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_weather.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_inventory.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_condition.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_opening.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_camp.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_objective_events.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_second_mission.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_crossing.gd
```

Rode a importação e os testes depois de mudar cenas, scripts ou traduções. Meça desempenho com um teste por vez, porque execuções simultâneas disputam a GPU.

## Fim de fase

Atualize o `CHANGELOG.md`, o `docs/ROADMAP.md` e os documentos afetados. Depois, apresente um relatório com:

1. fase executada;
2. objetivo;
3. arquivos examinados;
4. arquivos criados;
5. arquivos modificados;
6. comandos executados;
7. testes realizados;
8. resultados;
9. problemas encontrados;
10. decisões técnicas;
11. pendências;
12. próxima fase recomendada.

Informe se houve alteração no sistema operacional e aguarde autorização para continuar.
