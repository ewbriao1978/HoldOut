# Histórico de mudanças

As versões seguem o formato `MAIOR.MENOR.CORREÇÃO`.

## Não lançado

### Adicionado

- Definições dos objetivos do capítulo 1, com textos em português e inglês e um teste próprio. O título do atual fica no canto da tela; os detalhes e o que acabou de ser feito aparecem por 12 s, e Tab ou a bolsa os trazem de volta.
- `ObjectiveManager`: guarda o que Arthur sabe e o que fez, e calcula o estado de cada objetivo. Já acompanha a mala, o rádio, a água, a fogueira, o sono e os lugares achados.
- Os objetivos entram no ponto salvo. Na morte, o que Arthur descobriu fica, e o que ele fez volta. Jogos salvos antes continuam abrindo.
- **G** larga o item escolhido na roda, sob o cursor ou na bolsa aberta. Com a bolsa cheia diante de um item, G troca um pelo outro, e a tela explica como.
- Relógio analógico discreto no canto inferior direito, com um só ponteiro: a metade de cima tem o sol, e a de baixo, a lua, em relevo.
- Seis roupas da mala, vermelhas e brancas, a uns 20 m uma da outra: a próxima só se avista alguns passos depois da anterior.
- Mochila de lona do Oswaldo, perto do avião: é o primeiro objetivo. Arthur a carrega nas costas, e o espaço passa de 4 para 10.
- Objetivos do casaco (onde está o isqueiro), da fogueira e da primeira noite no abrigo, com o material e os comandos.
- Dormir com E na cama: a noite passa acelerada, com o relógio girando, até o dia clarear. Sob um teto, a qualquer hora.
- Ao amanhecer, uma nova missão: subir à elevação do oeste.
- Segunda missão, "Alguém passou aqui", parte 2A: um avião de busca passa longe e some; o segundo pedaço da carta de Emanuelle; sete cortes de facão igarapé acima; e uma fenda escura junto da nascente, longe do abrigo, com duas aranhas-golias. Atrás dela há um túnel até a região 2.
- Etapa 2B-1, a travessia: a fenda vira um túnel de uns 100 m, com cinco curvas e breu total no meio. Só se avança com a tocha acesa; se ela se apagar, Arthur dá no máximo um passo às cegas, mas pode voltar.
- Região 2 provisória, um mapa de teste pequeno, do outro lado do túnel. A troca acontece no escuro, sem tela de carregamento. É só ida: antes do degrau, Arthur avisa e o jogo salva.
- O ponto salvo guarda a região. Jogos salvos antes abrem na região 1.
- Objetivo novo: achar a saída do túnel.
- Avião de busca bimotor, com pintura própria: passa devagar sobre a clareira do acidente e volta se Arthur não olhar.
- Cipós pela mata: enrolados nos troncos, pendentes e de uma árvore a outra. Na fenda, uma cortina com folhas na boca e raízes pelas paredes.
- Árvores, galhos, cipós e cobras desenhados do lado certo. Antes, só o lado de dentro aparecia, e os troncos pareciam ocos.
- Tocha: um galho e algo seco, junto da fogueira acesa. Dura 4 minutos, ilumina e afasta cobras e aranhas; a chuva a apaga.
- Abrigo de pedra 1 m mais fundo e cama de 0,9 m por 2 m. Arthur dorme de costas.
- Cobras dão bote: a jararaca alcança 1,6 m e avisa por menos tempo; a picada tira 40 na hora e 40 pelo veneno. A caninana morde quem a persegue.
- Dia e noite 15% mais curtos: 27,2 min de luz e 13,6 de noite.
- Mais insetos: 36 bandos em vez de 24, e mais deles em cada bando.
- O "mirante" passa a se chamar elevação do oeste nos objetivos.
- Lugares próprios no abrigo: a fogueira em um canto, a cama junto à parede. A marca é um vidro no chão que pulsa devagar, redondo para a fogueira e retangular para a cama: só aparece com o item escolhido na roda (isqueiro, galho ou folha) e a até 2 m. E leva Arthur até ali e constrói.
- Gesto de construir: ele põe galho por galho, ou folha por folha, com as duas mãos, e risca o isqueiro no fim. Antes, a mão girava no ar.
- Gesto de largar: ele se abaixa e põe o item no chão.

### Corrigido

- Ao cuidar de um ferimento, a caixa do kit atravessava o corpo. Agora Arthur ergue o braço esquerdo e o enrola com uma faixa, sem o kit na mão. A faixa fica no braço enquanto o curativo valer.
- A cama podia ser feita em cima da fogueira, ou a fogueira sobre a cama. Agora ficam lado a lado e, no abrigo, sob o teto. Em um jogo salvo, as do abrigo vão para os lugares marcados.
- O comando de dormir piscava, sumia junto da parede ou terminava em "fora de alcance". Agora vale de qualquer lado e em cima da cama, mesmo com um item escolhido.
- Garrafa e kit enchiam os bolsos, e a mala parecia não abrir. Agora a mochila vem antes, e sem ela a tela manda procurá-la.
- A dica do item escolhido não cobre mais as mensagens.

### Alterado

- Os textos dos objetivos dizem para onde ir.
- A trouxa de tecidos saiu: a mochila ocupa o lugar dela. Quem tinha a trouxa em um jogo salvo passa a ter a mochila.
- Documentos: o jogo terá cinco capítulos em cinco regiões. A proposta de um jogo inteiro na região 1 foi retirada.

## 0.15.1 (31/12/2026)

Ajustes depois que o Eduardo jogou por 10 minutos.

### Corrigido

- Subir morros e barrancos é contínuo: a rotina de degraus confundia ladeira com quina e fazia o personagem saltitar. O relevo não mudou.
- Encostado em um tronco ou na lateral de uma pedra, ele não sobe e cai mais sem parar.

### Alterado

- Todo item da faixa responde: a roda escolhe, e **E** (ou o clique) usa. O isqueiro, o galho e o dinheiro acendem a fogueira, a folha faz a cama, e o que ainda não tem uso é examinado. A tela mostra o que E fará e quanto material falta.
- O isqueiro tem número na faixa. A escolha vale por 6 s e se solta depois do uso.
- Mais jararacas (10) e macacos (18), alguns ao lado da trilha. De longe, os ossos são refeitos menos vezes por segundo.

### Adicionado

- Caninana: cobra grande, preta e amarela, sem veneno, que passeia de dia e foge.
- Insetos: libélulas no igarapé, borboletas-azuis e amarelas de dia, vaga-lumes à noite. Somem na chuva.

## 0.15.0 (31/12/2026)

### Adicionado

- Fogueira (Fase 13): 3 galhos, algo seco e o isqueiro, que está no casaco do piloto. Aquece, seca a roupa, clareia e afasta cobras e aranhas. Cada galho dá 3 min, e a chuva direta a apaga.
- Cama com 4 folhas de palmeira, e dormir até amanhecer. O jogo salva ao acordar em lugar coberto.
- 20 galhos e 16 folhas espalhados pela área, com reforço perto do abrigo.
- Teste `test_camp.gd`, que passa uma noite inteira só com o que se acha no mapa.

### Alterado

- Alcance reduzido a pedido do Eduardo: tocha, cobertura, cipó, lasca e canivete ficaram de fora.

## 0.14.0 (31/12/2026)

### Adicionado

- Estados do corpo (Fase 12): dor, umidade, frio, calor, cansaço e reserva nutricional.
- Curativo com um tecido e kit de primeiros socorros com 3 usos, perto da cabine.
- Abertura de um jogo novo: prólogo na voz de Arthur e despertar de 5 s depois da queda.
- Sinais: ícones, passo manco, tremor, roupa escurecida pela água, gemido, tremor de dentes e bocejo. Os sons são provisórios.
- Teste `test_condition.gd`, que simula vários dias com as classes do jogo.

### Alterado

- Valores aprovados: sede de 40 min, fome de 90 min, recuperação da vida mais lenta e veneno mais forte.
- Sem comida, o corpo gasta a reserva; só depois a vida cai.
- Em repouso, o veneno age mais devagar.
- Morrer não cura: dor, marcas, umidade e cansaço do ponto salvo voltam. Pontos antigos continuam valendo.
- Bichos seguem o tempo: na chuva e à noite, araras se escondem, macacos sobem e jararacas rastejam. De dia, há mais bichos perto da clareira, e as araras dão rasantes esporádicos.
- A bolsa virou uma faixa de lona sempre na tela, com rolagem, clique do mouse, roda e números. O botão direito abre a ficha do item.
- Ao beber, a garrafa encosta na boca, sem a tampa.
- Cada gole da garrafa dá 11,7 de água, para manter os 14 min por garrafa cheia.

## 0.13.0 (31/12/2026)

### Adicionado

- Bolsa (Fase 11): 4 espaços nos bolsos e 8 com a trouxa, feita de 2 tecidos.
- Garrafa: beber em qualquer lugar e encher no igarapé ou na chuva.
- Mala e rádio do avião para revistar. Itens novos: tecido, dinheiro, carta, chave, fio e chapa.
- Comer da bolsa, largar itens e encontrá-los no mesmo lugar.
- A bolsa, o que foi largado e o que resta na mala e no rádio entram no ponto salvo. Pontos antigos continuam valendo.
- Ícones dos itens, gerados por `tools/build_item_icons.gd`, e o teste `test_inventory.gd`.

### Alterado

- Diante de comida, tocar E guarda; segurar E come.
- A garrafa saiu do abrigo de pedra e foi para perto dos destroços. No abrigo há um galho seco.
- Com a bolsa quase cheia, correr gasta 25% mais fôlego.

## 0.12.0 (31/12/2026)

### Adicionado

- Dia e noite (Fase 10), com amanhecer, entardecer, lua e estrelas.
- Chuva com aviso, gotas, respingos, anéis na água, chão molhado e névoa.
- Sons provisórios de chuva, vento, trovão e insetos da noite.
- A hora e a chuva entram no ponto salvo. Pontos da versão anterior continuam valendo.
- Condições no benchmark: hora e chuva.
- Teste `test_weather.gd`.

### Alterado

- O jogo começa às 8 h, no fim da tempestade do acidente.

## 0.11.0 (31/12/2026)

### Adicionado

- Salvamento automático (Fase 9) ao chegar ao igarapé, ao mirante e ao abrigo de pedra, só quando não há perigo.
- Três últimos pontos em disco, com proteção contra arquivos estragados.
- Pergunta ao abrir o jogo: continuar ou começar de novo.
- Teste `test_save.gd`.

### Alterado

- A morte volta ao último ponto salvo, com o estado e os itens daquele momento, e não mais à clareira com tudo cheio.

### Corrigido

- O destaque de um item continuava aceso se o personagem morresse perto dele.

### Documentação

- Planejamento da experiência: história, sistemas, regiões e finais.

## 0.10.0 (31/12/2026)

### Adicionado

- Sede e fome (Fase 8A), com barras, avisos em três níveis e postura abatida antes de a vida cair.
- Beber com a mão em qualquer água ao alcance.
- Taperebá: seis pontos com frutas caídas, que se comem na hora.
- Morte por desidratação e por fome, com a causa na tela.
- Teste `test_needs.gd`.

### Corrigido

- O abalo depois de uma picada durava um quadro, em vez de 0,6 s.
- A vida voltava a subir assim que o veneno passava, sem a espera de 12 s.
- Morrer durante uma coleta deixava o personagem preso a ela na volta.

## 0.9.0 (31/12/2026)

### Adicionado

- Primeiros bichos (Fase 7): jararaca, aranha-golias, macaco-prego e araracanga, três de cada, com modelos, movimentos e sons próprios.
- A jararaca e a aranha avisam antes de atacar e ferem quem insiste. O macaco e a arara só fogem.
- Vida do personagem: ferimentos, veneno, recuperação lenta, marca de sangue no lugar da picada e barra na tela.
- Morte com a causa na tela e volta à clareira. É provisório, até existir salvamento.
- Quatro árvores mortas, que servem de poleiro.
- Testes `test_health.gd` e `test_fauna.gd`.

### Alterado

- Rosto novo: cabeça em malha própria, com pálpebras, lábios, nariz e orelhas esculpidos, olhos com íris e textura só dela, de 2048 pixels.
- Cabelo, barba, sobrancelhas e cílios em fios, no lugar dos blocos lisos.
- Arranhões do acidente na face e na testa.

## 0.8.0 (30/12/2026)

### Adicionado

- Clareira do acidente (Fase 6D): monomotor inventado, sem marca nem matrícula, partido em cabine, cauda e asa, com motor exposto, cabos e chapa rasgada.
- Objetos espalhados: rádio danificado, mala com roupas, banco, porta, roda, caixote com latas, quepe e fones do piloto.
- Rasgo na mata por onde o avião veio, com troncos partidos, copas caídas e um sulco no chão.
- Queimado em volta do motor: fuligem na lataria, chão e plantas carbonizados, brasas e uma coluna de fumaça que marca a clareira de longe.
- Abrigo de pedra ao norte, com teto e espaço para ficar em pé. Ainda não tem função.
- Texturas de madeira partida, carvão, metal gasto, couro, tecido e vidro rachado.
- Ponto "Clareira" no `benchmark.gd` e verificações da queda e do abrigo no `test_place.gd`.

### Alterado

- Floresta mais densa: 1.624 árvores e 32.100 plantas baixas.
- O jogo começa olhando para o avião.
- Sombra sob o personagem mais leve.

## 0.7.0 (30/12/2026)

### Adicionado

- Igarapé com água (Fase 6C): rasa, cor de chá, com correnteza, leito de areia e seixos, reflexo das copas e ondas em volta de quem atravessa.
- A água reduz a velocidade conforme a profundidade. Nela não se rasteja, e quem chega rastejando se levanta.
- Sombra leve sob o personagem, que acompanha a postura e some no pulo.
- Rosto com mais textura: poros, rugas, marcas de expressão, manchas de sol, vasinhos e barba rala.
- `tools/benchmark.gd`: mede o desempenho em pontos fixos e confere a meta.
- O teste de fundação acusa traduções diferentes do CSV.

### Alterado

- O fôlego dura o dobro ao correr: cerca de 17 s.
- Floresta mais densa: cerca de 1.260 árvores e 24.800 plantas baixas.

### Corrigido

- A animação não alterna mais entre andar e correr em velocidades intermediárias.
- Rastejo: as pernas atravessavam paredes em até 85 cm ao deitar, recuar ou girar.
- Documentos: dimensões do terreno, diferença entre igarapé e rio, decisões desatualizadas e medições de desempenho. Os números antes atribuídos a 1920 × 1080 eram de uma janela menor.

## 0.6.0 (30/12/2026)

### Adicionado

- Floresta da primeira área (Fase 6B): 1.066 árvores e 20.800 plantas baixas, com angelim-vermelho, açaí e paxiúba.
- Troca gradual entre árvores detalhadas e simplificadas, e plantas baixas que crescem conforme a câmera chega perto.
- Colisão nos troncos, sapopemas e raízes-escora.
- Texturas do personagem: polo cinza mescla com pala preta, vivo vermelho e escudo próprio, jeans azul-escuro desbotado, pele, cabelo e botas.
- Sujeira da roupa e da pele em camada separada, ajustável em `dirt_amount`.
- Folhagem entre a câmera e o personagem fica vazada, para não escondê-lo.

### Alterado

- Sombras em 2048 pixels até 75 m, em vez de 4096 até 100 m. O jogo dobrou de velocidade na mata.
- Depois de um obstáculo, a câmera se afasta aos poucos, sem saltar a cada tronco.
- Rastejo: a perna que volta só se recolhe no fim, para as duas nunca ficarem abertas juntas, e os joelhos não encostam no chão.

## 0.5.0 (30/12/2026)

### Adicionado

- Primeira área, com 150 × 150 m (Fase 6A): colinas, mirante, leito do igarapé e limites naturais.
- Chão com folhas secas, terra e pedra, misturadas por um shader.
- Gerador do terreno e teste automático que percorre o mapa inteiro.

### Alterado

- O jogo começa na clareira da queda. A área de teste virou uma cena usada só pelos testes.
- Itens em ladeira: a altura desconta a inclinação, e o personagem se ajusta ao terreno para pegá-los.

### Corrigido

- O corpo não acompanhava o giro inicial do personagem dado na cena.
- Rastejo: os pés deslizavam 58 cm por ciclo. Agora cada pé finca, empurra e volta à frente fora do chão, e o cotovelo fica no ponto de apoio. A velocidade passou de 0,5 para 0,45 m/s.

## 0.4.0 (30/12/2026)

### Adicionado

- Pegar itens (Fase 5C): destaque, comando na tela, aproximação e coleta, em pé, agachado ou rastejando.
- Cinco animações de pegar, escolhidas pela altura do item e pela postura. A mão alcança o ponto exato com cinemática inversa.
- Três itens de teste: pedra, galho seco e garrafa d'água.
- Teste automático da coleta.

## 0.3.0 (30/12/2026)

### Adicionado

- Agachar e rastejar (Fase 5B), com animações próprias e passagem gradual entre as posturas.
- Rastejo sobre os antebraços: o cotovelo avança com o joelho oposto, uma perna empurra e a outra é arrastada.
- Colisor que acompanha a postura. O personagem só se levanta se houver espaço, e o jogo avisa quando não há.
- Recuo sem girar ao rastejar, para sair de passagens estreitas.
- Câmera que acompanha a altura do corpo.
- Duas passagens baixas na área de teste, de 1,30 m e de 70 cm.
- Teste automático das posturas.

## 0.2.0 (30/12/2026)

### Adicionado

- Personagem humano provisório: homem de meia-idade, barba curta, camisa de mangas dobradas e botas, com esqueleto e animações próprios (Fase 5A).
- Braços em cadeia: ombro, cotovelo e punho se movem com atraso, e os dedos dobram.
- Pulo em fases: agachar, impulsionar, encolher as pernas, estendê-las e amortecer.
- Andar, correr, pular e subir degraus de até 30 cm, com teclado e mouse ou controle.
- Stamina, com aviso visual, corporal e sonoro quando falta força para pular.
- Câmera em terceira pessoa sobre o ombro, que desvia de paredes.
- Área de teste com degraus, rampas, raízes, paredes, árvores e escada de pedra.
- Árvores provisórias (emergente com sapopemas e cipós, árvore de dossel e touceira de açaí) e escada de pedra com musgo, com texturas próprias.
- Suavização de serrilhado MSAA 2x.
- Testes automáticos de stamina, movimento e câmera.
- Documentação técnica, GDD e referências da região (Fase 4).

## 0.1.0 (30/12/2026)

### Adicionado

- Projeto Godot 4.8 com renderizador Forward+ e física Jolt.
- Cena inicial com chão, céu, sol, neblina e câmera fixa.
- Textos em português, com o inglês preparado e desativado.
- Testes automáticos da cena principal e das traduções.
