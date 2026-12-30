# Hold Out

Jogo 3D de sobrevivência, exploração e aventura, para um jogador e sem internet.

Um avião pequeno cai em uma região tropical isolada. O passageiro, uma pessoa comum, precisa sobreviver, entender o ambiente e encontrar uma saída. A região, Tumucumaque, é fictícia e inspirada nas Montanhas do Tumucumaque, no norte do Brasil.

**Situação:** versão 0.1.0. A base do projeto está pronta, mas ainda não há jogo. O próximo passo é o primeiro protótipo jogável.

## Executar

Requer Linux e [Godot 4.8](docs/ENVIRONMENT_SETUP.md#instalar-o-godot). Na pasta do projeto:

```bash
godot -e --path .   # abre o editor
godot --path .      # executa
godot --headless --path . --script res://tests/test_foundation.gd   # testa
```

## Documentação

| Documento | Conteúdo |
|---|---|
| [GDD](docs/GDD.md) | Visão do jogo |
| [Sistemas de gameplay](docs/GAMEPLAY_SYSTEMS.md) | Movimento, stamina, câmera e sobrevivência |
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
