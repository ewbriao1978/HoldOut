# Sistemas de gameplay

**Implementados:** andar, correr, pular, stamina e câmera (Fase 5A); agachar e rastejar (Fase 5B); pegar itens (Fase 5C); vida e primeiros bichos (Fase 7); sede e fome (Fase 8A); salvamento (Fase 9); dia, noite e chuva (Fase 10); bolsa, garrafa e destroços (Fase 11); estados do corpo e curativos (Fase 12). Os demais são intenção. As partes marcadas como **planejado** foram aprovadas em 31/12/2026, ainda sem código; os números são iniciais, a ajustar jogando. A ordem de construção está em [ROADMAP.md](ROADMAP.md).

Legenda: **definido** foi pedido ou aprovado pelo Eduardo; **proposta** aguarda aprovação ou ajuste em teste.

## Movimento

**Definido:** o personagem deve parecer e se mover como um ser humano. Ele anda, corre, pula, se abaixa e rasteja. Só pula se tiver stamina.

**Proposta de valores iniciais:**

| Postura | Velocidade | Pulo | Stamina |
|---|---|---|---|
| Andar | 1,5 m/s | Sim | Recupera |
| Correr | 4,5 m/s | Sim | Gasta 6/s |
| Agachado | 1,0 m/s | Não; o botão levanta | Recupera |
| Rastejando | 0,45 m/s | Não; o botão levanta | Recupera pela metade |

**Proposta de comportamento:**

- aceleração, frenagem e giro do corpo graduais;
- braços soltos: ao andar, quase retos, dobrando pouco à frente; ao correr, cotovelos perto de 90° e mãos do quadril ao peito;
- pulo baixo, de cerca de 0,5 m, em cinco fases: agacha com os braços para trás (0,1 s), estica o corpo, encolhe as pernas no ponto mais alto, estende-as e amortece com os joelhos dobrados;
- subidas reduzem a velocidade, e raízes e degraus de até 30 cm não travam o personagem; em ladeiras e barrancos, a subida é contínua;
- o colisor acompanha a postura: 1,76 m em pé, 1,20 m agachado e 0,56 m rastejando.

### Andar na água

- A velocidade cai com a profundidade, até a metade com 30 cm de água. Vale para andar e correr.
- Na água com mais de 8 cm não se rasteja: aparece o aviso `WARNING_NO_CRAWL_IN_WATER`. Quem chega rastejando se levanta antes de molhar o rosto.
- Pular e pegar itens funcionam normalmente. Não há nado.

Os valores ficam em `resources/configuration/player_wading.tres`.

### Agachar e rastejar

| Ação | Teclado | Controle |
|---|---|---|
| Agachar ou levantar | C ou Ctrl | B |
| Rastejar ou levantar | Z | Cruz direcional, para baixo |
| Levantar | Espaço | A |

- **Levantar exige espaço.** Sob um teto baixo, quem rasteja se ergue só até agachar. Se nem isso couber, o jogo mostra o aviso `WARNING_NO_ROOM`.
- **Deitar também exige espaço** à frente, para a cabeça, e atrás, para as pernas.
- **As pernas não atravessam paredes nem troncos.** Ao recuar, ele para antes. Ao girar perto de um obstáculo, avança em arco até haver espaço.
- **Rastejando, o corpo só avança para onde aponta** e gira devagar. Pedir para trás faz recuar sem girar.
- Deitar e se erguer do chão leva 0,9 s, sem andar. Quem deita correndo ainda desliza um pouco.
- Rastejando, passa sobre raízes e degraus de até 15 cm. Ao cair de uma borda, deixa de rastejar.
- Correr não tem efeito enquanto estiver abaixado.

## Stamina

**Definido:** o pulo exige stamina, e o jogo avisa quando falta força.

**Proposta de valores iniciais:**

| Regra | Valor |
|---|---|
| Máximo | 100 |
| Custo do pulo | 20 |
| Recuperação | 15/s, a partir de 1 s após o esforço |
| Retorno à corrida depois de zerar | 25 |

**Definido em 30/12/2026:** descansado e alimentado, o personagem corre por cerca de 17 s, o dobro de antes. Na fase de sobrevivência, a fome e a fraqueza reduzirão esse fôlego aos poucos.

O último valor evita que a corrida ligue e desligue sem parar quando a stamina está no fim.

### Aviso de falta de força (proposta)

O comando de pulo nunca falha em silêncio:

1. **Antes do limite:** respiração ofegante e postura cansada.
2. **Ao tentar sem força:** o personagem flexiona os joelhos, mas não sai do chão.
3. **Na interface:** a barra pulsa e aparece um texto, pela chave `WARNING_TOO_TIRED_TO_JUMP`.

O aviso não depende só de cor nem só de som. No ar, o comando é ignorado sem aviso, porque não é falta de força.

Os valores ficam em `resources/configuration/`, editáveis no Inspector.

## Câmera

**Definido:** terceira pessoa, com referência em Tomb Raider, inclusive ao pegar itens.

**Aprovado:** seguir os jogos modernos da série, com câmera livre, atrás do personagem e levemente sobre o ombro. A referência vale para câmera e interação, não para acrobacias.

- distância de 3 m, que diminui perto de obstáculos;
- colide com troncos, rochas e paredes;
- acompanha a altura da postura;
- aproxima-se ao pegar um item;
- ignora folhas e plantas baixas, e a folhagem que cobre o personagem fica vazada;
- depois de um obstáculo, afasta-se aos poucos.

## Interação e coleta

**Definido:** o personagem pega itens no cenário.

**Como funciona:**

1. **Escolha.** O jogo destaca um item por vez, até 1,3 m, considerando a distância e o olhar da câmera. O item precisa estar na tela. O destacado é sempre o que será pego.
2. **Obstáculos.** Nada sólido pode ficar entre o item e os olhos, nem entre ele e o ombro.
3. **Aproximação.** Ao apertar E, o personagem dá um passo até a distância certa e se vira para o item.
4. **Coleta.** A mão chega ao item, ele passa para a mão e vai para a bolsa, em 1,2 s. Outros comandos esperam.
5. **Desistência.** Se algo entrar no caminho, a coleta para com o aviso `WARNING_OUT_OF_REACH`.

| Situação | Altura do item |
|---|---|
| Em pé, abaixando-se | Até 0,85 m |
| Em pé, à frente | De 0,85 a 1,30 m |
| Em pé, no alto | De 1,30 a 1,75 m |
| Agachado | Até 0,90 m |
| Rastejando, só à frente | Até 0,35 m |

Os valores ficam em `resources/configuration/player_interaction.tres`.

## Inventário

**Implementado (Fase 11):**

- **Bolsos** com 4 espaços; a **mochila** do Oswaldo, achada perto do avião, leva a 10. Ela fica nas costas, não ocupa espaço nem se larga.
- **E, toque curto,** guarda; **E, segurando,** come na hora. Bolsa cheia: o item fica, e a tela explica a troca.
- **Faixa de itens,** sempre na tela: a garrafa em **1**, o kit em **2** e o resto a partir de **3**. Rola para o lado quando passa do tamanho. Escolhida pelo Eduardo entre três propostas.

| Comando | O que faz |
|---|---|
| Números | Usam o item direto; em **1**, segurar enche a garrafa |
| Roda e **E** (ou clique esquerdo) | A roda escolhe; E usa, até 6 s depois. Uma frase sobre o item diz o que E fará. Usado, o item se solta, e E volta a servir para o mundo |
| **G** | Abaixa-se e larga todos os iguais do item escolhido na roda, sob o cursor ou na bolsa aberta. Diante de um item que não cabia, troca. Os itens de história não se largam. No controle, por enquanto, só pelo botão Largar da ficha |
| **Tab,** segurando | Mostra o cursor, e Arthur continua andando. E ou o clique esquerdo usa o item sob o cursor; o direito abre a ficha, com encher, largar e a carta |
| **I** ou o controle | As setas percorrem os itens, com a ficha aberta, e E usa. Arthur fica parado, e um golpe fecha |

**Todo item responde.** Comida, garrafa, tecido e kit têm o uso de sempre. Isqueiro, galho e dinheiro acendem a fogueira, e a folha faz a cama. Os demais, Arthur só examina.

- **1** bebe um gole da garrafa, até andando. **Segurar 1** enche: no igarapé, em 4 s; na chuva, a céu aberto, em 7 s, parado.
- A garrafa fica perto dos destroços, com 2 dos 3 goles.
- O que é largado continua no lugar, com a mesma água.
- **Mala:** 3 tecidos, a carta, a chave e 5 maços de dinheiro. **Rádio:** um fio e uma chapa. Arthur leva o que couber, e o resto espera.
- Com mais de três quartos cheios, correr gasta 25% mais fôlego.

**Proposta, a ajustar jogando:** 15,5 de água por gole, 3 tecidos e 5 maços por espaço, a água inicial da garrafa e os tempos. Ficam em `resources/configuration/player_inventory.tres` e `resources/items/`.

Pedra, galho, dinheiro e peças do rádio já podem ser guardados. O galho e o dinheiro servem ao fogo; os outros ainda não têm uso.

**Planejado.** As tabelas abaixo são o desenho completo.

| Tamanho | Ocupa |
|---|---|
| Pequeno | 1 espaço; iguais se juntam: 5 frutas, 3 pedras ou 3 galhos |
| Médio | 2 espaços |
| Grande | As duas mãos; não dá para correr |
| De história (carta, celular, diário) | Nada |

| Capacidade | Espaços | Capítulo |
|---|---|---|
| Bolsos | 4 | 1 |
| Mochila do Oswaldo | 10 | 1 |
| Mochila reforçada (a rever) | 12 | 3 |
| Mochila e bolsa de fibras | 16 | 4 |
| Guardados no abrigo | 20, à parte | — |

- Uma mão livre segura o que está em uso.
- Quatro atalhos servem à emergência: garrafa (pronto), kit, luz e o que está na mão.

| Item | Tamanho | Onde | Uso |
|---|---|---|---|
| Garrafa | Médio | Destroços | 3 goles, cerca de 14 min de água; enche no igarapé ou na chuva |
| Kit de primeiros socorros | Médio | Cabine | 3 usos: curativo, ou corta metade do veneno restante |
| Isqueiro | Pequeno | Casaco do piloto | 15 chamas; molhado, falha por um tempo |
| Canivete | Pequeno | Cabine, escondido | Cortar cipó, tecido e jacitara |
| Lanterna | Pequeno | Região 2 | 20 min de pilha |
| Fio e chapa do rádio | Pequeno | Rádio destruído | Amarrar; refletir luz |
| Cuia | Médio (proposta) | Região 3 | 2 goles; derrama se ele correr |

**A mala** é grande e fica nos destroços. Tem 3 tecidos, maços de dinheiro que acendem 5 fogos, a carta de Emanuelle e a chave do apartamento.

## Fabricação

**Planejado.** **Fora do jogo por enquanto,** salvo curativo, fogueira, tocha e cama, que já existem. São nove objetos, e só nove. Sem bancada, pontos ou níveis: leva de 3 a 6 segundos, sem pausar. A ideia surge ao examinar o material e vai para o diário. A primeira vez demora o dobro.

| Objeto | Feito com | O que abre |
|---|---|---|
| Curativo | 1 tecido | Aliviar a dor e ajudar a recuperação |
| Lasca de pedra | 2 pedras | Cortar cipó e tecido, 10 vezes |
| Fogueira | 3 galhos, algo seco e uma chama | Ferver, assar, secar, afastar bichos |
| Tocha | 1 galho e algo seco (dinheiro ou folha), junto de uma fogueira acesa | Atravessar o túnel, onde sem ela não se avança, e afastar cobras e aranhas a 2,6 m, por 4 min. A chuva e rastejar a apagam; o isqueiro a acende de novo |
| Cama de folhas | 4 folhas de palmeira | Dormir bem; salva se estiver em abrigo ou sob a cobertura |
| Cobertura simples | 4 galhos e 4 folhas | Abrigo em qualquer lugar |
| Linha de pesca | Fio do rádio e 1 espinho | Pescar traíra |
| Bolsa de fibras | 6 fibras e o furador de osso | Mais 4 espaços |
| Espelho de sinal | Vidro do celular ou chapa do rádio | Sinalizar ao longe |

- O improvisado gasta; o encontrado (canivete, facão, lata, furador) não quebra.
- Cada galho dá 3 min de fogo, até 15. A chuva apaga, menos sob abrigo.

## Fogo e sono

**Implementado (Fase 13):**

- **Fogueira:** 3 galhos, algo seco (um maço de dinheiro ou uma folha de palmeira) e o isqueiro. Escolher o isqueiro ou o galho e apertar E; ou o botão na ficha.
- O **isqueiro** está no casaco do piloto. Não ocupa espaço, não acaba e não se perde.
- Cada galho dá 3 min de fogo, até 15. **E** põe mais um ou reacende.
- O fogo seca e tira o frio a menos de 1,8 m, ajuda até 4,5 m e afasta cobras e aranhas. A chuva direta o apaga em 25 s; sob a pedra, ele resiste.
- **Cama:** 4 folhas de palmeira, com E na folha ou pelo botão na ficha.
- **Dormir:** com E na cama. À noite, sempre; de dia, só com sono (16 min acordado) ou sob um teto. Com uma fogueira acesa a menos de 4,5 m, um bicho por perto também não impede. A noite passa em cerca de 8 s, e ele acorda às 6h30, descansado. Chuva, sede, fome ou um golpe acordam antes, e aí a noite não conta para o objetivo.
- **Lugares marcados:** no abrigo, com o item escolhido na roda (isqueiro, galho ou dinheiro para a fogueira; folha para a cama) e a até 2 m, um vidro pulsa devagar no chão, redondo para a fogueira e retangular, do tamanho da cama, para ela. E leva Arthur até ele e constrói; se faltar material, a tela diz quanto. Com a marca à vista, a escolha na roda não se desfaz. Sem item escolhido, o chão fica limpo. Fora do abrigo, constrói-se onde couber.
- **Lugar:** nada se constrói sobre o que já existe. Se não couber à frente, ele procura dos lados; sob um teto, prefere ficar sob ele.
- Chuva, sede, fome ou um golpe o acordam antes. Ele não dorme envenenado, com perigo por perto, na chuva, nem sem água ou comida nenhuma.
- Ao acordar em lugar coberto, o jogo salva. A morte devolve também a fogueira e a cama.

Os valores ficam em `resources/camp/` e `resources/configuration/player_condition.tres`. Itens largados no abrigo continuam lá: por isso, os "guardados do abrigo" não foram feitos.

## Tempo e chuva

**Implementado (Fase 10):**

- Um dia dura 40,8 min reais: 27,2 de luz, das 6 h às 18 h, e 13,6 de noite.
- Um novo jogo começa às 8 h, no fim da tempestade: chuva fraca por 75 s. A primeira noite chega 27 min depois.
- A chuva dura de 3 a 8 min reais, com 15 a 28 de pausa antes do aviso seguinte. A força varia a cada vez.
- Ela avisa de 1 a 2 min antes: um trovão distante, o céu fecha, o vento cresce, os insetos se calam e Arthur comenta.
- A chuva traz névoa, molha o chão, que leva 5 min para secar, e soa mais baixa sob o abrigo.
- À noite, o luar deixa ver a trilha, mas não o que está longe. A jararaca quase some entre as folhas: é o som que avisa. Os avisos da cobra e da aranha soam acima da chuva.
- A hora e a chuva fazem parte do ponto salvo: morrer volta também no tempo.

**Proposta:** os números, a ajustar jogando. Para ver a noite logo, mude `starting_hour` para 17.5 em `resources/weather/day.tres` e escolha **Novo jogo**. Para ver a chuva logo, diminua `shortest_pause` e `longest_pause` em `weather.tres`.

A chuva enche a garrafa, a céu aberto. Ela também molha e esfria Arthur, e apaga o fogo.

## Vida e ferimentos

**Definido:** cobra e aranha tiram vida ou deixam machucado. Os valores foram aprovados em 31/12/2026, a ajustar jogando.

| Regra | Valor |
|---|---|
| Vida máxima | 100 |
| Recuperação | 0,1 por segundo (0,25 com curativo), a partir de 12 s sem ferimento nem veneno |
| Picada de jararaca | 40 na hora e 40 ao longo de 3 min; dor 50 |
| Mordida de caninana | 25 na hora, sem veneno; dor 35 |
| Mordida de aranha-golias | 10 na hora e 15 ao longo de 1 min; dor 30 |
| Logo após o golpe | 0,6 s mais lento e sem correr |

Uma picada de jararaca deixa quem estava com a vida cheia com 20. O veneno de duas se soma. **Parado por 3 s,** Arthur está em repouso, e o veneno leva o dobro do tempo, com o mesmo total. A marca de sangue fica na canela, ou no antebraço de quem rasteja, e volta com o ponto salvo; o curativo limpa o sangue. Os valores ficam em `resources/configuration/player_health.tres` e `resources/fauna/`.

## Sobrevivência

**Definido:** oito indicadores, com efeitos graduais e sinais antes do estado crítico.

| Indicador | O que representa |
|---|---|
| Saúde | Condição geral; chegar a zero causa a morte |
| Fome | Necessidade imediata de comer |
| Sede | Necessidade imediata de beber |
| Dor | Efeito de ferimentos |
| Temperatura corporal | Resultado de ambiente, chuva, vento, umidade, roupas, abrigo e fogueira |
| Stamina | Fôlego para esforços curtos |
| Reserva nutricional | Condição do organismo no longo prazo |
| Cansaço | Necessidade de dormir |

Todos já estão no jogo (Fases 5A, 7, 8A e 12), menos o diário e o sono.

### Sede e fome

**Implementado (Fase 8A). Proposta:** todos os valores, a ajustar jogando.

| Regra | Sede | Fome |
|---|---|---|
| Começa com | 65 de 100 | 75 de 100 |
| De cheia a vazia | 40 min | 90 min |
| Correndo, cai | 2 vezes mais depressa | 1,5 vez |
| Primeiro aviso | Abaixo de 40 | Abaixo de 40 |
| Aviso grave e postura abatida | Abaixo de 15 | Abaixo de 15 |
| Vazia | Tira 0,17 de vida por segundo (cerca de 10 min) | Gasta a reserva; sem ela, tira 0,08 de vida por segundo |

- **Beber:** E, de pé ou agachado, com a água à frente. Três goles de 12, em pouco mais de 4 s. Um golpe interrompe. Um item ao alcance tem preferência.
- **Comer:** na hora ou da bolsa. O taperebá dá 18 de comida e 5 de água. Sem fome, o personagem recusa e a fruta fica.
- As frutas não voltam a nascer. Vazias, a sede e a fome impedem a recuperação da vida.

Os valores ficam em `player_thirst.tres`, `player_hunger.tres` e `player_drink.tres`, em `resources/configuration/`, e na fruta, em `resources/items/tapereba.tres`.

### Grupos e efeitos

**Implementado (Fase 12).** O veneno não é um indicador: é um efeito sobre a saúde.

| Grupo | Indicadores | Como aparecem |
|---|---|---|
| Imediato | Saúde, sede, fome, stamina | Barras |
| Condição | Dor, temperatura, cansaço | Ícone, só quando há problema |
| Longo prazo | Reserva nutricional | Sem barra: um aviso e a postura; o diário virá depois |

- **Dor:** vem de golpes. Reduz o passo em até 35% e a volta do fôlego em até metade, e ele manca. Passa 3 por minuto; em repouso, 9; com curativo, o dobro.
- **Umidade:** 1 min de chuva forte encharca, e atravessar o igarapé molha até a altura da água. Seca em 10 min, ou 6 sob um teto.
- **Temperatura:** três estados. O frio, de estar molhado à noite, dá 1,5 vez mais fome; o calor, do sol do meio-dia na clareira e no mirante, 1,4 vez mais sede. A copa dá sombra no resto da mata. Sozinha, não mata.
- **Cansaço:** os sinais começam ao anoitecer do primeiro dia. Sem dormir, o fôlego máximo cai até 60% em mais 72 min. Arthur nunca desmaia. Dormir em uma cama tira o cansaço.
- **Reserva nutricional:** por dia, sobe 8 com a fome acima de 40; cai 10 abaixo disso, 25 abaixo de 15 e 50 com a fome zerada. Abaixo de 40, o fôlego máximo começa a cair; vazia, fica em 70%.
- **Cansaço e reserva não se somam:** vale o pior dos dois. **Proposta.**

Os valores ficam em `resources/configuration/player_condition.tres`.

### Curativos

**Implementado (Fase 12):**

| Item | Efeito |
|---|---|
| Tecido | Tira 40 de dor e acelera a recuperação por 4 min |
| Kit, 3 usos | Com veneno, corta metade do que resta; sem, tira 60 de dor e acelera a recuperação |

- Arthur enrola uma faixa no antebraço esquerdo, em pé, agachado ou deitado. Ela fica à vista enquanto o curativo valer ou houver veneno tratado.
- Leva 4,5 s, parado. Um golpe interrompe, sem gastar nada; um golpe novo desfaz o curativo.
- Sem ferimento, Arthur recusa.
- O kit fica no chão, entre a clareira e a cabine, e ocupa 2 espaços. **2** é o atalho dele.

### Simulação

O `test_condition.gd` vive vários dias com as mesmas classes do jogo, sem picadas, frio nem sono. Resultado de 31/12/2026:

| Jeito de viver | Resultado |
|---|---|
| 3 frutas por dia, com água | Chega ao fim do quinto dia estável, com a reserva cheia |
| 1 fruta por dia, com água | Chega ao fim do quinto dia com a reserva vazia, 70% do fôlego e a vida em 63 |
| Sem beber | Morre em cerca de 36 min |
| Sem comer | Morre no quarto dia |

A primeira região tem só 6 frutas, que ainda não voltam a nascer: dão para cerca de dois dias. Falta jogar.

Repouso torna o veneno mais lento. É uma regra do jogo, não orientação médica: na vida real, o tratamento é soro em hospital.

Conceitos que não podem ser confundidos:

- **Fome e reserva nutricional.** Comer resolve a fome na hora. A reserva só cai com alimentação ruim prolongada e reduz aos poucos a força, a stamina máxima e a recuperação.
- **Stamina e cansaço.** A stamina volta em segundos. O cansaço só diminui com descanso.
- **Dormir** não causa perda muscular.

## Alimentos e plantas

**Planejado**, salvo o taperebá, que já existe. São 8 pontos de frutas por região, e elas voltam a nascer em 3 dias de jogo.

| Alimento | Papel |
|---|---|
| Taperebá | A primeira fruta que ele reconhece |
| Ingá | Comum; mata pouco a fome |
| Cupuaçu | Raro; alimenta muito |
| Buriti | No alagado; rende mais depois de ficar de molho |
| Castanha-do-pará | Rara; precisa de pedra para abrir |
| Traíra | Pescada; sempre assada |

- **Cogumelos fictícios,** para ninguém usar o jogo como guia: o leque claro alimenta, o chapéu branco faz mal, e a taça vermelha é só uma descoberta. A abertura avisa que o jogo não é um guia de sobrevivência.
- **Provar um pouco** causa um quarto do efeito, bom ou ruim.
- **Intoxicação:** começa em 1 a 2 min, tira até 15 de vida e 25 de água em 3 min e nunca mata quem está bem.
- **Água:** a do igarapé é segura, confirmado pelo Eduardo em 31/12/2026; a parada, no buritizal, só fervida. Achar uma fonte, portanto, não basta: Arthur aprende a distinguir.
- Arthur pesca, mas não caça.

| Planta | Efeito |
|---|---|
| Jacitara | 2 de vida ao correr por ela; nada se passar devagar ou cortar |
| Palmeira de espinho | 5 de vida ao cair ou se apoiar nela |
| Comigo-ninguém-pode | Mastigar impede de comer por 2 min |
| Dormideira | Não fere; folhas fechadas indicam que algo passou |

## Fauna

**Definido:** comportamento naturalista misto. Alguns animais evitam o jogador, outros só podem ser observados. **Desde 31/12/2026, cobras e aranhas são inimigas;** os demais não existem para atacar.

**Implementado (Fase 7):**

| Bicho | Percebe a | O que faz | Perigo |
|---|---|---|---|
| Jararaca | 3,4 m | Arma o bote em S e vibra a cauda. Ataca a menos de 1,6 m, após 0,6 s de aviso; o corpo avança com o bote. Depois do bote certeiro, ou do segundo que errar, foge e mais tarde volta ao seu canto. | Alto |
| Aranha-golias | 2,4 m | Ergue as patas e chia. Morde a menos de 0,75 m, após 1 s de aviso, e se esconde na toca. | Baixo |
| Macaco-prego | 8 m | Grita, corre e sobe no tronco. Desce quando o perigo passa. | Nenhum |
| Araracanga | 9,5 m | Grita e voa para outro poleiro. | Nenhum |
| Caninana | 2,8 m | Passeia até 4 m do seu canto e foge depressa. Alcançada a menos de 1,4 m, para e morde. Não tem veneno. | Médio |
| Libélulas, borboletas e vaga-lumes | 0,8 a 1,6 m | Voam em bandos e se desviam. | Nenhum |

**Hora e tempo (ajuste de 31/12/2026, pedido pelo Eduardo):**

| Bicho | Dia seco | Chuva | Noite |
|---|---|---|---|
| Araracanga | Pousada; às vezes, um rasante inofensivo | Voa e se esconde na mata | Escondida |
| Macaco-prego | No chão, à procura de comida | Na árvore | Na árvore |
| Jararaca | Enrolada | Rasteja até 2,5 m do seu canto; junto à trilha, 0,6 m | Rasteja |
| Aranha-golias | Perto da toca | Igual | Igual |
| Caninana | Passeia | Enrolada | Enrolada |
| Libélulas e borboletas | Voam | Somem | Somem |
| Vaga-lumes | Somem | Somem | Voam |

Cada arara dá um rasante a cada 2,5 a 7 min, e só com o caminho livre de troncos. A área tem 6 araras, 18 macacos, 10 jararacas, 5 caninanas, 3 golias e 36 bandos de insetos.

Cinco jararacas moram a pouco mais de 2 m da trilha: quem passa ouve e vê o aviso, mas fica fora do bote. Nenhuma fica perto dos lugares que salvam.

Hoje, nenhum bicho persegue o personagem. No canto de cada um, a trilha fica fora do alcance: quem a segue pode ouvir um aviso, mas não é ferido. Uma jararaca espantada pode cruzar a trilha ao fugir ou voltar; ela também avisa antes.

**Planejado:**

| Inimigo | Onde | Aviso | Dano |
|---|---|---|---|
| Jararaca | Regiões 1 e 2 | Cauda vibrando | 40 + 40 |
| Aranha-golias | Fenda e região 2 | Chiado | 10 + 15 |
| Aranha-armadeira | Região 2, à noite | Ergue as patas da frente | 15 + 30 |
| Sucuri | Região 3 | Água se mexendo | 25 a 40, até ele se soltar |

- A jararaca defende um território maior e avança alguns metros. A golias sai da toca e caça à noite.
- As três golias atuais ficam na região 1; a Fase 14 decide se permanecem ou mudam de lugar.
- O aviso antes do ataque continua obrigatório. A regra de que a trilha é segura deixa de valer, e o teste dela terá de mudar.
- **Espantar:** galho empurra, pedra distrai, fogo mantém longe. Matar é possível, arriscado e não dá recompensa.
- **Outros bichos:** a cutia denuncia castanhas, o quati rouba fruta do chão, o guariba ronca perto da mata alta, o sapo-garimpeiro é melhor não tocar, e a borboleta-azul é só para ver.

As espécies e as fontes estão em [ART_DIRECTION.md](ART_DIRECTION.md#fauna-e-flora).

## Diário de campo e enciclopédia

**Definido:** cada elemento passa por desconhecido, observado e estudado. Os dados ficam em arquivos configuráveis, e os textos, em chaves de tradução.

## Morte e salvamento

**Implementado (Fase 9):**

- Salva sozinho ao chegar ao igarapé, ao mirante e ao abrigo de pedra. "Jogo salvo" aparece no canto da tela.
- Nunca salva em perigo: envenenado, logo após um golpe ou a menos de 6 m de uma cobra ou aranha. Também espera ele ficar de pé e livre. Se o perigo passar enquanto ele estiver no lugar, salva.
- No mesmo lugar, só salva de novo depois de 60 s e de ele sair e voltar. Quem acabou de voltar a um ponto não precisa sair.
- A morte mostra a causa e, após 5 s, volta ao último ponto: lugar, vida, água, comida, bolsa e itens daquele momento. O fôlego volta cheio. O que foi pego depois reaparece no mapa.
- Cada valor volta com pelo menos 30. **Proposta:** a vida entrou nessa regra, que foi aprovada só para água e comida.
- Ao abrir o jogo, uma pergunta: **Continuar** ou **Novo jogo**. É provisória, até existir um menu. O jogo antigo só é substituído quando o novo salvar pela primeira vez.
- Guarda os três últimos pontos. Um arquivo estragado é ignorado, com aviso, e o anterior assume.
- **O que Arthur descobriu não se perde na morte:** os lugares achados e o rádio examinado. O que ele fez, como a fogueira, volta ao ponto.
- Fechar o jogo não salva: ele recomeça do último ponto. Isso vale também para as descobertas, salvo se ele morreu depois delas.

**Planejado:** salvar ao chegar a uma região e em momentos da história; guardar o diário. O diário não se perde na morte.

**Definido:** a morte mostra a causa e volta ao último salvamento válido. Um salvamento corrompido ou incompleto não é considerado válido.
