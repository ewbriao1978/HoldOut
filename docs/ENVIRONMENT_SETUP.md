# Ambiente de desenvolvimento

## Máquina de referência

| Item | Valor |
|---|---|
| Computador | Dell G7 7588 |
| Processador | Intel Core i7-8750H |
| Memória | 16 GB |
| Placa de vídeo | GTX 1050 Ti Mobile, 4 GB (e Intel UHD 630 integrada) |
| Sistema | Ubuntu 26.04.1 LTS, kernel 7.0, GNOME em Wayland |
| Driver NVIDIA | 580.196.07 |

## Ferramentas

| Ferramenta | Versão | Origem |
|---|---|---|
| Godot | 4.8 estável, edição padrão | Zip oficial |
| Blender | 5.0.1 | apt |
| Git | 2.53.0 | apt |

## Instalar o Godot

O Godot fica na pasta do usuário e não usa sudo:

```bash
mkdir -p ~/.local/opt/godot/4.8 ~/.local/bin
cd ~/.local/opt/godot/4.8
curl -fLO https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
curl -fLO https://github.com/godotengine/godot/releases/download/4.8-stable/SHA512-SUMS.txt
grep ' Godot_v4.8-stable_linux.x86_64.zip$' SHA512-SUMS.txt | sha512sum -c -
unzip Godot_v4.8-stable_linux.x86_64.zip
touch ._sc_
ln -s "$PWD/Godot_v4.8-stable_linux.x86_64" ~/.local/bin/godot
godot --version
```

- Só continue se a conferência do `sha512sum` mostrar `OK` ou `SUCESSO`.
- O arquivo `._sc_` ativa o modo autocontido: as configurações do editor ficam em `editor_data/`, na mesma pasta.
- Nesta máquina há também um atalho no menu, em `~/.local/share/applications/godot-4.8.desktop`.

## Comandos do projeto

Na pasta do projeto:

| Objetivo | Comando |
|---|---|
| Abrir o editor | `godot -e --path .` |
| Executar o jogo | `godot --path .` |
| Importar sem janela | `godot --headless --path . --import` |
| Ver o FPS no terminal | `godot --path . --print-fps` |

No editor, F5 executa o projeto e F8 encerra.

## Testes

```bash
godot --headless --path . --script res://tests/test_foundation.gd   # cena e textos
godot --headless --path . --script res://tests/test_stamina.gd      # regras da stamina
godot --headless --path . --script res://tests/test_objectives.gd   # regras dos objetivos
godot --headless --fixed-fps 60 --path . --script res://tests/test_objective_events.gd   # objetivos no jogo
godot --headless --fixed-fps 60 --path . --script res://tests/test_second_mission.gd   # segunda missão
godot --headless --fixed-fps 60 --path . --script res://tests/test_crossing.gd         # túnel e troca de região
godot --headless --fixed-fps 60 --path . --script res://tests/test_player.gd   # movimento e câmera
godot --headless --fixed-fps 60 --path . --script res://tests/test_posture.gd  # agachar e rastejar
godot --headless --fixed-fps 60 --path . --script res://tests/test_pickup.gd   # coleta de itens
godot --headless --fixed-fps 60 --path . --script res://tests/test_place.gd    # primeira área
godot --headless --fixed-fps 60 --path . --script res://tests/test_health.gd   # vida, veneno e morte
godot --headless --fixed-fps 60 --path . --script res://tests/test_fauna.gd    # bichos
godot --headless --fixed-fps 60 --path . --script res://tests/test_needs.gd    # sede e fome
godot --headless --fixed-fps 60 --path . --script res://tests/test_save.gd     # salvamento
godot --headless --fixed-fps 60 --path . --script res://tests/test_weather.gd  # hora, luz e chuva
godot --headless --fixed-fps 60 --path . --script res://tests/test_inventory.gd  # bolsa, garrafa e mala
godot --headless --fixed-fps 60 --path . --script res://tests/test_condition.gd  # dor, frio, cansaço e simulação de dias
godot --headless --fixed-fps 60 --path . --script res://tests/test_opening.gd  # prólogo e despertar
godot --headless --fixed-fps 60 --path . --script res://tests/test_camp.gd  # fogo, cama e uma noite inteira
```

O `--fixed-fps 60` acelera a simulação: o teste joga mais de um minuto em poucos segundos.

## Recursos gerados por script

O personagem e os sons provisórios são gerados, sem material de terceiros:

```bash
blender --background --python tools/build_provisional_human.py  # cerca de 2 minutos
blender --background --python tools/build_fauna_models.py
python3 tools/build_fauna_textures.py       # requer numpy e Pillow
python3 tools/build_fauna_sounds.py         # requer numpy
python3 tools/build_weather_sounds.py       # requer numpy
python3 tools/build_provisional_sounds.py   # requer numpy
python3 tools/build_environment_textures.py # requer numpy e Pillow
python3 tools/build_stars.py                # requer numpy e Pillow
blender --background --python tools/build_provisional_environment.py
blender --background --python tools/build_forest_models.py
blender --background --python tools/build_crash_models.py
blender --background --python tools/build_camp_models.py
python3 tools/build_camp_sounds.py  # requer numpy
python3 tools/build_spot_textures.py  # cortes de facão; requer numpy e Pillow
python3 tools/build_plane_texture.py  # avião de busca; requer numpy e Pillow
godot --headless --path . --script res://tools/build_terrain.gd
godot --headless --path . --script res://tools/build_forest.gd   # depois do terreno e dos modelos
godot --headless --path . --script res://tools/build_vines.gd    # depois da floresta ou de mudar os cortes
godot --headless --path . --script res://tools/build_second_area.gd    # região 2 provisória
godot --headless --path . --script res://tools/build_stream.gd   # depois do terreno
```

Mude o script e gere de novo, em vez de editar o arquivo `.glb`.

## Desempenho medido

Fase 2, em 30/12/2026: 1280 × 720, notebook na tomada, perfil de energia equilibrado, V-Sync desligado. A cena sintética tinha 900 árvores muito simples, 24 mil arbustos, sombras e neblina.

| Renderizador | GPU | FPS médio | FPS do 1% mais lento |
|---|---|---|---|
| Compatibility | GTX 1050 Ti | 266 | 240 |
| Mobile | GTX 1050 Ti | 190 | 166 |
| Forward+ | GTX 1050 Ti | 156 | 150 |
| Forward+ com neblina volumétrica e SSAO | GTX 1050 Ti | 132 | 120 |
| Compatibility | Intel UHD 630 | 41 | 39 |

São medições únicas de 10 segundos, com até 133 MB de memória de vídeo. **Não representam a floresta final.**

### Floresta de estudo

Planejamento da Fase 6, em 30/12/2026: 1280 × 720, Forward+, V-Sync desligado, 5 segundos por ponto. Foram 150 × 150 m com 570 árvores e 14 mil plantas baixas, usando os modelos atuais.

| Versão | Clareira: média / 1% mais lento | Dentro da mata: média / 1% mais lento |
|---|---|---|
| Árvores atuais, sem simplificação | 53 / 48 FPS | 42 / 40 FPS |
| Árvores atuais, simplificadas à distância | 82 / 74 FPS | 64 / 60 FPS |
| Árvores 1,9 vez maiores, simplificadas | 55 / 51 FPS | 43 / 41 FPS |

A memória de vídeo ficou em 161 MB. O teste foi em chão plano, sem água, sem colisão nos troncos e sem vento, então a cena final será mais pesada.

A simplificação vale para o bloco inteiro de plantas. Blocos grandes com alcance curto apagam plantas próximas: use blocos de até 10 m na vegetação baixa e some meia diagonal ao alcance.

### Floresta da primeira área

```bash
godot --path . --resolution 1280x720 --script res://tools/benchmark.gd -- 3   # 3 rodadas
godot --path . --fullscreen --script res://tools/benchmark.gd                 # 1 rodada, na resolução da tela
godot --path . --resolution 1280x720 --script res://tools/benchmark.gd -- 1 noite chuva   # outra hora e tempo
```

**Método:** seis pontos fixos (cinco até a Fase 6C) por 10 s cada e uma corrida de 8 s, com V-Sync desligado e o notebook na tomada. O "1% mais lento" é o percentil 99 do tempo de quadro, convertido em FPS. A meta é 35 FPS em todos os pontos, em 1280 × 720. O comando devolve código 1 se algum ficar abaixo. Rode sozinho, sem testes nem outros programas pesados.

Fase 6B, em 30/12/2026: Forward+, GTX 1050 Ti, com 1.066 árvores, 20.800 plantas baixas, sombras e colisão.

| Ponto | 1280 × 720, 3 rodadas: média / pior 1% mais lento | 1600 × 900, 1 rodada: média / 1% mais lento |
|---|---|---|
| Igarapé | 68 / 60 FPS | 57 / 53 FPS |
| Mata alta | 63 / 58 FPS | 53 / 50 FPS |
| Açaizal | 64 / 56 FPS | 53 / 48 FPS |
| Abrigo | 81 / 70 FPS | 68 / 63 FPS |
| Mirante | 66 / 59 FPS | 53 / 49 FPS |
| Correndo pela mata | 70 / 60 FPS | 58 / 52 FPS |

Na Fase 6C, com a água, uma rodada em 1280 × 720 deu de 54 FPS (açaizal) a 70 FPS (abrigo) no 1% mais lento. Olhando para o igarapé: 65 / 59 FPS.

Na Fase 6D, com a clareira, 1.624 árvores e 32.100 plantas baixas, uma rodada em 1280 × 720:

| Ponto | Média / 1% mais lento |
|---|---|
| Igarapé | 54 / 50 FPS |
| Mata alta | 53 / 48 FPS |
| Açaizal | 54 / 48 FPS |
| Abrigo | 71 / 63 FPS |
| Mirante | 53 / 48 FPS |
| Clareira | 77 / 69 FPS |
| Correndo pela mata | 58 / 50 FPS |

Na Fase 7, com os bichos e o rosto novo (72 mil triângulos no personagem), uma rodada em 1280 × 720, na mesma ordem: 52 / 44, 52 / 47, 52 / 44, 70 / 61, 52 / 46, 77 / 66 e 57 / 49 FPS.

A tela cheia não foi medida de novo com esta densidade.

A tela usada estava em 1600 × 900. Full HD ainda não foi medido: uma janela maior que a tela é reduzida pelo sistema, sem aviso.

## Problemas conhecidos

### O renderizador Compatibility usa a placa Intel

Forward+ e Mobile escolhem a GTX sozinhos. Para usar o Compatibility na GTX:

```bash
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia godot --path . --rendering-method gl_compatibility
```

A linha `Using Device`, no início da execução, mostra a placa em uso.

### Wayland

O Godot abriu em modo X11 e funcionou bem. O modo Wayland nativo não foi testado. Há relatos de [redimensionamento lento](https://github.com/godotengine/godot/issues/126359) e [travamentos](https://github.com/godotengine/godot/issues/126598) em outras máquinas. Para forçar o X11, use `--display-driver x11`.
