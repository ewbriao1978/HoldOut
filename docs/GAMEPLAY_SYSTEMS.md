# Sistemas de gameplay

**Implementados:** andar, correr, pular, stamina e câmera (Fase 5A); agachar e rastejar (Fase 5B); pegar itens (Fase 5C); vida e primeiros bichos (Fase 7); sede e fome (Fase 8A). Os demais são intenção. A ordem de construção está em [ROADMAP.md](ROADMAP.md).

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
- subidas reduzem a velocidade, e raízes e degraus de até 30 cm não travam o personagem;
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
4. **Coleta.** A mão chega ao item, ele passa para a mão e é guardado no bolso, em 1,2 s. Outros comandos esperam.
5. **Desistência.** Se algo entrar no caminho, a coleta para com o aviso `WARNING_OUT_OF_REACH`.

| Situação | Altura do item |
|---|---|
| Em pé, abaixando-se | Até 0,85 m |
| Em pé, à frente | De 0,85 a 1,30 m |
| Em pé, no alto | De 1,30 a 1,75 m |
| Agachado | Até 0,90 m |
| Rastejando, só à frente | Até 0,35 m |

Ainda não há inventário: o item pego desaparece. Os valores ficam em `resources/configuration/player_interaction.tres`.

## Vida e ferimentos

**Definido:** cobra e aranha tiram vida ou deixam machucado. **Proposta:** os valores.

| Regra | Valor |
|---|---|
| Vida máxima | 100 |
| Recuperação | 0,4 por segundo, a partir de 12 s sem ferimento nem veneno |
| Picada de jararaca | 20 na hora e 35 ao longo de 70 s |
| Mordida de aranha-golias | 10 na hora e 5 ao longo de 15 s |
| Logo após o golpe | 0,6 s mais lento e sem correr |

Uma picada sozinha não mata quem está com a vida cheia. O veneno de duas se soma. A marca de sangue fica na canela, ou no antebraço de quem rasteja, até ele morrer e voltar. Os valores ficam em `resources/configuration/player_health.tres` e `resources/fauna/`.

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

### Sede e fome

**Implementado (Fase 8A). Proposta:** todos os valores, a ajustar jogando.

| Regra | Sede | Fome |
|---|---|---|
| Começa com | 65 de 100 | 75 de 100 |
| De cheia a vazia | 30 min | 60 min |
| Correndo, cai | 2 vezes mais depressa | 1,5 vez |
| Primeiro aviso | Abaixo de 40 | Abaixo de 40 |
| Aviso grave e postura abatida | Abaixo de 15 | Abaixo de 15 |
| Vazia, tira de vida | 0,17 por segundo (cerca de 10 min) | 0,08 por segundo (cerca de 20 min) |

- **Beber:** E, de pé ou agachado, com a água à frente. Três goles de 12, em pouco mais de 4 s. Um golpe interrompe. Um item ao alcance tem preferência.
- **Comer:** sem inventário, a fruta é comida ao ser pega. O taperebá dá 18 de comida e 5 de água. Sem fome, o personagem recusa e a fruta fica.
- As frutas não voltam a nascer. Vazias, a sede e a fome impedem a recuperação da vida.

Os valores ficam em `player_thirst.tres`, `player_hunger.tres` e `player_drink.tres`, em `resources/configuration/`, e na fruta, em `resources/items/tapereba.tres`.

Conceitos que não podem ser confundidos:

- **Fome e reserva nutricional.** Comer resolve a fome na hora. A reserva só cai com alimentação ruim prolongada e reduz aos poucos a força, a stamina máxima e a recuperação.
- **Stamina e cansaço.** A stamina volta em segundos. O cansaço só diminui com descanso.
- **Dormir** não causa perda muscular.

## Fauna

**Definido:** comportamento naturalista misto. Alguns animais evitam o jogador, alguns são defensivos ou territoriais, alguns são perigosos e outros só podem ser observados. A fauna não é um conjunto de inimigos.

**Implementado (Fase 7):**

| Bicho | Percebe a | O que faz | Perigo |
|---|---|---|---|
| Jararaca | 3,4 m | Arma o bote em S e vibra a cauda. Ataca a menos de 1,05 m, após 1,2 s de aviso. Depois do bote certeiro, ou do segundo que errar, foge e mais tarde volta ao seu canto. | Alto |
| Aranha-golias | 2,4 m | Ergue as patas e chia. Morde a menos de 0,75 m, após 1 s de aviso, e se esconde na toca. | Baixo |
| Macaco-prego | 8 m | Grita, corre e sobe no tronco. Desce quando o perigo passa. | Nenhum |
| Araracanga | 9,5 m | Grita e voa para outro poleiro. | Nenhum |

Nenhum bicho persegue o personagem. No canto de cada um, a trilha fica fora do alcance: quem a segue pode ouvir um aviso, mas não é ferido. Uma jararaca espantada pode cruzar a trilha ao fugir ou voltar; ela também avisa antes.

As espécies e as fontes estão em [ART_DIRECTION.md](ART_DIRECTION.md#fauna-e-flora).

## Diário de campo e enciclopédia

**Definido:** cada elemento passa por desconhecido, observado e estudado. Os dados ficam em arquivos configuráveis, e os textos, em chaves de tradução.

## Morte e salvamento

**Provisório:** ainda não há salvamento. A morte mostra a causa e, após 5 s, o personagem volta à clareira com a vida cheia.

**Definido:** a morte mostra a causa e volta ao último salvamento válido. Um salvamento corrompido ou incompleto não é considerado válido.
