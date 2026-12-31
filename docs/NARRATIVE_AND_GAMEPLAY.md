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

## O jogo em cinco passos (proposta)

**Aguarda aprovação.** O Eduardo pediu um jogo com início, meio e fim, sem complicar, e com um meio claro para vencer. A proposta usa só a região 1 e o rio que a fecha ao sul. Os cinco pedaços da carta são o fio: cada um está no lugar do passo seguinte.

| Passo | Lugar | O que fazer | O que leva ao próximo |
|---|---|---|---|
| 1. Início | Avião | Achar o isqueiro, a garrafa e o 1º pedaço | O paredão ao norte promete abrigo |
| 2. Meio | Abrigo de pedra | Fogueira, cama e uma noite; 2º pedaço | De manhã, fumaça ao longe |
| 3. Meio | Mirante | Subir e olhar; 3º pedaço | Vê a fumaça rio abaixo e uma canoa na margem |
| 4. Meio | Margem do rio | Seguir cortes de facão até a canoa, com jararacas no caminho; 4º pedaço | A canoa está solta e precisa de reparo |
| 5. Fim | Canoa e rio | Consertar com o fio do rádio e dois tecidos, e descer; 5º pedaço | Base de apoio, helicóptero, Emanuelle |

- **Vencer** é descer o rio e chegar a Emanuelle, com o epílogo já aprovado.
- **Objetivo na tela:** uma frase curta de Arthur, que muda a cada passo.
- As outras regiões, saídas e objetos ficam para depois, se o jogo pedir.

## Capítulos

A duração é uma estimativa, a medir jogando. O caminho principal soma cerca de 3h30; explorando, até 5 horas, ou de 4 a 6 dias de jogo.

### 1. O acidente (região 1, 30 min)

- **Acontece:** acorda sob chuva fraca, que logo para. Abre a mala, acha a garrafa e vê o rádio destruído.
- **Objetivo:** beber e achar abrigo.
- **Aprende:** interagir, beber, comer, guardar, fazer a trouxa.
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
| 1 | Bolsos e trouxa | Curativo, lasca | Garrafa, kit, isqueiro, canivete | Jararaca |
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
