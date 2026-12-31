# Hold Out: documento de design (GDD)

Visão geral do jogo. As regras de cada sistema estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md), o visual e a região em [ART_DIRECTION.md](ART_DIRECTION.md) e as decisões em [DECISIONS.md](DECISIONS.md).

## Ficha

| Item | Definição |
|---|---|
| Nome | Hold Out (não é traduzido) |
| Gênero | Sobrevivência, exploração e aventura |
| Plataforma inicial | Linux (Ubuntu) |
| Modo | Um jogador, offline |
| Câmera | Terceira pessoa |
| Idioma | Português brasileiro; inglês no futuro |
| Dificuldade | Realista e equilibrada |
| Desenvolvedor | Eduardo Wenzel Brião |

## Premissa

Um homem adulto, sem treinamento de sobrevivência, viaja em um pequeno avião monomotor sobre uma região tropical isolada. Durante uma tempestade, a aeronave tem problemas e cai.

O piloto morre. O passageiro sobrevive, ferido e desorientado, perto dos destroços. O rádio está danificado. Ele não sabe exatamente onde está nem se alguém o procura.

O objetivo é sobreviver, entender o ambiente e encontrar uma saída.

## Pilares

1. **Pessoa comum.** O personagem não é guerreiro nem caçador. Ele cansa, sente dor e tem limites físicos visíveis.
2. **Observar antes de agir.** Conhecer o ambiente é a principal forma de progresso.
3. **Natureza com comportamento próprio.** Os animais não existem para atacar o jogador.
4. **Consequência compreensível.** O jogo avisa antes de punir, e a causa de cada problema fica clara.

Uma ideia nova que contrarie um pilar precisa ser discutida antes de entrar no jogo.

## Ciclo de jogo

1. **Avaliar** o estado do corpo, a hora e o clima.
2. **Explorar** em busca de água, alimento, materiais e referências no terreno.
3. **Descobrir** plantas, animais e lugares.
4. **Usar** o que encontrou para se manter e se abrigar.
5. **Descansar**, salvar e planejar a próxima saída, um pouco mais longe.

## Mundo

A região se chama **Tumucumaque**. É inspirada na região real das Montanhas do Tumucumaque, mas o mapa e a localização são fictícios. O jogo não reproduz o parque nacional.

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

O igarapé e o rio têm papéis opostos e não podem ser confundidos:

| | Igarapé | Rio |
|---|---|---|
| Papel | Caminho e fonte de água; atravessado a pé | Limite sul do mapa; não é atravessado |
| Aparência | Raso, transparente, com cerca de 6 m de largura | Largo, turvo e com correnteza forte |
| Leito | De 0,3 a 0,5 m abaixo das margens | 1,6 m abaixo da superfície |
| Acesso | Livre | Bloqueado por um dique de pedras e raízes |

### Limites do mapa

Os limites são naturais: rios com correnteza, encostas, morros, desfiladeiros e mata fechada. O jogador deve entender o obstáculo ao olhar para ele. Paredes invisíveis evidentes não são aceitas.

## Morte e salvamento

Não há morte permanente. Ao morrer, o jogador vê a causa e volta ao último salvamento válido.

## Descoberta

Plantas, animais e outros elementos passam por três estados: **desconhecido**, **observado** e **estudado**. O diário de campo e a enciclopédia registram o avanço.

## Em aberto

- Como o jogo termina e quais são as formas de sair da região.
- Quem é o personagem: nome, idade e motivo da viagem.
- Quando e onde é possível salvar.
- Quanto tempo real dura um dia no jogo.

Essas questões não bloqueiam o primeiro protótipo.
