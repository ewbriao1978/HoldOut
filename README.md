# Hold Out

Jogo 3D de sobrevivência, exploração e aventura, para um jogador e sem internet.

Um avião pequeno cai em uma região tropical isolada. O passageiro, uma pessoa comum, precisa sobreviver, entender o ambiente e encontrar uma saída. A região, Tumucumaque, é fictícia e inspirada nas Montanhas do Tumucumaque, no norte do Brasil.

**Situação:** versão 0.15.1. Há um protótipo com personagem, movimento, agachar, rastejar, coleta de itens, stamina e câmera, na floresta da primeira área. O jogo começa na clareira do acidente, com os destroços do avião; há um igarapé que se atravessa a pé e um abrigo de pedra. Quatro bichos vivem na área: jararaca, aranha-golias, macaco-prego e araracanga. Os dois primeiros podem ferir ou matar. O personagem sente sede e fome, bebe no igarapé e come frutas. Um jogo novo começa com um prólogo e o despertar de Arthur depois da queda. Ferimentos doem, a roupa molhada esfria à noite e o cansaço pesa; um tecido vira curativo, e há um kit de primeiros socorros perto da cabine. Há dia, noite e chuva. Com galhos, folhas e o isqueiro do piloto, ele acende uma fogueira, faz uma cama e dorme. O jogo salva sozinho em três lugares e ao acordar em lugar coberto. O que se pega vai para a bolsa: a mala e o rádio do avião podem ser revistados, e a garrafa serve para beber e se enche no igarapé ou na chuva.

## Executar

Requer Linux e [Godot 4.8](docs/ENVIRONMENT_SETUP.md#instalar-o-godot). Na pasta do projeto:

```bash
godot -e --path .   # abre o editor
godot --path .      # executa
```

## Controles

| Ação | Teclado e mouse | Controle |
|---|---|---|
| Andar | WASD ou setas | Direcional esquerdo |
| Correr | Shift | L1 / LB |
| Pular | Espaço | X / A |
| Agachar | C ou Ctrl | Círculo / B |
| Rastejar | Z | Cruz direcional, para baixo |
| Pegar, revistar e beber | E | Quadrado / X |
| Comer na hora | Segurar E | Segurar Quadrado / X |
| Escolher e usar um item | Roda e clique esquerdo; números a partir de 3 | — |
| Clicar nos itens | Tab, segurando: esquerdo usa, direito abre a ficha | — |
| Percorrer os itens, parado | I | Triângulo / Y |
| Beber da garrafa | 1 | Cruz direcional, para cima |
| Encher a garrafa, no igarapé ou na chuva | Segurar 1 | Segurar cruz direcional, para cima |
| Usar o kit de primeiros socorros | 2 | Cruz direcional, para a direita |
| Câmera | Mouse | Direcional direito |
| Soltar o mouse | Esc (clique para prender de novo) | |

Os testes estão descritos em [Ambiente](docs/ENVIRONMENT_SETUP.md#testes).

## Documentação

| Documento | Conteúdo |
|---|---|
| [GDD](docs/GDD.md) | Visão do jogo |
| [Narrativa e jornada](docs/NARRATIVE_AND_GAMEPLAY.md) | História, capítulos, progressões e finais |
| [Sistemas de gameplay](docs/GAMEPLAY_SYSTEMS.md) | Movimento, stamina, câmera, vida, inventário, fabricação e fauna |
| [Direção de arte](docs/ART_DIRECTION.md) | Estilo, geografia, fauna, flora e fontes |
| [Arquitetura](docs/ARCHITECTURE.md) | Organização das cenas e do código |
| [Localização](docs/LOCALIZATION.md) | Textos e idiomas |
| [Decisões](docs/DECISIONS.md) | O que foi decidido e por quê |
| [Roadmap](docs/ROADMAP.md) | Fases do projeto |
| [Ambiente](docs/ENVIRONMENT_SETUP.md) | Instalação, comandos e desempenho |
| [Histórico](CHANGELOG.md) | Mudanças por versão |

## Desenvolvedor

Eduardo Wenzel Brião ([eduardo.briao@gmail.com](mailto:eduardo.briao@gmail.com))

## Licença

Ainda não definida.
