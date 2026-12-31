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
godot --headless --fixed-fps 60 --path . --script res://tests/test_player.gd   # movimento e câmera
godot --headless --fixed-fps 60 --path . --script res://tests/test_posture.gd  # agachar e rastejar
godot --headless --fixed-fps 60 --path . --script res://tests/test_pickup.gd   # coleta de itens
godot --headless --fixed-fps 60 --path . --script res://tests/test_place.gd    # primeira área
```

O `--fixed-fps 60` acelera a simulação: o teste joga mais de um minuto em poucos segundos.

## Recursos gerados por script

O personagem e os sons provisórios são gerados, sem material de terceiros:

```bash
blender --background --python tools/build_provisional_human.py
python3 tools/build_provisional_sounds.py   # requer numpy
python3 tools/build_environment_textures.py # requer numpy e Pillow
blender --background --python tools/build_provisional_environment.py
blender --background --python tools/build_forest_models.py
godot --headless --path . --script res://tools/build_terrain.gd
godot --headless --path . --script res://tools/build_forest.gd   # depois do terreno e dos modelos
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

Fase 6B, em 30/12/2026: Forward+, GTX 1050 Ti, V-Sync desligado, com 1.066 árvores, 20.800 plantas baixas, sombras e colisão. Cada ponto foi medido por 3 segundos.

| Ponto | 1280 × 720: média / 1% mais lento | 1920 × 1080: média / 1% mais lento |
|---|---|---|
| Igarapé | 68 / 63 FPS | 61 / 58 FPS |
| Mata alta | 64 / 59 FPS | 57 / 53 FPS |
| Açaizal | 65 / 58 FPS | 58 / 51 FPS |
| Abrigo | 83 / 75 FPS | 73 / 67 FPS |
| Mirante | 66 / 62 FPS | 57 / 54 FPS |
| Correndo pela trilha (6 s) | 70 / 63 FPS | 63 / 57 FPS |

## Problemas conhecidos

### O renderizador Compatibility usa a placa Intel

Forward+ e Mobile escolhem a GTX sozinhos. Para usar o Compatibility na GTX:

```bash
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia godot --path . --rendering-method gl_compatibility
```

A linha `Using Device`, no início da execução, mostra a placa em uso.

### Wayland

O Godot abriu em modo X11 e funcionou bem. O modo Wayland nativo não foi testado. Há relatos de [redimensionamento lento](https://github.com/godotengine/godot/issues/126359) e [travamentos](https://github.com/godotengine/godot/issues/126598) em outras máquinas. Para forçar o X11, use `--display-driver x11`.
