# Narrativa e jornada

História, capítulos, progressões e finais do Hold Out. O planejamento foi aprovado pelo Eduardo em 31/12/2026 e **ainda não está implementado**, salvo onde indicado.

Cada assunto tem um só documento de origem:

| Assunto | Fonte |
|---|---|
| Premissa, pilares e regiões | [GDD.md](GDD.md) |
| Capítulos, pistas, descobertas e finais | Este documento |
| Regras e números | [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md) |
| Espécies, região real e fontes | [ART_DIRECTION.md](ART_DIRECTION.md) |
| Ordem de produção | [ROADMAP.md](ROADMAP.md) |
| O que foi aprovado e por quê | [DECISIONS.md](DECISIONS.md) |

## Personagens

**Arthur Monteverde**, 46 anos (idade proposta), é empresário e resolve quase tudo com dinheiro. Não conhece a mata.

**Emanuelle Monteverde**, sua filha, é médica clínica geral. Escolheu uma vida simples em Vitória do Jari e sobe o rio para atender uma comunidade indígena. Recusa o dinheiro do pai. Trabalha com a comunidade; não a salva.

**Oswaldo Martins** é o piloto e morre na queda. O corpo é apenas sugerido. Arthur guarda o boné dele.

**O mateiro** é da comunidade e guia um grupo de pesquisa. É o dono do facão. Nome, fala e objetos dependem de pesquisa.

### O arco de Arthur

Ele começa querendo comprar a saída e termina perguntando como ajudar. Reconhece que a filha é feliz na simplicidade e passa a valorizar a vida e os pequenos detalhes. O arco aparece no que o jogador faz:

- as notas de dinheiro só servem para acender fogo;
- o celular nunca liga, e o vidro dele vira espelho;
- o presente, a chave de um apartamento comprado sem perguntar, não tem uso na floresta;
- na fabricação, as mãos desajeitadas ficam firmes com a prática.

## O que aconteceu antes

Arthur voa de Manaus para Vitória do Jari em um monomotor. A tempestade desvia o avião para o norte, e uma pane tira os instrumentos. Antes da queda, Oswaldo diz que faltam vinte minutos.

**O estouro (decisão do Eduardo, 31/12/2026).** Pouco antes de cair, a parte de trás do avião explode, onde iam as malas. A bagagem se espalha pelo ar ao longo do trajeto, e a carta de Emanuelle se rasga em vários pedaços. Por isso, só o primeiro está na mala: os outros caíram pela floresta, e cada um é também uma pista de que o avião passou por ali.

Isso cria um engano que dura até o capítulo 4: Arthur acredita estar perto da filha. As buscas também erram, porque procuram ao sul.

**O rio liga os dois.** O rio que fecha o sul da primeira área faz parte do caminho do Jari, que nasce na serra do Tumucumaque e corre até Vitória do Jari. No começo ele é um obstáculo; no fim, pode levar até quem o ajude a chegar à cidade de Emanuelle.

### Prólogo

**Implementado; o texto é um rascunho, a revisar pelo Eduardo.** Tela preta, som de chuva e a voz de Arthur em cinco trechos (chaves `PROLOGUE_` em `translations/ui.csv`). Quem lê decide quando seguir, e Esc pula.

- **Conta:** quem ele é, o conflito com a filha, o voo, a frase "Faltam vinte minutos" e o estouro que espalha as malas.
- **Esconde:** o lugar da queda, a morte do piloto e o que é o presente.

Depois, o despertar de 5 s: a vista de quem está caído, embaçada e torta, com os olhos piscando; ele geme e se levanta diante do avião. Só aparece em um jogo novo.

## Capítulos

São cinco capítulos, cada um em sua região. **Confirmado pelo Eduardo em 31/12/2026:** a região 1 é só o começo do jogo.

A duração é uma estimativa, a medir jogando. O caminho principal soma cerca de 3h30; explorando, até 5 horas, ou de 4 a 6 dias de jogo.

### 1. O acidente (região 1, 30 min)

- **Acontece:** acorda sob chuva fraca, que logo para. Abre a mala, acha a garrafa e vê o rádio destruído.
- **Objetivo:** achar uma fonte de água e um abrigo. Achar água não garante que ela seja potável.
- **Aprende:** interagir, beber, comer, guardar.
- **Arthur:** espera que venham buscá-lo.
- **Gancho:** atrás do abrigo, um corte antigo de facão em um tronco.

### 2. A floresta (região 2, 45 min)

- **Acontece:** primeira noite, primeiro fogo, primeira fruta desconhecida. Um avião passa longe, ao sul.
- **Objetivo:** passar uma noite em segurança.
- **Aprende:** fogo, tocha, cama, cobertura, espantar inimigos.
- **Arthur:** percebe que ninguém vem. Queima as notas.
- **Gancho:** os cortes nas árvores seguem uma linha.

### 3. Vestígios (região 3, 45 min)

- **Acontece:** acha o acampamento dos pesquisadores, vazio por alguns dias, com um facão bem guardado.
- **Objetivo:** atravessar o alagado e entender quem passou ali.
- **Aprende:** pescar, ferver água, ler o ambiente.
- **Arthur:** passa a observar antes de mexer.
- **Escolha:** pegar o facão abre o caminho curto para o morro; deixá-lo leva a uma rota mais longa. O jogo nunca trava.
- **Gancho:** uma caixa de remédio com a letra de Emanuelle.

### 4. Além da floresta (região 4, 40 min)

- **Acontece:** do alto do morro, vê o rio, a clareira e uma fumaça. Não vê cidade nenhuma e entende que está muito longe.
- **Objetivo:** escolher um rumo e preparar a descida.
- **Aprende:** lidar com o sol e a falta de água, sinalizar, fazer a bolsa de fibras.
- **Arthur:** lê quase toda a carta.
- **Gancho:** a fumaça se repete todos os dias, no mesmo lugar.

### 5. A saída (região 5, 50 min)

- **Acontece:** pegadas, uma canoa e, pela primeira vez, pessoas.
- **Objetivo:** escolher como sair.
- **Arthur:** já não tenta comprar a saída.

## Objetivos do capítulo 1

**Implementados.** O principal da vez aparece no canto da tela. Cada um é um arquivo em `resources/objectives/`.

| Objetivo | Tipo | Depois de | Conclui quando Arthur |
|---|---|---|---|
| `find_backpack` | Principal | — | pega a mochila |
| `search_wreckage` | Principal | — | revista a mala |
| `search_pilot_coat` | Principal | `search_wreckage` | revista o casaco e acha o isqueiro |
| `find_water_source` | Principal | `search_wreckage` | acha o igarapé |
| `find_shelter` | Principal | `search_wreckage` | acha o abrigo |
| `inspect_radio` | Secundário | `search_wreckage` | examina o rádio |

- As roupas da mala, espalhadas pela trilha, levam ao igarapé e ao abrigo. O abrigo já existe, sob o paredão: Arthur o encontra, não o constrói.
- A ordem não prende: o que ele fizer antes da hora também vale.
- A fogueira (`make_campfire`), a primeira noite (`spend_first_night`) e a subida à elevação do oeste (`reach_lookout`) são do capítulo 2 e vêm depois do abrigo, ainda na região 1. Seguem-se a árvore marcada (`inspect_first_cut`), os cortes (`follow_cuts`), a tocha (`make_torch`), a fenda (`cross_crevice`) e a saída do túnel (`find_way_out`). Por enquanto, a versão termina ali, e a tela avisa.
- Os cortes de facão saem da elevação, sobem o igarapé e chegam à fenda, junto da nascente.

## Dificuldade crescente

**Proposta, a aprovar pelo Eduardo.** O pedido é que cada missão seja mais longa e difícil que a anterior. Cada uma tira uma ajuda e traz um perigo novo; números são estimativas, a medir jogando.

| Missão | Duração | Ajuda que some | Dificuldade nova |
|---|---|---|---|
| 1. Chegar ao abrigo e passar a noite | 30 min | — | Aprender a beber, guardar e fazer fogo |
| 2. Seguir os cortes de facão | 45 min | Roupas à vista e abrigo pronto | Pistas mais raras, aranhas e uma noite com cobertura feita por ele |
| 3. Atravessar o alagado | 55 min | Água segura | Ferver a água, sucuri, escolha de caminho |
| 4. Subir o morro | 65 min | Água por perto e sombra | Sol, sede, carga pesada |
| 5. A saída | 75 min | Certeza do rumo | Correnteza e a escolha do fim |

#### Missão 2: "Alguém passou aqui" (história aprovada; 2A e 2B-1 feitas)

**História:** na elevação do oeste, que é baixa, Arthur vê só copas. Um avião de busca passa longe, ao sul, e não volta. Ele entende que ninguém virá e que precisa andar. Ao lado, acha o segundo pedaço da carta, preso em um galho, e, na árvore, um corte de facão antigo. Alguém conhece aquela mata.

| Passo | O que o jogador faz | O que há de novo |
|---|---|---|
| 1. O avião | Sobe à elevação, vê o avião sumir e lê o pedaço da carta | Cena curta, sem perder o controle |
| 2. O primeiro corte | Examina a árvore marcada; o corte aponta igarapé acima | Cortes de facão como pistas |
| 3. Preparar a partida | Enche a garrafa, leva comida e faz uma tocha | Tocha |
| 4. A fenda | Acha a passagem junto da nascente: um túnel comprido, sinuoso e em breu total, com golias que recuam do fogo. Só se avança com a tocha acesa, e não há volta | Passagem para a região 2 |
| 5. Seguir os cortes | De um corte não se vê o próximo; entre eles, sons e galhos quebrados confirmam o rumo | Região 2, mais fechada |
| 6. A segunda noite | Antes de escurecer, escolhe o lugar e faz cobertura, fogueira e cama | Cobertura de folhas |
| 7. O gancho | De manhã, acha uma pegada fresca e um galho cortado ainda verde | Alguém esteve ali há pouco |

**Arthur:** na missão 1, espera socorro; na 2, decide sair por conta própria e queima as últimas notas para acender a tocha. O pedaço da carta traz uma frase de Emanuelle sobre viver com pouco.

**Ordem de produção:** 2A, no mapa atual: passos 1 a 3 e a entrada da fenda. 2B-1: o túnel e a troca de região. 2B-2 e 2B-3, na região 2: os passos 5 a 7.

**No jogo, a tocha vem depois dos cortes:** a fenda fica longe do abrigo, junto da nascente do igarapé. Arthur segue os cortes, acha a fenda escura demais, acende uma fogueira por perto e só então faz a tocha. A ordem é: avião, primeiro corte, sete cortes igarapé acima, tocha, fenda. O pedaço da carta está no chão, junto da primeira árvore marcada.

A dificuldade vem da distância e do preparo, e não de tirar mais vida. O túnel leva a um mapa de teste: a região 2 de verdade e a cobertura ainda não existem.

## Objetivos do jogador

| Prazo | Exemplo |
|---|---|
| Curto, em minutos | Beber, comer, fugir da chuva |
| Médio, em uma sessão | Chegar a um lugar novo e torná-lo seguro |
| Longo, no jogo todo | Descobrir onde está e chegar a Emanuelle |

## Sempre um próximo lugar

De cada ponto importante, o jogador percebe pelo menos uma pista. Não há setas na tela; o diário desenha o que ele já viu.

| Tipo | Exemplos |
|---|---|
| Da natureza | Som da cachoeira, araras voando, trilha de bicho, dormideira de folhas fechadas |
| Gente, antiga | Corte de facão, tronco derrubado, cuieira no meio da mata |
| Gente, recente | Galho quebrado ainda verde, pegada, fumaça, motor ao longe |

## Passagens entre regiões

O pedido é que sejam suaves. O jogador anda de uma região a outra sem tela de carregamento e percebe a mudança antes de chegar. O desenho abaixo é uma **proposta**:

| Passagem | O que muda pelo caminho | O que esconde o carregamento |
|---|---|---|
| Da 2 para a 3 | O terreno desce, as árvores rareiam, o chão fica úmido e as araras se fazem ouvir | Um tronco caído, atravessado devagar entre palmeiras fechadas |
| Da 3 para a 4 | O chão seca e sobe, surgem pedras, a luz aumenta e vem o vento | Um corredor entre rochas, nos dois caminhos, com e sem facão |

A região seguinte começa a carregar em segundo plano assim que ele entra no corredor. A anterior só some quando não pode mais ser vista.

## A comunidade

É fictícia. Vários povos reais vivem na região do Tumucumaque, e o jogo não copia costumes, pinturas ou objetos deles.

- As marcas na mata são de gente que mora e trabalha ali, não mistérios nem ameaças.
- Mexer no que tem dono traz consequência na história.
- A comunidade decide se e como ajuda.
- Antes de definir nomes, fala e objetos: pesquisa e, de preferência, leitura de alguém indígena.

## Progressões

| Capítulo | Carregar | Fabricar | Achar | Perigo novo |
|---|---|---|---|---|
| 1 | Bolsos e mochila | Curativo, lasca | Garrafa, kit, isqueiro, canivete | Jararaca |
| 2 | — | Fogueira, tocha, cama, cobertura | Lanterna, furador de osso | Aranhas e a noite |
| 3 | Mochila | Linha de pesca | Lata, cuia, facão | Sucuri e água parada |
| 4 | Bolsa de fibras | Espelho de sinal | — | Sol e falta de água |
| 5 | — | — | Última parte da carta | Correnteza |

Regras, tamanhos e números estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#inventário).

### Descobertas

O jogador aprende de três formas: observando, provando um pouco e lendo as anotações de Emanuelle, achadas com a caixa de remédio. Algumas descobertas, como a borboleta-azul, não têm utilidade: só enriquecem o diário e o arco de Arthur.

## Textos

### A carta de Emanuelle (rascunho)

Cinco pedaços, um por capítulo. O primeiro está na mala; os outros quatro se espalharam no estouro. O quinto só aparece no fim.

1. *"Pai, recebi a transferência. Devolvi."*
2. *"Você pergunta do que eu preciso. De nada que se compre."*
3. *"Ontem uma senhora me ensinou o nome de cinco plantas. Eu receitei uma só."*
4. *"Não vim salvar ninguém. Vim trabalhar, e aprendo todo dia."*
5. *"Venha me ver. Sem presente."*

### O diário de Arthur

| Capítulo | Tom |
|---|---|
| 1 | Prejuízos, horários, quem processar |
| 2 | Contas de água e comida |
| 3 | Perguntas sobre quem passou ali |
| 4 | Lembranças da filha pequena |
| 5 | Pequenas coisas: a borboleta, o cheiro da chuva |

## Finais

Há três saídas de igual valor e um só encontro. Nenhuma é o final verdadeiro nem uma punição.

| | O céu | O rio | O encontro |
|---|---|---|---|
| Como | Volta à clareira e sinaliza com espelho e fogueira | Desce o rio em uma canoa emprestada até uma base de apoio aos indígenas; um helicóptero dos bombeiros o leva a Vitória do Jari | Segue a fumaça e pede ajuda |
| Pede | Dia limpo, espelho e lenha | Comida, água e a canoa | Ter observado e respeitado o que viu |
| Arthur entende | O tamanho do que atravessou | Que chegou sem comprar nada | A filha, pelos olhos de quem convive com ela |

**O facão pesa na conversa.** Devolvido, o mateiro agradece e acompanha Arthur. Escondido, ele percebe, e a ajuda vem com distância: pode ser só até o rio, o que leva à segunda saída.

### Epílogo

Arthur chega ao posto, em Vitória do Jari. Emanuelle está atendendo e pede que ele espere. Ele se senta na fila, como todo mundo. Quando ela termina, ele não oferece dinheiro:

> — No que eu posso ajudar?

Ela aponta para as caixas de remédio. Ele carrega.

O jogador decide o destino da chave: entregar, guardar ou deixar na mesa, ao lado de uma fruta. Não há resposta certa. Arthur também entrega o boné de Oswaldo à família dele.

Os detalhes mudam conforme o que o jogador descobriu, leu e devolveu.

## Princípios de balanceamento

1. **Avisar antes de punir.** Todo perigo tem um sinal que dá tempo de reagir.
2. **Sobreviver não é o jogo inteiro.** Cuidar do corpo deve ocupar parte do dia, não todo ele.
3. **Sem coleta sem fim.** Um objeto só existe se abrir uma possibilidade nova.
4. **Errar custa, mas ensina.** Quem morre perde o que juntou desde o último ponto, nunca o que aprendeu.
5. **Números são hipóteses.** Valem depois de simulados e jogados.

**Como testar:** uma simulação automática confere se dias normais, fome, sede e sono dão os resultados esperados. Depois, sessões de 30 minutos, anotando quando o jogador se sentiu apressado, entediado ou injustiçado.

## Em aberto

- Nome, fala e aparência do mateiro e da comunidade.
- **O céu:** quem vê o sinal, se as buscas procuram ao sul. Resolver antes da Fase 15.
- **A base de apoio:** quem trabalha ali e que cena mostra a chegada. O helicóptero dela poderia também ver o sinal do final "O céu" (proposta).
- Diálogos com voz ou só com texto.
- Textos finais da carta e do diário.
- Lugar de cada objeto nos destroços.
- Passagem da região 4 para a 5.
- Onde, em cada região, fica o pedaço da carta. O quinto pode ter descido o rio (proposta).
