# Decisões

Registro do que foi decidido e por quê. Decisões aprovadas só mudam com autorização do Eduardo.

## Definidas no documento inicial

| Item | Decisão |
|---|---|
| Nome | Hold Out |
| Idioma inicial | Português brasileiro |
| Idioma futuro | Inglês |
| Região | Tumucumaque, ambientação fictícia inspirada na região real |
| Engine | Godot 4.x |
| Linguagem | GDScript |
| Câmera | Terceira pessoa |
| Estilo | Stylized Naturalistic |
| Dificuldade | Realista e equilibrada |
| Fauna | Comportamento naturalista misto; alterada em 31/12/2026: cobras e aranhas são inimigas |
| Morte | Retorno ao último salvamento válido, sem morte permanente |
| Enciclopédia | Descoberta progressiva |
| Modo | Um jogador, offline |

## Pedidos de jogabilidade (30/12/2026)

- O personagem deve parecer e se mover como um ser humano.
- Ele anda, corre, pula, se abaixa e rasteja.
- O pulo exige stamina, e o jogo avisa quando falta força.
- A câmera tem referência em Tomb Raider, inclusive para pegar itens.

## Técnicas

### T1. Godot 4.8, edição padrão

**Motivo:** era a versão estável atual, com suporte completo, e o projeto começava do zero. A edição .NET não é necessária com GDScript.
**Alternativa:** 4.7.2, reservada para o caso de falha nos testes. Não foi preciso.

### T2. Instalação pelo zip oficial, na pasta do usuário

**Motivo:** dispensa sudo, fixa a versão e é fácil de remover. O modo autocontido separa a instalação das configurações antigas.
**Alternativas:** Flathub, Snap e lojas. O apt só oferecia Godot 3.

### T3. Renderizador Forward+

**Motivo:** passou com folga na cena de teste e é o único com neblina volumétrica, útil para a floresta.
**Alternativa:** Mobile, se a floresta real não mantiver 30 FPS.
**Conferido na Fase 6B:** com a floresta real, o 1% de quadros mais lento fica em 56 FPS ou mais, em 1280 × 720.

### T4. Física Jolt

**Motivo:** já vem no Godot e dispensa dependência externa.

### T5. Traduções em CSV, com os arquivos compilados no Git

**Motivo:** o CSV é simples de editar. Sem os arquivos compilados, a primeira importação de um clone novo mostra erros, porque o `project.godot` cita arquivos que ainda não existem. A segunda já fica limpa.
**Exceção consciente:** a documentação do Godot recomenda ignorar `*.translation` no Git, por serem gerados. Aqui eles são pequenos, e gerá-los de novo dá o mesmo resultado.
**Cuidado:** podem ficar diferentes do CSV; o `test_foundation.gd` acusa.
**Alternativa:** gettext (`.po`), se um dia houver tradutores externos.

### T6. Inglês preparado e desativado

**Motivo:** o português aparece em qualquer sistema até a tradução estar completa.

### T7. Personagem provisório gerado no Blender por script

**Motivo:** não depende de download nem de licença de terceiros e pode ser refeito a qualquer momento. Os ossos usam os nomes do perfil humanoide do Godot, para facilitar a troca do modelo.
**Alternativas:** bibliotecas de personagens e animações, ou modelagem manual.
**Aparência:** homem de meia-idade, robusto e cansado, de barba curta. O arquétipo de sobrevivente de *The Last of Us* é só uma referência de tom; o rosto, as roupas e o nome são próprios, para não copiar um personagem protegido.
**Limite:** as mãos são simples. As texturas chegaram na Fase 6B (T17) e o rosto detalhado, na Fase 7 (T25). O modelo definitivo continua em aberto.

### T8. Subida de degraus feita por código

**Motivo:** o `CharacterBody3D` trata a quina de um degrau como parede. Sem isso, raízes travariam o personagem.
**Alternativa:** rampas invisíveis em cada degrau, inviáveis em um terreno natural.
**Corrigida em 31/12/2026:** só vale contra uma superfície íngreme demais para andar. Antes, qualquer ladeira contava como quina, e ele subia aos saltinhos. Depois de subir, o corpo avança até se apoiar; sem apoio, não insiste no mesmo lugar.

### T9. Câmera com um único SpringArm3D, girado para o lado

**Motivo:** a mesma verificação cobre a distância e o deslocamento do ombro. A câmera não começa dentro de uma parede.

### T10. Vegetação e pedras provisórias geradas por script

**Motivo:** modelos e texturas são próprios, sem licenças de terceiros, e podem ser refeitos com outros valores.
**Folhagem:** planos com recorte de transparência. As normais apontam para fora da copa, para a luz tratá-la como um volume.
**Limite:** o LOD automático está desligado nas árvores, porque destrói os planos de folhas. Na Fase 6B, cada árvore ganhou uma versão simplificada para longe (T15).

### T11. MSAA 2x

**Motivo:** suaviza as bordas das folhas recortadas.
**Alternativa:** desligar em `project.godot`, se fases futuras não mantiverem 30 FPS. Com a floresta da 6B, não foi preciso.

### T12. Postura como componente, com duas colisões ao rastejar

**Motivo:** deitado, o corpo é comprido, e uma cápsula em pé só pode encolher até virar uma esfera. Uma segunda esfera à frente impede a cabeça de atravessar paredes.
**Alternativa:** uma cápsula deitada, que gira com o corpo. Prenderia o personagem ao virar em lugares apertados.
**Pernas:** não têm colisor, que prenderia o personagem nas curvas. Quem deita, recua ou gira verifica antes o espaço atrás, com `leg_room()`.
**Limite:** joelhos e mãos ainda podem entrar alguns centímetros em uma parede.

### T13. Mão guiada por cinemática inversa nativa

**Motivo:** cinco animações cobrem as alturas típicas, e o `TwoBoneIK3D` do Godot leva a palma ao ponto exato do item.
**Alternativa:** uma animação para cada altura, sem precisão; ou só cinemática inversa, sem movimento natural do corpo.
**Limite:** os dedos não se ajustam à forma do item.

### T14. Terreno nativo do Godot, gerado por script

| Opção | A favor | Contra |
|---|---|---|
| **Nativo: mapa de alturas gerado por script, malha em blocos e `HeightMapShape3D`** (escolhida) | Sem dependência; suficiente para 150 × 150 m; fácil de testar; ensina Godot | Não se esculpe com o mouse; não faz saliências, que ficam para as rochas |
| [Terrain3D 1.1](https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable) | Escultura e pintura no editor, níveis de detalhe e vegetação; licença MIT; aceita o Godot 4.8 | Extensão externa em C++, que precisa acompanhar cada versão do Godot; mais do que esta área pede |
| Malha única feita no Blender | Usa o fluxo atual | Ajustes lentos; pior divisão em blocos |

**Limite:** um ponto de altura por metro; detalhes menores vêm das texturas e das rochas.

**Reavaliar** se o mapa passar de cerca de 500 × 500 m ou se esculpir à mão fizer falta.

### T15. Floresta em MultiMesh, distribuída por script

**Motivo:** nativo do Godot, desenha milhares de plantas em poucas chamadas, e as regras de plantio podem ser lidas e testadas.
**Alternativas:** posicionar árvores à mão no editor, lento para esta quantidade; Terrain3D, já descartado em T14.
**Limite:** não dá para mover uma árvore com o mouse. Uma árvore especial pode ser posta à mão em `first_area.tscn`.

### T16. Sombras em 2048 pixels, até 75 m

**Motivo:** na mata, a sombra ocupava 20 dos 26 ms de cada quadro na GTX 1050 Ti. Com 2048 em vez de 4096, a média foi de 35 para 74 FPS no ponto mais pesado.
**Limite:** bordas de sombra um pouco mais macias. O valor fica em `project.godot`.

### T17. Texturas do personagem calculadas no espaço do corpo

**Motivo:** a cor e o relevo saem da posição de cada ponto no corpo, sem emendas e sem material de terceiros. A sujeira é uma camada separada, que poderá mudar durante o jogo.
**Alternativas:** pintar à mão no Blender, melhor para o modelo definitivo; ou usar fotos de tecido, que trariam licenças.
**Limite:** a cada mudança no desenho da roupa, é preciso rodar o Blender e importar de novo.

### T18. Água com shader próprio e reflexo calculado

**Motivo:** a refração e a cor por profundidade mostram o leito, e o reflexo inventado das copas custa pouco. A queda foi de até 3 FPS.
**Alternativas:** reflexo em espaço de tela do Godot, que não funciona em materiais transparentes; ou uma segunda câmera, que desenharia a floresta duas vezes.
**Limite:** o reflexo não mostra as árvores reais nem o personagem.

### T19. Profundidade da água por raio, em camada própria

**Motivo:** o igarapé é inclinado e curvo, e o raio encontra a superfície exata em qualquer ponto. Serve para outras águas.
**Alternativa:** `Area3D` com caixas, simples para um lago plano, mas imprecisa aqui.

### T20. Destroços em uma cena editável, com peças geradas

**Motivo:** a composição da queda é trabalho de olhar, e mover peças no editor é mais fácil que mudar números. As formas vêm de script, como as demais.
**Alternativa:** gerar também a posição por script, como a floresta. Impediria ajustes à mão.
**Limite:** se o terreno mudar, as peças não acompanham; o teste avisa.

### T21. Texturas do acidente geradas por script

**Motivo:** mantém tudo com autoria própria, sem licença de terceiros a controlar, e com o mesmo estilo.
**Alternativa:** fotografias de licença livre (CC0), mais ricas em detalhes. Podem substituir estas sem mudar as cenas.

### T22. Vida como componente, com ataques em Resource

**Motivo:** `Health` recebe um `Attack` e não sabe de onde ele veio. Quedas, fome e outros bichos usarão o mesmo caminho.
**Alternativa:** cada bicho mexer direto na vida. Espalharia regras de veneno e de morte.

### T23. Bichos animados por código

**Motivo:** o corpo se adapta ao chão, aos troncos e ao alvo, e as patas não deslizam. Dispensa gravar animações para cada caso.
**Alternativa:** animações no Blender, melhores para gestos expressivos. Podem ser somadas depois.
**Limite:** cada espécie exige o seu próprio script de movimento.

### T24. Bichos sem colisão, com sentidos por distância

**Motivo:** não travam o personagem nem a câmera, e quem está longe quase não custa processamento. Dispensa malha de navegação.
**Alternativas:** `Area3D` para perceber o personagem, que funcionou, mas precisava ser levada junto com o bicho; `CharacterBody3D` e `NavigationAgent3D`, necessários quando houver bichos grandes que perseguem.
**Limite:** o personagem atravessa o corpo do bicho se o alcançar.

### T25. Cabeça do personagem em malha própria

**Motivo:** pálpebras e lábios precisam de bordas exatas, e a textura separada dá ao rosto cerca de 0,2 mm por pixel.
**Alternativas:** um modelo pronto, com licença a registrar; ou escultura manual.
**Limite:** o rosto não tem expressões: não pisca nem abre a boca.

### T26. Sede e fome no mesmo script, com valores em Resource

**Motivo:** as regras são iguais e só os números mudam. `Need` não conhece a vida: o jogador liga os dois.
**Alternativa:** um nó central com todos os indicadores. Cresceria a cada sistema novo.
**Limite:** serve a indicadores que só caem com o tempo; temperatura e dor pedirão regras próprias.

### T27. Beber por raios à frente do corpo

**Motivo:** funciona em qualquer água da camada `water`, sem marcar pontos no mapa.
**Alternativa:** áreas de bebida postas à mão, uma por lugar.

### T28. Salvamento em um nó da cena, sem Autoload

**Motivo:** o jogo ainda tem uma cena só, e nada precisa sobreviver a uma troca. `SaveGame` pede o estado a quem o tem e não conhece os detalhes.
**Alternativa:** um Autoload, a reavaliar na Fase 16, quando houver troca de região.
**Limite:** só usa o disco quando `main.tscn` é a cena principal. Assim, testes e ferramentas nunca tocam nos pontos do jogador.

### T29. Pontos em JSON, com soma de verificação

**Motivo:** dá para ler o arquivo e entender o que foi salvo. A soma SHA-256 denuncia qualquer alteração, e a gravação em arquivo à parte protege os pontos antigos.
**Alternativas:** `Resource`, mais curto, mas um `.tres` adulterado pode executar código ao ser aberto; formato binário, menor e ilegível.
**Limite:** a soma detecta estragos, não trapaças. Se o mapa mudar muito, aumente `FORMAT` em `save_store.gd`: os pontos antigos serão ignorados.

### T30. Voltar no lugar, sem recarregar a cena

**Motivo:** a volta é imediata, e o mesmo caminho serve à morte e ao "Continuar".
**Alternativa:** recarregar a cena inteira, que zera tudo sozinha, mas demora.
**Limite:** cada sistema novo precisa saber guardar e devolver o próprio estado. Os bichos não são salvos: voltam ao seu canto quando o personagem se afasta.

### T31. Relógio e tempo separados da luz

**Motivo:** `DayCycle` e `Weather` são só números, fáceis de testar e salvar. `Atmosphere` é o único que mexe na luz, porque ela depende dos dois.
**Alternativa:** um Autoload com tudo. Desnecessário enquanto há uma cena só; reavaliar na Fase 16.

### T32. Uma luz só para o sol e a lua

**Motivo:** cada luz com sombra custa caro. A troca acontece no crepúsculo, com força zero, e não se vê.
**Alternativa:** duas `DirectionalLight3D`. Permitiria os dois no céu ao mesmo tempo.
**Limite:** a lua é sempre cheia e segue o mesmo rumo do sol.

### T33. Noite clara o bastante para andar

**Motivo:** ainda não há lanterna, fogo nem como dormir. Uma luz ambiente azulada imita o luar espalhado.
**Alternativa:** noite realista, quase preta sob as copas. Reavaliar quando a lanterna existir.

### T34. Chuva em partículas perto da câmera

**Motivo:** desenha só o que se vê. Raios acham onde os respingos nascem, e caixas de colisão mantêm o abrigo seco.
**Alternativa:** mapa de alturas do Godot (`GPUParticlesCollisionHeightField3D`), que serve a qualquer teto, mas redesenha a cena de cima.
**Limite:** cada teto novo precisa de uma caixa. As copas não seguram a chuva.

### T35. Sombras mais leves com a luz baixa

**Motivo:** a luz rasante atravessa muitas copas, e o fim da tarde caía a 35 FPS no 1% mais lento; a manhã com chuva, a 34. Com um mapa de sombras de 1024 pixels abaixo de 46 graus e sob nuvens fechadas, a tarde foi a 48.
**Alternativas medidas:** encurtar a distância das sombras, que piorou; duas divisões em vez de quatro, com ganho pequeno; e impedir o sol de baixar, que tiraria as sombras compridas.

### T36. Bolsa como lista de pilhas, com nomes de item em vez de cenas

**Motivo:** cada pilha tem item, quantidade e usos, e o ponto salvo guarda só o nome do item. O mesmo nome acha os dados, a cena e o ícone.
**Alternativa:** uma grade com posições. Obrigaria o jogador a arrumar a bolsa.
**Limite:** mudar o `id` de um item invalida os pontos salvos que o contêm.

### T37. A mala fica no mundo

**Motivo:** `Stash` e `PickupItem` herdam de `Interactable`; o mesmo caminho serve a pegar e a revistar. Revistar entrega o que cabe, sem uma segunda tela.
**Alternativa:** abrir a mala lado a lado com a bolsa. Será preciso para os guardados do abrigo (Fase 13), não aqui.

### T38. A bolsa não pausa, mas prende os comandos

**Motivo:** o perigo continua. Setas e botões servem à lista, por isso Arthur fica parado enquanto ela está aberta.
**Limite:** o painel é provisório e nunca foi usado com um controle de verdade.

### T39. O efeito vale quando a mão chega à boca

**Motivo:** quem é interrompido por um golpe não perde o gole nem a fruta.

### T43. Faixa de itens sempre na tela

**Decisão do Eduardo (31/12/2026):** a rapidez do cinto com o visual da mochila de lona, entre três propostas. Substitui a janela da bolsa.
**Muda a T38:** só **I** prende os comandos. Com **Tab**, o cursor aparece e ele continua andando.
**Proteção:** sem cursor, o clique só usa um item logo depois da roda, para um clique solto não gastar nada.
**Alternativa:** um carrossel, mais bonito no controle e mais lento para achar um item.

### T44. Prólogo em texto e despertar pelos olhos dele

**Pedido do Eduardo (31/12/2026):** começar acordando, em cerca de 5 s, com um prólogo em português. O inglês das chaves é só um rascunho: o jogo continua todo em português, e a opção de idioma fica para o acabamento.
**Motivo da primeira pessoa:** olhos que piscam só fazem sentido de dentro, e um piscar esconde a troca de câmera. Dispensa animações novas.
**Alternativa:** um vídeo ou uma cena do voo. Pesaria mais e envelheceria a cada mudança do avião.

### T45. Fogo e cama, sem sistema de fabricação

**Pedido do Eduardo (31/12/2026):** não complicar o sistema.
**Decisão:** cada construção é um arquivo `Buildable`: um item, a quantidade e a cena. O botão aparece na ficha desse item. Não há receitas, ferramentas nem tela nova.
**Alternativa descartada:** receitas com vários ingredientes, ferramentas que gastam e primeira vez mais lenta.

### T46. A noite é simulada, não pulada

**Decisão:** ao dormir, relógio, chuva, fogo e corpo avançam de segundo em segundo com as mesmas classes do jogo.
**Motivo:** a chuva apaga o fogo e a sede acorda sem regras à parte só para o sono.

### T47. O botão de ação usa o item escolhido

**Pedido do Eduardo (31/12/2026):** escolher o item e usar com E; o isqueiro parecia não servir para nada.
**Decisão:** com um item escolhido, E é dele, e o comando do mundo some da tela por esses 6 s. Usado, o item se solta.
**Alternativa:** outra tecla só para usar. Seria mais uma para decorar.

### T48. Insetos em bandos, sem esqueleto

**Motivo:** um nó por inseto custaria caro por algo tão pequeno. Um bando inteiro é um desenho só.
**Limite:** cada inseto desvia de troncos ao escolher o destino, não durante o voo.

### T49. Objetivos em duas classes

**Aprovado pelo Eduardo em 31/12/2026.** As duas classes existem, escutam o jogo e entram no ponto salvo e aparecem na tela.
**Decisão:** `Objective` é um `Resource` que só descreve. `ObjectiveManager`, um nó da cena principal, calcula o estado: `LOCKED`, `AVAILABLE`, `ACTIVE` ou `COMPLETED`. Não há `FAILED`: o jogo nunca trava.
**Regra:** um objetivo se conclui quando todos os seus fatos existem, mesmo sem ter sido iniciado. Assim, explorar fora de ordem não prende ninguém.
**Identificadores:** descritivos e iguais ao nome do arquivo. Capítulo e tipo são campos, para o roteiro mudar sem trocar o id.
**Alternativas:** uma classe para o estado e um catálogo de eventos, que repetiria os Signals; ids numerados, que mudam com a ordem.
**Ligação:** o gerenciador escuta os outros sistemas, como o HUD; nenhum deles o conhece.
**Limite:** com o jogo lançado, trocar os fatos de um objetivo pode reabri-lo em pontos antigos.

### T50. Conhecimento fica, estado físico volta

**Aprovado pelo Eduardo em 31/12/2026.** Implementado.
**Decisão:** há dois tipos de fato. O que Arthur descobriu, leu ou examinou fica depois da morte. O que ele fez no mundo, como beber ou acender o fogo, volta ao último ponto.
**Como:** o conhecimento faz parte do ponto salvo e, na volta, é somado em vez de substituído. Não há um segundo salvamento. Na morte, o ponto é regravado só com o que há de novo; antes do primeiro ponto, não, porque isso apagaria o jogo antigo de quem escolheu "Novo jogo".
**Escolhas também ficam:** um objetivo que o jogador começou continua começado.
**Relógio:** a morte volta a hora; uma descoberta posterior recebe a hora do ponto, para não ficar no futuro.
**Limite:** fechar o jogo sem morrer perde o que foi descoberto depois do último ponto, como já ocorre com o resto.
**Alternativa:** um arquivo à parte, que poderia discordar do ponto salvo.

### T51. Um objetivo por vez, que some

**Decisão:** o canto direito mostra o que foi feito e o próximo passo por 8 s. Com Tab ou a bolsa aberta, ele volta.
**Motivo:** orienta sem virar uma lista de tarefas sobre a paisagem. Não há setas nem marcadores.
**Limite:** com dois objetivos ativos, só o mais importante aparece. Os secundários só aparecem quando concluídos: não há ainda como começá-los pela tela.
**Alternativa:** uma lista sempre visível, que diria mais e taparia a mata.

### T40. Os estados do corpo em um nó só

**Motivo:** dor, temperatura, cansaço e reserva afetam uns aos outros, a vida e o fôlego. Em `Condition`, tudo passa por `advance(segundos)`, e a simulação testa as regras de verdade, não uma cópia.
**Alternativa:** um nó por estado, como sede e fome. Espalharia as ligações entre eles.

### T41. O tempo escreve no corpo

**Motivo:** `Exposure` conhece o céu e o lugar, e `Condition` só recebe chuva, teto, noite e sol. A área de testes, sem tempo, funciona com o ambiente ameno.
**Limite:** cada lugar aberto novo precisa de uma área no grupo `open_ground`; fora delas, há sempre sombra.

### T42. Mancar e tremer por cima da animação

**Motivo:** servem a qualquer animação e crescem com a dor e o frio, sem gerar outras.
**Alternativa:** animações próprias, a rever com o modelo definitivo.

### T52. Largar com G, trouxa ao revistar e roupas na trilha

- **Motivo:** o Eduardo jogou e ficou com a bolsa cheia, não achou como largar, não conseguiu a mala e não soube aonde ir. Garrafa e kit ocupam os 4 bolsos, e largar só existia dentro da ficha.
- **Bolsa:** uma ação nova, `drop_item` (G), larga ou troca. Ao revistar, dois tecidos do lugar viram a trouxa antes de o resto entrar.
- **Orientação:** o título do objetivo fica na tela (muda a T51, em que tudo sumia), os textos citam a trilha e o paredão, e 13 roupas marcam o caminho.
- **Alternativas:** aumentar os bolsos (tiraria o sentido da trouxa); seta ou marcador (contra a regra de guiar pelo cenário).
- **Limite:** o controle ainda não tem botão para largar direto; usa a ficha.

### T53. Relógio de um ponteiro, sem números

- **Motivo:** pedido do Eduardo, para perceber a noite chegando. O aviso de texto só vinha na hora da troca.
- **Como:** `DayDial` desenha com `_draw()` e só refaz o desenho quando o ponteiro anda. Uma volta é um dia: metade sol, metade lua, a pedido do Eduardo. A primeira versão era um arco. A hora continua em `DayCycle`.
- **Alternativa:** horas em números, mais exatas, mas a tela ficaria mais técnica, e Arthur está perdido.

### T54. Mochila no lugar da trouxa

- **Motivo:** pedido do Eduardo. A mochila é o primeiro objetivo e explica de onde vem o espaço. Substitui a trouxa da T52.
- **Como:** é um `PickupItem` comum; `Inventory` guarda só `has_backpack`. A mesma cena aparece no chão e, presa ao osso do peito, nas costas.
- **Alternativa:** manter as duas. Seriam dois modos de ganhar espaço no mesmo lugar, sem benefício.
- **Jogos salvos:** a chave continua `bundle`; quem tinha a trouxa tem a mochila.

### T55. O que fazer no abrigo

- **Motivo:** o Eduardo chegou ao abrigo, e o jogo se calou. O jogo salvo mostrou que o casaco, com o isqueiro, não tinha sido revistado.
- **Como:** quatro objetivos novos, sem classe nova: mochila, casaco, fogueira e primeira noite. Os dois últimos são do capítulo 2, como já decidido.
- **Limite:** o casaco fica longe do abrigo; por isso o objetivo dele vem antes da trilha.

### T56. Lugar reservado e sono acelerado

- **Motivo:** o Eduardo achou a fogueira sobre a cama. A cama não é sólida, e nada impedia.
- **Como:** `Footprint`, uma `Area3D` em camada própria (`built`), marca o lugar do que foi construído; `Building` a consulta. Uma esfera acompanha a câmera do sono, para ela não entrar em um vão da pedra.
- **Sono:** `Sleep` simula as horas aos poucos, a cada quadro, em vez de todas no escuro. Por isso a luz e o relógio mudam à vista.
- **Abrigo:** cresceu para a frente, porque atrás dele o paredão sobe.
- **Limite:** quem já visitou o mirante antes da primeira noite não recebe a missão nova; vai direto ao aviso de fim.

### T57. Construir peça por peça

- **Motivo:** a mão dava voltas no ar durante toda a construção, e não parecia um trabalho.
- **Como:** `BuildWork` diz onde cada palma deve estar: busca a peça ao lado, leva em arco, para no contato e volta vazia. A cinemática inversa dos dois braços, já existente, segue esses pontos. As peças postas são só imagem e somem quando a fogueira ou a cama aparece.
- **Alternativa:** animações prontas no Blender. Ficariam presas a uma distância e a um número de peças.

### T58. Relógio em relevo

- **Como:** `tools/build_dial_texture.py` calcula um mapa de altura e o ilumina do alto à esquerda. O jogo só desenha a imagem pronta e o ponteiro.

### T59. Lugares marcados e alcance da cama

- **Motivo:** o Eduardo não conseguiu dormir. O alcance era medido até o centro da cama, que tem 2 m: junto da parede, o centro saía da câmera e a opção piscava; e, sem espaço para a distância exata, o gesto desistia.
- **Como:** `Interactable.reach_point()` diz o ponto mais próximo, e `needs_approach()` dispensa a distância exata. Itens comuns não mudam.
- **Marcas:** `CampSpot` é um `Node3D` com um disco de vidro (`spot_glass.gdshader`) que pulsa. A pedido do Eduardo, só aparece na hora do uso: item escolhido na roda e até 2 m. Por isso deixou de ser um `Interactable`: quem recebe o E é o item escolhido, e `Building` decide quando mostrar, leva o jogador até lá e constrói. Substitui a correção de jogos salvos da T56.
- **Limite:** no abrigo, só cabem uma fogueira e uma cama, nesses lugares.

### T60. Botes que alcançam

- **Motivo:** o Eduardo nunca levou um bote. A jararaca exigia ficar 1,2 s a menos de 1,05 m, e a cobra que se vê de dia, a caninana, só fugia.
- **Como:** a jararaca avisa por 0,6 s e alcança 1,6 m: o corpo desliza com o bote, e não só o pescoço. A caninana morde quem a persegue e a alcança.
- **Dano:** a picada tira 40 na hora e 40 pelo veneno; o total de 80 não mudou. A caninana tira 25.
- **Limite:** quem segue a trilha continua fora do alcance. A caninana não entra no grupo `danger`: não impede de salvar.

### T61. O avião passa no mundo, e não em uma cena

- **Motivo:** mostrar que ninguém virá sem tirar o controle do jogador. Todo jogador que se vira para a clareira precisa ver o avião.
- **Como:** `SearchPlane` passa devagar, em 34 s, pelo vão de céu sobre a clareira do acidente, alinhado com o lugar de onde Arthur olha. Virado para lá, a vista sobe sozinha até o céu. Se ele não olhar, o avião volta. Visto por 1,5 s, ensina o fato `saw_plane`, que conclui a subida.
- **Sem tremer:** move-se em `_process`, a cada quadro da tela, com a interpolação da física desligada. As hélices são discos, porque pás girando a 60 quadros cintilam.
- **Medido:** de dez pontos da elevação, o avião aparece no vão.

### T62. Cortes de facão como decalques

- **Motivo:** marcar árvores que já existem, sem modelo novo para cada uma.
- **Como:** sete `Decal` em troncos da floresta, a 10 a 15 m um do outro. Sobem o igarapé, da elevação à nascente. Só o primeiro se examina.
- **Limite:** a posição vale para a floresta atual. Refeita com outro sorteio, `test_second_mission.gd` avisa.

### T63. Tocha com algo seco, e não com tecido

- **Motivo:** tecido acaba, e sem tocha não se passa da fenda. Folhas e galhos há de sobra. O dinheiro continua sendo queimado primeiro.
- **Como:** um galho e algo seco, junto de uma fogueira acesa. Dura 4 minutos, guardados como usos do item. Alternativa recusada: fazer em qualquer lugar com o isqueiro, que tornaria a fogueira inútil.

### T64. Fenda: rasgo no terreno e um modelo por cima

- **Lugar:** junto da nascente, no canto noroeste, a 78 m do abrigo. Antes ficava ao lado dele, e o Eduardo pediu que fosse longe. Há galhos e uma folha seca por perto, para a fogueira e a tocha.
- **Como:** `build_terrain.gd` abre o rasgo, e `crevice.glb` traz as paredes, o teto e a colisão.
- **Escuro gradual:** `crevice_dark.gdshader` é um véu sobre a pedra que engrossa da boca para o fundo e se abre perto da câmera. Um preto só parecia um buraco recortado.
- **Floresta igual:** ela é sorteada com as alturas de antes do rasgo, e depois se tiram as plantas da passagem. Mudar a fenda de lugar não muda mais as árvores.

### T65. Troncos do lado certo

- **Problema:** `tube()`, que faz troncos, galhos e cipós, montava as faces ao contrário desde a Fase 6B. O Godot só desenhava o lado de dentro: de perto, as árvores pareciam tubos ocos, e os cortes apareciam no fundo. As cobras tinham o mesmo erro.
- **Como:** a ordem das faces foi corrigida e os modelos, refeitos. `test_second_mission.gd` confere o volume de cada tronco, que fica negativo se ele estiver do avesso.

### T66. Cipós moldados sobre a floresta pronta

- **Motivo:** o Eduardo pediu cipós na fenda e nas árvores, para a mata parecer mais real.
- **Como:** `build_vines.gd` lê as árvores de `forest.scn`, acha a casca na malha do tronco e molda cada cipó sobre ela. Uma malha por quadrado de 25 m, sem sombra nem colisão, que some a partir de 34 m. A floresta não muda.
- **Ficam livres:** os troncos com cortes de facão, o céu da elevação do oeste, por onde passa o avião, e 2,7 m de altura sob os que cruzam de uma árvore a outra.
- **Na fenda:** fazem parte de `crevice.glb` e recebem o mesmo véu de escuridão da pedra.
- **Alternativa recusada:** cipós dentro do modelo da árvore, que se repetiriam iguais e não passariam de uma a outra.
- **Medido:** com e sem cipós, no igarapé, 46/35 e 46/36 FPS, dentro da variação normal entre medidas.

### T67. Duas regiões no mesmo mundo, ligadas por um túnel

- **Aprovado pelo Eduardo:** sem tela de carregamento e só de ida. Um degrau de 2,1 m impede a volta; Arthur avisa antes, e o jogo salva.
- **Como:** `Passage` mede o quanto se andou no túnel, e `Regions` carrega e troca. A carga começa na boca da fenda, em outra linha de execução, e as partes entram na árvore em até 3 ms por quadro. Depois de 42 m, onde nenhuma ponta se vê, uma região some e a outra aparece.
- **A região 1 dorme, não é descarregada:** fica invisível e parada. Voltar a um ponto salvo nela é imediato, ao custo de memória. Dorme aos poucos: de uma vez, dava um tranco de 110 ms; assim, o pior quadro foi de 16 ms.
- **A resolver na 2B-2:** com um mapa do tamanho da região 1 no lugar da provisória, a carga deu dois quadros lentos perto da boca, de 68 e 47 ms. Uma peça pesada entra inteira, e o limite de 3 ms não a divide.
- **Ponto salvo:** ganha `region`. Sem esse campo, vale a região 1.
- **Alternativas recusadas:** trocar de cena com tela de carregamento, que quebraria a travessia; e um mapa único maior, que pesaria o tempo todo.

### T68. Túnel só com a tocha

- **Pedido do Eduardo:** um túnel mais comprido e sinuoso, em que só se avança com a tocha.
- **Medidas:** 80 m em linha reta, uns 100 m de caminho, cinco curvas e duas salas. A tocha dura 4 minutos e sobra.
- **Breu:** o véu de `crevice_dark.gdshader` fica quase preto entre as bocas, e a variável global `torchlight` o abre em volta de Arthur. O véu sai do alcance do sol, que vazava pela pedra. De fora, o escuro é em degradê, para a boca não parecer um recorte preto.
- **Sem fogo:** uma parede invisível fica 0,9 m adiante de Arthur, e ele diz por quê. Para trás, o caminho é livre, para ninguém ficar preso. Nos últimos 11 m, com a luz da saída, a tocha já não é precisa.
- **Alternativa recusada:** tirar vida no escuro, que puniria sem explicar.

### T69. Cobertura sem cipós

- **Aprovado pelo Eduardo:** a cobertura da segunda noite leva 4 galhos e 4 folhas. Cortar cipó exigiria o canivete e mais um item.

## Aprovadas em 30/12/2026

- Fase 5 dividida em 5A, 5B e 5C.
- Câmera no estilo dos Tomb Raider modernos, sobre o ombro.
- Fase 6 em quatro etapas ([ROADMAP.md](ROADMAP.md#fase-6-lugar)) e mapa da primeira área ([GDD.md](GDD.md#primeira-área)).
- Igarapé raso, atravessado a pé; não há nado nesta fase.
- O corpo do piloto é apenas sugerido, não mostrado.
- Angelim-vermelho e paxiúba entram na floresta.
- Fauna adiantada, com quatro bichos reais e mais a acrescentar aos poucos. Cobra e aranha tiram vida ou deixam machucado.

## Planejamento aprovado em 31/12/2026

Os detalhes ficam no documento indicado. Os números são iniciais.

| Decisão | Motivo | Onde está |
|---|---|---|
| Arthur e Emanuelle Monteverde; empresário e médica | O conflito entre dinheiro e vida simples dá sentido à jornada | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#personagens) |
| Voo de Manaus a Vitória do Jari; rádio e celular nunca funcionam | Explica o isolamento e o engano sobre o lugar | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#o-que-aconteceu-antes) |
| Lugar chamado só de "Tumucumaque", fictício | Liberdade no mapa e respeito aos povos reais | [GDD](GDD.md#mundo) |
| Quinto pilar: sempre um próximo lugar | A curiosidade puxa o jogador | [GDD](GDD.md#pilares) |
| **Cobras e aranhas são inimigas.** Substitui a regra de que a fauna não é um conjunto de inimigos | Pedido do Eduardo; o aviso antes do ataque continua | [Sistemas](GAMEPLAY_SYSTEMS.md#fauna) |
| Cinco regiões, cada uma em sua cena; de 3 a 5 horas | Viável para uma pessoa e dentro da meta de FPS | [GDD](GDD.md#regiões) |
| Cinco capítulos, um por região; a região 1 é só o começo. Confirmado depois da proposta de um jogo inteiro na região 1, que foi descartada | A jornada precisa de lugares diferentes | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#capítulos) |
| Comunidade indígena fictícia; pessoas só no capítulo 5 | Respeito e solidão até o fim | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#a-comunidade) |
| Dia de 40,8 min (era 48; 15% menor a pedido do Eduardo); chuva de até 10 min, com aviso | Ritmo sem pressa nem espera | [Sistemas](GAMEPLAY_SYSTEMS.md#tempo-e-chuva) |
| Veneno quase mortal; sem outra punição ao morrer além do que juntou | Tensão sem punir duas vezes | [Sistemas](GAMEPLAY_SYSTEMS.md#morte-e-salvamento) |
| Inventário por espaços, sem quilos e sem pausa | Entende-se de olhar | [Sistemas](GAMEPLAY_SYSTEMS.md#inventário) |
| Cogumelos fictícios; pesca sim, caça não | Segurança e foco na observação | [Sistemas](GAMEPLAY_SYSTEMS.md#alimentos-e-plantas) |
| Dez objetos fabricáveis, sem bancada nem níveis | Evita coleta sem fim | [Sistemas](GAMEPLAY_SYSTEMS.md#fabricação) |
| O facão tem dono | Liga ferramenta e história | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#finais) |
| Três saídas de igual valor e um só epílogo | Escolha real, com custo controlado | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#finais) |
| A parte de trás do avião explode antes da queda e rasga a carta em cinco pedaços | Explica os pedaços e faz de cada um uma pista | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#o-que-aconteceu-antes) |
| "O rio" termina em uma base de apoio aos indígenas, com helicóptero dos bombeiros até Vitória do Jari | Vence a distância real sem uma viagem impossível de canoa | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#finais) |
| Passagens suaves entre as regiões, sem tela de carregamento | A jornada parece contínua | [Narrativa](NARRATIVE_AND_GAMEPLAY.md#passagens-entre-regiões) |
| Garimpo ilegal fora | Traria vilões humanos; serve a uma continuação | — |
| Apresentação: Hold Out: Tumucumaque Survivor, sem exclamação | Preferência do Eduardo; evita confusão com *Holdout!*; o subtítulo muda em continuações | [GDD](GDD.md#em-aberto) |

## Propostas aguardando aprovação

| Proposta | Onde está |
|---|---|
| Valores de movimento e stamina, a ajustar jogando | [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#movimento) |
| Valores de vida, veneno e distâncias dos bichos | [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#vida-e-ferimentos) |
| Valores de sede, fome e alimentos | [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#sede-e-fome) |
| Ordem das Fases 9 a 21 | [ROADMAP.md](ROADMAP.md#próximas-fases-proposta) |
| Ajustes na lista de espécies | [ART_DIRECTION.md](ART_DIRECTION.md#fauna-e-flora) |

## Em aberto

- **Git LFS:** decidir se os arquivos versionados passarem de 100 MB; hoje são cerca de 60 MB. Exige instalar um pacote.
- **Modelo e animações definitivos do personagem:** criar, comprar ou usar material livre, sempre com a licença registrada.
- **Licença do projeto.**

## Como registrar

Uma decisão técnica nova recebe o próximo número e traz motivo, alternativas e limites conhecidos. Uma decisão substituída não é apagada: recebe a indicação de qual a substituiu.
