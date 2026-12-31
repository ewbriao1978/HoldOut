# Hold Out: documento de design (GDD)

Visão geral do jogo. A história e os capítulos estão em [NARRATIVE_AND_GAMEPLAY.md](NARRATIVE_AND_GAMEPLAY.md), as regras de cada sistema em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md), o visual e a região em [ART_DIRECTION.md](ART_DIRECTION.md) e as decisões em [DECISIONS.md](DECISIONS.md).

## Ficha

| Item | Definição |
|---|---|
| Nome | Hold Out (não é traduzido) |
| Tela de apresentação | Hold Out: Tumucumaque Survivor, sem exclamação; o subtítulo pode mudar em continuações |
| Duração | De 3 a 5 horas |
| Gênero | Sobrevivência, exploração e aventura |
| Plataforma inicial | Linux (Ubuntu) |
| Modo | Um jogador, offline |
| Câmera | Terceira pessoa |
| Idioma | Português brasileiro; inglês no futuro |
| Dificuldade | Realista e equilibrada |
| Desenvolvedor | Eduardo Wenzel Brião |

## Premissa

*Um homem comum aprende a ler a floresta para conseguir voltar.*

Arthur Monteverde, empresário, resolve quase tudo com dinheiro. Ele viaja de Manaus a Vitória do Jari para ver a filha, Emanuelle, médica que escolheu uma vida simples e recusa o dinheiro dele. Uma tempestade e uma pane derrubam o monomotor no meio do Tumucumaque.

O piloto morre. Arthur sobrevive, ferido, sem treinamento nenhum. O rádio e o celular estão destruídos para sempre. Ele acredita estar perto da filha, mas está muito longe.

O objetivo é sobreviver, entender o ambiente e chegar até ela.

## Pilares

1. **Pessoa comum.** Arthur não é guerreiro nem caçador. Ele cansa, sente dor e tem limites físicos visíveis.
2. **Observar antes de agir.** Conhecer o ambiente é a principal forma de progresso.
3. **Natureza com comportamento próprio.** Cobras e aranhas são ameaças; os outros animais não existem para atacar o jogador.
4. **Consequência compreensível.** O jogo avisa antes de punir, e a causa de cada problema fica clara.
5. **Sempre um próximo lugar.** De qualquer ponto, algo à vista ou ao ouvido convida a ir mais longe.

Uma ideia nova que contrarie um pilar precisa ser discutida antes de entrar no jogo.

O jogo não é de tiro, não é um simulador médico nem um mundo aberto gigante.

| Referência | Aproveitar | Deixar de fora |
|---|---|---|
| The Long Dark | Clima que muda os planos | Escassez sem descanso |
| Green Hell | Aprender com a floresta | Excesso de medidores |
| Stranded Deep | Reaproveitar destroços | Coleta repetitiva |
| Subnautica | Curiosidade como motor | Fabricação extensa |

## Ciclo de jogo

1. **Avaliar** o estado do corpo, a hora e o clima.
2. **Explorar** em busca de água, alimento, materiais e referências no terreno.
3. **Descobrir** plantas, animais e lugares.
4. **Usar** o que encontrou para se manter e se abrigar.
5. **Descansar**, salvar e planejar a próxima saída, um pouco mais longe.

## Mundo

A região se chama **Tumucumaque**. É inspirada na região real das Montanhas do Tumucumaque, mas o mapa e a localização são fictícios. O jogo não reproduz o parque nacional e chama o lugar só de "Tumucumaque". Manaus, Vitória do Jari e o rio Jari têm os nomes reais.

### Regiões

**Planejado.** São cinco regiões pequenas e densas, cada uma em sua própria cena. Só a primeira existe.

| Região | Tamanho aproximado | O que tem de próprio |
|---|---|---|
| 1. Clareira e igarapé | 150 × 150 m | Destroços, igarapé, abrigo de pedra |
| 2. Mata alta | 200 × 200 m | Árvores gigantes, pouca luz, trilha antiga |
| 3. Buritizal | 200 × 150 m | Chão alagado, troncos como pontes, acampamento |
| 4. Morro de pedra | 200 × 200 m | Vista de tudo, sol forte, pouca água |
| 5. Rio e cachoeira | 250 × 200 m | Correnteza, praias, sinais de gente |

As passagens são naturais e escondem o carregamento:

- **Da 1 para a 2:** uma fenda atrás do abrigo, onde se passa rastejando. Com chuva, a água a fecha.
- **Da 3 para a 4:** um caminho curto, que pede o facão, e outro longo, livre.
- **Da 5 para a 1:** uma margem que devolve o jogador à clareira.

### Primeira área

Cerca de 150 × 150 metros de área jogável, com:

- clareira do acidente e destroços da aeronave;
- floresta densa e vegetação variada;
- um pequeno igarapé;
- formações rochosas e pequenas elevações;
- um local possível para abrigo.

**Mapa** (cerca de 5 m por letra na horizontal; `~` é o igarapé e `▲`, terreno alto):

```text
              N: paredão de rocha
   ┌────────────────────────────────┐
   │▲▲▲▲▲▲  [abrigo sob a rocha] ▲▲ │
   │   ~ ~                       ▲▲ │
   │     ~ ~      mata alta      ▲▲ │
   │       ~ ~                   ▲▲ │
 O │  mirante ~ ~   açaizal      ▲▲ │ L
   │     ▲      ~ ~               ▲ │
   │              ~ ~             ▲ │
   │  [clareira     ~ ~           ▲ │
   │   do acidente]   ~ ~         ▲ │
   │                    ~ ~       ▲ │
   └────────────────────────────────┘
              S: rio com correnteza
```

| Lado | O que detém o jogador |
|---|---|
| Norte | Paredão de rocha, do tipo inselberg |
| Leste | Encosta íngreme |
| Sul | Rio com correnteza; a margem é alta e fechada por raízes e pedras |
| Oeste | Mata fechada, com rochas e troncos caídos |

- **Queda:** o jogo começa na clareira. O rasgo nas copas aponta de onde o avião veio.
- **Igarapé:** perto da queda, mas escondido pela mata. A mudança na vegetação dá a pista.
- **Paredão:** visível de várias partes do mapa; serve de referência para não se perder.
- **Mirante:** pequena elevação de onde se veem o paredão e a clareira.
- **Abrigo:** o ponto mais distante da queda, para dar motivo à travessia.

Na primeira área, o igarapé e o rio têm papéis opostos e não podem ser confundidos:

| | Igarapé | Rio |
|---|---|---|
| Papel | Caminho e fonte de água; atravessado a pé | Limite sul da área; não é atravessado. No capítulo 5, um trecho rio acima pode ser descido de canoa |
| Aparência | Raso, transparente, com cerca de 6 m de largura | Largo, turvo e com correnteza forte |
| Leito | De 0,3 a 0,5 m abaixo das margens | 1,6 m abaixo da superfície |
| Acesso | Livre | Bloqueado por um dique de pedras e raízes |

### Limites do mapa

Os limites são naturais: rios com correnteza, encostas, morros, desfiladeiros e mata fechada. O jogador deve entender o obstáculo ao olhar para ele. Paredes invisíveis evidentes não são aceitas.

## Morte e salvamento

Não há morte permanente. Ao morrer, o jogador vê a causa e volta ao último ponto salvo. As regras estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#morte-e-salvamento).

## Descoberta

Plantas, animais e outros elementos passam por três estados: **desconhecido**, **observado** e **estudado**. O diário de campo e a enciclopédia registram o avanço.

## Em aberto

- Subtítulo da tela de apresentação: já existem jogos chamados *Hold Out* e *Holdout!*. Consultar a marca no INPI antes de publicar.
- As questões da história estão em [NARRATIVE_AND_GAMEPLAY.md](NARRATIVE_AND_GAMEPLAY.md#em-aberto).
