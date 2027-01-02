# Arquitetura

## Estado atual

```text
Main                          scenes/main/main.tscn, herda de level.tscn
├── WorldEnvironment, Sun
├── FirstArea                 scenes/world/first_area.tscn
│   ├── Terrain               assets/terrain/terrain.scn, gerado por script
│   │   ├── Ground            colisão: HeightMapShape3D
│   │   ├── Chunk_0_0 ...     malha visível, em 25 blocos de 40 m (200 × 200 m)
│   │   └── Boulders          rochas, cada uma com sua colisão
│   ├── Stream                assets/water/stream.scn, gerado por script
│   │   ├── Water0 ...        superfície do igarapé, em pedaços de 24 m
│   │   ├── Surface           a mesma superfície, só para consultas de física
│   │   └── Pebbles0 ...      seixos do leito, em MultiMesh
│   ├── River                 superfície provisória do rio
│   ├── Forest                assets/forest/forest.scn, gerado por script
│   ├── Vines                 assets/forest/vines.scn, cipós gerados sobre as árvores
│   │   ├── TallAWood ...     MultiMesh em blocos: perto, longe e plantas
│   │   └── Trunks_0_0 ...    colisão dos troncos, em blocos de 25 m
│   ├── CrashSite             scenes/world/crash_site.tscn, editável à mão
│   │   ├── Cabin, Tail ...   destroços, troncos partidos e objetos
│   │   ├── Suitcase, Radio   têm um filho Stash (stash.gd): o que se revista
│   │   ├── Scorch            Decal: chão queimado e brasas
│   │   ├── Smoke             GPUParticles3D
│   │   └── RockShelter       abrigo de pedra
│   ├── Fauna                 scenes/world/fauna.tscn, editável à mão
│   │   ├── Lancehead1 ...    bichos, cada um com sua cena em scenes/fauna/
│   │   └── Snag1 ...         árvores mortas, com poleiros (Perch1 ...)
│   ├── OpenGround            Area3D no grupo open_ground: lugares com sol forte
│   ├── SavePoints            Area3D no grupo save_point: lugares que salvam; no grupo discovery, que se descobrem
│   └── Items                 item_area.gd: lembra o que foi pego e o que foi largado
├── Crevice                   scenes/world/crevice.tscn, passage.gd: o túnel entre as regiões
│   ├── Barrier               parede invisível que para quem está sem fogo
│   ├── DarkPassage           dark_place.gd: avisa que ele entrou com a tocha
│   └── PassageEnd            Area3D antes do degrau: avisa e salva
├── Regions                   regions.gd: carrega, troca e adormece as regiões
├── (SecondArea)              scenes/world/second_area.tscn, posta por Regions durante o jogo
├── Player                    scenes/player/player.tscn
├── Respawn                   respawn.gd: espera após a morte e pede a volta
├── DayCycle                  day_cycle.gd: hora e dia
├── Weather                   weather.gd: sorteio da chuva, nuvens e umidade
├── Atmosphere                atmosphere.gd: luz, céu, névoa e variáveis dos shaders
├── Rain                      scenes/world/rain.tscn: gotas, respingos e sons
├── Exposure                  exposure.gd: diz ao corpo se há chuva, teto, noite ou sol
├── Wildlife                  wildlife.gd: conta aos bichos se chove e se é noite
├── Opening                   opening.gd: prólogo e despertar de um jogo novo
├── Camp                      camp.gd: fogueiras e camas construídas
├── Sleep                     sleep.gd: a noite passa, simulada de segundo em segundo
├── ObjectiveManager          objective_manager.gd: fatos e estado dos objetivos
├── SaveGame                  save_game.gd: junta, grava e devolve o estado
├── StartPanel                start_panel.gd: continuar ou novo jogo, provisório
├── Hud                       scenes/ui/hud.tscn
├── BagPanel                  bag_panel.gd: a faixa de itens e a ficha
└── Interface                 título e controles, provisórios

Player (CharacterBody3D)      player.gd: movimento, pulo, degraus e rastejo
├── Collision                 cápsula de 1,76 m (o modelo tem 1,73 m)
├── HeadCollision             esfera da cabeça, ativa só ao rastejar
├── Stamina (Node)            stamina.gd: fôlego e suas regras
├── Posture (Node)            posture.gd: postura, colisor e espaço livre
├── Interactor (Node)         interactor.gd: escolha do item e coleta
├── Wading (Node)             wading.gd: profundidade da água nos pés
├── Health (Node)             health.gd: vida, veneno e morte
├── Thirst, Hunger (Node)     need.gd: o mesmo script, com valores diferentes
├── Drinking (Node)           drinking.gd: acha a água à frente e conduz os goles
├── Inventory (Node)          inventory.gd: o que ele carrega
├── Condition (Node)          condition.gd: dor, umidade, temperatura, cansaço e reserva
├── HandUse (Node)            hand_use.gd: comer, beber da garrafa, aparar a chuva, curativo e largar
├── Body (Node3D)             player_body.gd: giro, animações e sons
│   ├── Model                 modelo provisório, com esqueleto
│   ├── ContactShadow         contact_shadow.gd: sombra leve no chão (Decal)
│   ├── Wounds                wounds.gd: marcas de sangue na textura
│   ├── Signs                 body_signs.gd: mancar, tremer, roupa molhada e sons
│   ├── Breath                respiração ofegante
│   └── DeniedSound           esforço do pulo negado
└── CameraRig (Node3D)        camera_rig.gd: segue o jogador
    └── Pitch
        └── Arm (SpringArm3D) encurta perto de obstáculos
            └── Camera
```

### Cenas herdadas

`scenes/main/level.tscn` tem o que todo lugar precisa: céu, sol, jogador e interface. Duas cenas herdam dela e acrescentam só o mundo:

- `main.tscn`, o jogo, com a primeira área;
- `scenes/world/test_level.tscn`, com chão plano e a área de teste, usada pelos testes.

Uma mudança em `level.tscn` vale para as duas. No editor, crie outra com **Cena > Nova cena herdada**.

### Terreno

`tools/build_terrain.gd` calcula a altura de cada metro do mapa e grava `terrain.scn`. A mesma tabela de alturas gera a malha visível e a colisão, por isso os pés tocam o chão que se vê. A cor de cada vértice diz ao shader `ground.gdshader` quanto usar de terra, pedra e umidade.

O terreno tem 200 × 200 m, em 5 × 5 blocos de 40 m. A área jogável é a parte central, de 150 × 150 m. Os 25 m de cada lado são cenário, para o jogador nunca ver o fim do mapa.

Para mudar o relevo:

1. Altere as constantes do script, como `STREAM`, `TRAIL` e `LOOKOUT`.
2. Gere de novo com `godot --headless --path . --script res://tools/build_terrain.gd`.
3. Rode `test_place.gd`. Ele acusa objetos fora do chão, caminhos interrompidos e saídas no limite, inclusive pulando de uma rocha para outra.

Não edite `terrain.scn` à mão: a próxima geração apaga a mudança. Os itens ficam em `first_area.tscn`, que os geradores não tocam. Depois de mudar o relevo, gere a floresta de novo.

### Floresta

`tools/build_forest.gd` lê as alturas do terreno, sorteia pontos e pergunta a uma regra se aquela planta vingaria ali. As regras são funções curtas, como `_acai_chance`, que usam a distância até a água e a trilha, a inclinação e as áreas abertas. A semente é fixa: o resultado é sempre o mesmo.

- **`MultiMesh`** desenha muitas cópias de uma malha em uma só chamada. As cópias são agrupadas em blocos, para o Godot descartar os que não aparecem.
- **Perto e longe:** cada árvore existe em duas versões. Entre 36 e 44 m, os shaders `foliage.gdshader` e `trunk.gdshader` apagam uma e acendem a outra em pontos alternados. As plantas baixas encolhem até sumir.
- **Folhagem vazada:** `camera_rig.gd` envia a posição do personagem para `player_focus`, uma variável global dos shaders (**Project Settings > Shader Globals**). O shader esburaca só as folhas que ficariam na frente dele.
- **Colisão:** peças convexas criadas no Blender com o sufixo `-convcolonly`. Só troncos têm colisão; folhas, cipós e plantas baixas, não.

Para mudar a mata:

1. Altere quantidades, tamanhos ou regras em `build_forest.gd`. Para mudar um modelo, altere e rode antes `build_forest_models.py` e a importação.
2. Gere de novo com `godot --headless --path . --script res://tools/build_forest.gd`. Depois rode `build_vines.gd`, porque os cipós se apoiam nas árvores.
3. Rode `test_place.gd`.

As distâncias de troca aparecem em dois lugares, que precisam combinar: as constantes `NEAR_END` e `FAR_START` do script e os materiais `*_near` e `*_far`.

### Água

`tools/build_stream.gd` cria uma fita que segue o mesmo curso usado para escavar o leito e passa por baixo das margens. A beira da água é onde o chão corta a fita, por isso não há vãos. Cada vértice leva a própria profundidade.

- **Aparência:** `water.gdshader` soma o leito, visto através da água, e um reflexo inventado das copas com frestas de céu. A correnteza é o deslocamento das ondas ao longo do curso.
- **Física:** ninguém colide com a água. `Wading` lança um raio de cima para baixo, na camada `water`, e mede a distância da superfície até os pés. `player.gd` pergunta a ele a velocidade permitida e se dá para rastejar.
- **Ondas nas pernas:** `player_body.gd` envia a força delas para `player_ripple`, variável global dos shaders.
- **Câmera:** o braço dela colide também com a camada `water`, para não mergulhar.

Para mudar a água, ajuste os parâmetros em `resources/materials/water.tres`. Para mudar a profundidade, altere `STREAM_DEPTH` em `build_terrain.gd`, e gere o igarapé e a floresta de novo. Outra água, como um lago, só precisa de um corpo na camada `water`.

### Clareira do acidente

`tools/build_crash_models.py` cria as peças no Blender. `crash_site.tscn` diz onde cada uma fica: abra a cena no editor e mova o que quiser. Não há scripts nem Signals; os objetos são cenário e ainda não podem ser pegos.

- **Materiais:** cada malha tem o nome do material que recebe na cena (`Paint`, `Metal`, `Leather`, `Cloth`, `Broken`, `Burnt`...). A cor vem do vértice; a textura dá o desgaste. Quase todos são `StandardMaterial3D` com projeção triplanar, que dispensa desenhar UVs.
- **Fogo:** `wreck_paint.gdshader` tem o parâmetro por instância `burn`: centro e alcance, em metros. Só a cabine o usa. No chão, um `Decal` escurece terreno e plantas; a cabine fica na camada visual 3 para não recebê-lo.
- **Troncos partidos:** `fracture()` rasga a borda da casca, cria o miolo de fibras e solta lascas e tiras de casca. Serve a qualquer tronco.
- **Trajeto do avião:** `CRASH`, em `build_terrain.gd`, abre o sulco no chão e o corredor sem árvores na floresta.

Se mudar o terreno, confira a clareira: `test_place.gd` acusa destroços no ar, visão bloqueada a partir do mirante e abrigo inacessível.

### Bichos

`scenes/world/fauna.tscn` diz onde cada um vive: abra no editor e mova o que quiser. Os modelos saem de `tools/build_fauna_models.py`; as texturas e os sons, de `build_fauna_textures.py` e `build_fauna_sounds.py`.

- **`animal.gd`** é a base. Quatro vezes por segundo, ela mede a distância até o personagem, achado pelo grupo `player`; longe dele, o bicho não processa nada. A base também acha o chão e desvia de troncos e água.
- **Cada espécie** herda dela e tem seus estados em um `enum`: `lancehead.gd`, `goliath.gd`, `capuchin.gd` e `macaw.gd`. `caninana.gd` herda da jararaca e só troca a reação: foge em vez de armar o bote. As distâncias e velocidades ficam em `resources/fauna/*.tres`.
- **O movimento é calculado**, sem animações gravadas. O corpo da cobra segue o caminho da cabeça; as patas da aranha e do macaco ficam plantadas e dão passos; a arara voa por uma curva que evita troncos. `bone_pose.gd` põe os ossos no lugar.
- **De longe, menos trabalho:** além de 10 m, `_pose_time()` refaz os ossos a cada 2 instantes de física; além de 18 m, a cada 3.
- **Insetos** são bandos: um `insect_swarm.gd` desenha todos com um `MultiMesh`, e o `insect.gdshader` bate as asas. Um bando novo é só um `InsectConfig` com outra malha ou outras cores.
- **Bichos não colidem.** Nada empurra o personagem nem prende a câmera.

Para uma espécie nova: um modelo, um script que herda de `Animal`, um `AnimalConfig` e uma cena em `scenes/fauna/`. `test_fauna.gd` confere o lugar de todos.

### O caminho de uma picada

1. O personagem entra na distância de alerta. A jararaca passa a `WARNING`, vibra a cauda e emite `warned`.
2. Se ele continua perto depois do tempo mínimo de aviso, ela dá o bote e emite `attacked`.
3. Se o bote alcança, ela chama `health.take(ataque, lugar)`. O `Attack` é um `Resource` com dano, veneno e chaves de texto.
4. `Health` emite `hurt`. `Wounds` desenha a marca, `hud.gd` mostra o aviso e `player.gd` interrompe a coleta.
5. Sem vida, `Health` emite `died` com a causa. `hud.gd` a mostra, e `Respawn` pede a volta ao último ponto.

`Health` não conhece os bichos: uma queda poderá usar o mesmo caminho. Perdas lentas, como a sede e a fome, usam `health.drain()`.

### O caminho da sede

1. `Need` baixa o valor a cada instante e emite `changed`. Ao cruzar um limite, emite `level_changed`; `hud.gd` muda a cor da barra e mostra o aviso.
2. Perto da água, `Drinking` emite `available_changed`, e `hud.gd` mostra o comando. A água é achada por `Wading`, com raios.
3. O jogador aperta E. `Drinking` emite `started`; `player_body.gd` abaixa o corpo e leva a mão da água à boca com a cinemática inversa.
4. A cada gole, `Drinking` repõe a sede e emite `gulped`.
5. Vazia, `player.gd` chama `health.drain()` com a causa.

`Need` não conhece a vida nem a comida. Um novo indicador simples, como o cansaço, pode usar o mesmo script com outro `.tres`. Uma comida nova é um `ItemData` com `nutrition` ou `hydration`.

### O caminho de um ponto salvo

1. O personagem entra em um `Area3D` do grupo `save_point`. `SaveGame` ouve `body_entered` e espera ser seguro.
2. `SaveGame` pede o estado: `player.save_state()` e `regions.items().save_state()`, da região atual. Cada um devolve só o que é seu.
3. `SaveStore` grava em um arquivo à parte, relê para conferir e troca pelo mais antigo dos três.
4. `SaveGame` emite `saved` ou `failed`, e `hud.gd` avisa no canto.
5. Na morte, `Respawn` espera e chama `restore()`. O estado desce pelo caminho inverso, com `load_state()`.
6. O que Arthur descobriu é a exceção: na hora da morte, `SaveGame` o junta ao ponto guardado e regrava, sem mexer no resto. Antes do primeiro ponto, fica só na memória.

Pontos de versões anteriores continuam valendo: cada parte nova é opcional. Sem os objetivos, `guess_state()` deduz a mala revistada e a fogueira olhando o mundo.

Os arquivos ficam em `user://saves`; no Linux, `~/.local/share/godot/app_userdata/Hold Out/saves`.

**Para salvar em um lugar novo:** ponha um `Area3D` com forma, máscara 2 e o grupo `save_point`. Não precisa de script.
**Para guardar um sistema novo:** dê a ele `save_state()`, `load_state()` e uma conferência como `is_state()`, e inclua-o em `_capture()`, `restore()` e `_is_valid()` de `SaveGame`.

### O caminho da luz e da chuva

1. `DayCycle` soma o tempo; `Weather` conta quanto falta para o céu mudar. Nenhum dos dois conhece a luz.
2. A cada quadro, `Atmosphere` lê a hora e as nuvens e calcula a luz com os gradientes e curvas de `resources/weather/atmosphere.tres`. Abra o arquivo no Inspector: a posição 0,5 é o meio-dia.
3. Ela envia `daylight`, `wetness`, `rain` e `wind` aos shaders, como variáveis globais. O chão escurece, a água reflete menos e as folhas balançam mais.
4. `Rain` põe as gotas perto da câmera, procura com raios onde elas batem e ajusta os sons.
5. `rain_coming` e `night_changed` chegam a `hud.gd`, que mostra o aviso. `DayDial`, dentro do HUD, lê `DayCycle` e desenha o ponteiro entre o sol e a lua.

O céu muda em passos de 1 s, porque cada cor nova obriga o Godot a refazer a luz refletida dele. Os recursos do céu são copiados no começo; sem isso, a noite de uma partida passaria para a seguinte.

**Material novo sem luz própria** (`unshaded` ou só `EMISSION`): multiplique-o por `daylight` ou inclua-o em `unlit`, ou brilhará à noite.
**Teto novo:** ponha um `GPUParticlesCollisionBox3D` nele.

### O caminho de um pulo

1. O jogador aperta Espaço. `player.gd` confere se há chão e pede força a `Stamina`.
2. **Com força:** `Stamina` desconta o custo e emite `changed`. `Player` emite `jump_started`, o corpo agacha por 0,1 s, e só então sobe e emite `jumped`.
3. **Sem força:** `Player` emite `jump_denied`. Dois ouvintes reagem, sem se conhecer:
   - `player_body.gd` toca a animação e o som de esforço;
   - `hud.gd` pulsa a barra e mostra o texto.

### O caminho de uma mudança de postura

1. O jogador aperta C. `player.gd` pede a nova postura a `Posture`.
2. `Posture` testa se um colisor daquela altura cabe no lugar, com `intersect_shape`.
3. **Cabe:** ajusta o colisor e emite `changed`. `player_body.gd` troca a animação. A câmera e a velocidade consultam a postura atual.
4. **Não cabe:** emite `blocked`, e `hud.gd` mostra o aviso.

### O caminho de uma coleta

1. A cada instante, `Interactor` escolhe o melhor item e emite `target_changed`. `hud.gd` mostra o comando.
2. O jogador aperta E. `player.gd` chama `pick()` e passa a seguir a direção de aproximação.
3. Na distância certa, `Interactor` emite `reach_started`. `player_body.gd` toca a animação daquela altura e liga a cinemática inversa do braço.
4. Quando a mão fecha, `grabbed` prende o item à mão.
5. No fim, `picked` informa os dados do item. `player.gd` o guarda no `Inventory` ou, se for para comer, mata a fome.

`Interactable` é a base do que se alcança com a mão. `PickupItem` vai para a mão; `Stash`, como a mala, fica onde está e emite `searched`.

### O caminho do frio

1. `Exposure` vê que chove, que é noite e que não há teto, e escreve isso em `Condition`.
2. `player.gd` chama `condition.advance()` a cada instante. A roupa molha, e o corpo esfria aos poucos.
3. Ao passar do limite, `Condition` emite `felt_changed`. `hud.gd` mostra o ícone e o aviso; `body_signs.gd` faz tremer e toca o som.
4. Enquanto houver frio, `Condition` acelera a fome.

A simulação de vários dias chama o mesmo `advance()`, em passos de um segundo.

### O caminho de um gole

1. O jogador toca 1, ou clica na garrafa da faixa. Os dois chamam `use()` no `Player`.
2. `HandUse` conta o tempo e emite `started`. `player_body.gd` põe a garrafa na mão e leva o braço à boca. No curativo, a mão fica vazia: uma segunda `TwoBoneIK3D` ergue o braço esquerdo, e `Bandage` (`bandage.gd`), presa ao osso do antebraço, desenha a faixa e diz onde a mão direita passa.
3. Na boca, `HandUse` emite `done`. Só então `Player` tira um gole da garrafa e mata a sede. Um golpe antes disso não gasta nada.
4. `Inventory` emite `changed`, e `bag_panel.gd` refaz a lista.

Para criar um tipo de item: um `.tres` de `ItemData` em `resources/items/`, as chaves do nome e da descrição em `translations/ui.csv`, uma cena com `pickup_item.gd` em `scenes/items/` e um ícone em `assets/textures/items/`, feito por `tools/build_item_icons.gd`. Os quatro usam o mesmo nome, o `id`; o `test_inventory.gd` confere.

### O caminho de um objetivo

As etapas estão no [ROADMAP](ROADMAP.md#sistema-de-objetivos).

1. `Objective` (`resources/objectives/*.tres`) descreve: textos, o que vem antes e os fatos que o concluem.
2. `ObjectiveManager` escuta os Signals do jogo e os transforma em fatos: `learn()` para o que Arthur soube, `record()` para o que ele fez. Repetir um fato não muda nada.
3. `state_of()` calcula o estado, nesta ordem: todos os fatos existem, `COMPLETED`; falta algo antes, `LOCKED`; começa sozinho ou já foi começado, `ACTIVE`; senão, `AVAILABLE`.
4. Se um estado mudou, emite `state_changed`.
5. `load_state()` troca os fatos físicos e soma o conhecimento. Emite só `restored`, para a volta da morte não repetir conquistas.
6. `hud.gd` junta as mudanças de um mesmo instante e mostra uma mensagem: o que foi feito e, entre os ativos, o de `priority` menor. Os detalhes somem depois de 12 s; o título fica.

| Acontecimento | Signal | Fato | Depois da morte |
|---|---|---|---|
| Chegar a um lugar do grupo `discovery` | `body_entered` | `found_stream`, `found_lookout`, `found_shelter`, `found_spring_crevice` | Fica |
| Ver o avião de busca passar | `SearchPlane` chama `learn()` | `saw_plane` | Fica |
| Examinar uma pista (`Clue`) | `Player.examined` | `inspected_first_cut` | Fica |
| Entrar com a tocha acesa em um `DarkPlace` | `DarkPlace.crossed` | `crossed_dark_passage` | Fica |
| Descer o degrau no fim do túnel | `Regions.crossed` | `reached_second_area` | Volta |
| Examinar o rádio | `Player.searched` | `inspected_radio` | Fica |
| Revistar a mala ou o casaco | `Player.searched` | `searched_suitcase`, `searched_pilot_coat` | Volta |
| Beber com a mão ou da garrafa | `Drinking.gulped`, `Player.consumed` | `drank_water` | Volta |
| Encher a garrafa | `Player.bottle_filled` | `filled_bottle` | Volta |
| Construir | `Building.built` | `built_campfire`, `built_leaf_bed`, `built_torch` | Volta |
| Dormir em um lugar do grupo `discovery` | `Sleep.woke` | `slept_in_shelter` | Volta |

**Para um objetivo novo:** um `.tres` com o nome do `id`, dois textos `OBJECTIVE_`, fatos da tabela e o arquivo na lista do `ObjectiveManager`, em `main.tscn`.
**Para um lugar novo:** um `Area3D` com máscara 2 e o grupo `discovery`. O nome do nó vira o fato.
**Para uma região nova:** uma cena com o nó `Items`, o seu `id` em `Regions.scenes` e, nos objetivos dela, o campo `region`. `Regions.entered` avisa os outros sistemas.

| Signal | Emissor | Ouvintes |
|---|---|---|
| `changed(value, maximum)` | Stamina | Hud |
| `tired_changed(is_tired)` | Stamina | Hud, Body |
| `jump_denied` | Player | Hud, Body |
| `changed(value, maximum)` | Health | Hud |
| `hurt(attack, from)` | Health | Player, Condition, Wounds, Hud |
| `venom_changed(is_poisoned)` | Health | Hud |
| `died(cause_key)` | Health | Player, Respawn, Hud, SaveGame |
| `revived` | Health | Wounds, Hud |
| `changed`, `level_changed` | Thirst, Hunger | Hud |
| `browsing_changed`, `not_hungry`, `not_thirsty`, `bag_full`, `bottle_empty`, `bottle_filled` | Player | Hud; ObjectiveManager ouve `bottle_filled` |
| `consumed(data, left)`, `searched(stash, taken)` | Player | Hud, ObjectiveManager |
| `new_game_started` | StartPanel | Opening |
| `built` | Building | Camp, ObjectiveManager |
| `woke(reason)` | Sleep | ObjectiveManager |
| `bed_used` | Player | Sleep |
| `notice` | Player | Hud |
| `felt_changed(kind, is_felt)` | Condition | Hud, Signs |
| `not_wounded`, `treated(was_venom)` | Player | Hud |
| `item_dropped(data, charge, place)` | Player | Items |
| `changed` | Inventory | BagPanel |
| `started`, `done`, `ended` | HandUse | Body; Player ouve `done` |
| `searched(stash)` | Interactor | Player, Body |
| `entered(region)` | Regions | ObjectiveManager, SaveGame |
| `crossed(id)` | Regions | ObjectiveManager, Camp, SaveGame |
| `saved`, `failed`, `damage_found` | SaveGame | Hud |
| `night_changed(is_night)` | DayCycle | Hud |
| `rain_coming` | Weather | Hud, Rain |
| `rain_started`, `rain_stopped` | Weather | Nenhum ainda |
| `available_changed`, `fill_changed` | Drinking | Hud |
| `filled` | Drinking | Player |
| `started`, `gulped`, `ended` | Drinking | Body; ObjectiveManager ouve `gulped` |
| `warned`, `attacked`, `fled` | Animal | Nenhum ainda; os testes os usam |
| `landed` | Player | Body |
| `changed(kind, previous)` | Posture | Body |
| `blocked` | Posture | Hud |
| `crawl_denied` | Wading | Hud |
| `target_changed(item)` | Interactor | Hud |
| `state_changed(id, state)`, `restored` | ObjectiveManager | Hud |
| `learned(fact)` | ObjectiveManager | Nenhum ainda; os testes o usam |
| `reach_started(item, reach)` | Interactor | Body |
| `grabbed(item)` | Interactor | Body |
| `picked(data)` | Interactor | Player, Body, Hud |
| `gave_up` | Interactor | Hud, Body |
| `jump_started` | Player | Body |
| `jumped` | Player | Body |

### O caminho da tocha

1. Com a fogueira como alvo e algo seco na roda, `Player.use()` chama `Building.make_torch()`. O `Buildable` da tocha não tem cena, e sim `result`: o item que vai para a bolsa.
2. `Torch`, filho de `Player`, diz se ela está acesa e gasta os minutos, que são os usos do item. Por isso o ponto salvo já os guarda.
3. `Torch.changed` chega a `PlayerBody`, que mostra a tocha na mão esquerda, com a chama e a luz.
4. Os bichos perguntam a `Torch.nearest()`, como já faziam com `Campfire.nearest()`.

### Camadas de física

| Camada | Nome | Uso |
|---|---|---|
| 1 | `world` | Chão, paredes, troncos e rochas; o jogador e a câmera colidem com ela |
| 2 | `player` | O personagem |
| 3 | `interactable` | Itens e lugares para revistar; não bloqueiam a passagem |
| 4 | `water` | Superfície da água; só a câmera colide com ela, e `Wading` a consulta |

## Princípios

1. **Cenas independentes.** Cada elemento abre e funciona sozinho no editor, sempre que possível.
2. **Lógica, dados e apresentação separados.** A regra fica no script, os números em um `Resource` e o visual na cena.
3. **Nós filhos como componentes.** Prefira compor nós pequenos a criar heranças longas.
4. **Simples primeiro.** Uma abstração só entra quando houver um segundo uso real.
5. **Recursos nativos do Godot** antes de dependências externas.

## Comunicação entre cenas

Regra: **chamadas descem, Signals sobem.**

- O nó pai conhece os filhos e chama seus métodos.
- O filho não conhece o pai. Ele emite um Signal, e quem se interessa se conecta.

A stamina não sabe que existe uma interface. Por isso, é possível testá-la sem tela e trocar a interface sem mexer na regra.

## Dados

Valores de ajuste, como velocidades e custos de stamina, ficam em arquivos `Resource` (`.tres`), não no meio do código. Assim, dá para ajustá-los no Inspector. Itens e bichos já fazem assim; as plantas seguirão o mesmo caminho.

## Autoloads

Autoload é um nó que o Godot mantém vivo em todas as cenas. **Hoje não há nenhum.** Um Autoload só é criado quando o estado precisa sobreviver à troca de cena ou ser único no jogo inteiro.

| Previsto | Avaliação atual |
|---|---|
| SaveManager | Não foi preciso: `SaveGame` é um nó da cena. A troca de regiões também não o exigiu |
| TimeManager | Não foi preciso: `DayCycle` e `Weather` são nós da cena, fora das regiões: a troca não os afeta |
| AudioManager | Avaliar com o áudio ambiental; os nós de áudio podem bastar |
| InventoryManager | Avaliar; o inventário pode ser um componente do personagem |
| SurvivalManager | Avaliar; os indicadores podem ser componentes do personagem |
| GameManager | Só se houver necessidade clara; nunca como centro de todas as regras |

## Pastas

| Pasta | Conteúdo | Situação |
|---|---|---|
| `scenes/` | Cenas, agrupadas por assunto | Existe |
| `translations/` | Textos do jogo | Existe |
| `tests/` | Testes automáticos | Existe |
| `docs/` | Documentação | Existe |
| `scripts/` | Scripts, agrupados por assunto | Existe |
| `resources/` | Dados e configurações (`.tres`) | Existe |
| `assets/` | Modelos, texturas, animações e áudio | Existe |
| `tools/` | Geradores de personagem, terreno, floresta, texturas e sons, e o benchmark; o Godot não importa a pasta | Existe |

Pastas são criadas junto com o primeiro arquivo que as utiliza.

## Convenções

- Arquivos e pastas em `snake_case`; nós e classes em `PascalCase`.
- Código em inglês; comentários e documentação em português.
- GDScript com tipos declarados.
- Comentários explicam o motivo, não repetem o código.
- Medidas em metros: 1 unidade do Godot equivale a 1 metro.

## Testes

Os testes rodam sem janela e devolvem código de saída 0 quando passam. Os comandos estão em [ENVIRONMENT_SETUP.md](ENVIRONMENT_SETUP.md#testes).

| Teste | O que confere |
|---|---|
| `test_foundation.gd` | Cena principal, traduções e CSV importado |
| `test_stamina.gd` | Regras da stamina, isoladas |
| `test_objectives.gd` | Definições dos objetivos e regras do gerenciador, isoladas |
| `test_place.gd` | Primeira área: caminhos, floresta, igarapé, câmera entre troncos, limites e ladeiras |
| `test_health.gd` | Ferimentos, veneno, recuperação, morte e retorno |
| `test_fauna.gd` | Aviso antes do ataque, fuga, poleiros e lugar dos bichos |
| `test_needs.gd` | Sede, fome, beber, comer e morte por falta |
| `test_second_mission.gd` | Os cortes se veem um do outro e o caminho se faz a pé; a tocha, da feitura ao fim; a fenda e as aranhas |
| `test_crossing.gd` | O túnel, a parada sem tocha, a troca de região, a volta impedida, a morte e o ponto salvo dos dois lados |
| `test_objective_events.gd` | Cada ação do jogo vira um fato, uma vez só; todo objetivo se conclui; a mensagem na tela |
| `test_save.gd` | Arquivos estragados, lugares que salvam, perigo, volta da morte e novo jogo |
| `test_weather.gd` | Duração do dia e da chuva, luz sem saltos, abrigo seco e tempo no ponto salvo |
| `test_inventory.gd` | Espaços, guardar ou comer, garrafa, mala, rádio, largar, tela da bolsa e ponto salvo |
| `test_camp.gd` | Fogueira, cama, sono, medo do fogo e uma noite inteira |
| `test_opening.gd` | Prólogo, pular, despertar, comandos presos e devolvidos |
| `test_condition.gd` | Dor, frio, calor, cansaço, reserva, curativos, simulação de dias e ponto salvo |
| `test_pickup.gd` | Escolha, destaque, alturas, obstáculos e interrupções da coleta |
| `test_posture.gd` | Agachar, rastejar, passagens baixas, paredes e rampas |
| `test_player.gd` | Movimento, pulo, aviso, degraus, rampas e câmera, com comandos simulados |

Eles cobrem regras e medidas. A sensação de movimento, a câmera e o visual precisam ser avaliados jogando.
