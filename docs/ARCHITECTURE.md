# Arquitetura

## Estado atual

Existe uma cena, sem scripts de jogo:

```text
Main (Node3D)                  scenes/main/main.tscn
├── WorldEnvironment           céu, luz ambiente e neblina
├── Sun (DirectionalLight3D)   luz do sol e sombras
├── Ground (StaticBody3D)      chão de 150 × 150 m
│   ├── Mesh                   o que aparece na tela
│   └── Collision              o que a física usa
├── HumanScaleReference        cápsula de 1,80 m, provisória
├── Camera (Camera3D)          ponto de vista fixo, provisório
└── Interface (CanvasLayer)    textos sobre a tela
```

O único script é `tests/test_foundation.gd`, que confere a cena principal e as traduções.

## Princípios

1. **Cenas independentes.** Cada elemento abre e funciona sozinho no editor, sempre que possível.
2. **Lógica, dados e apresentação separados.** A regra fica no script, os números em um `Resource` e o visual na cena.
3. **Nós filhos como componentes.** Prefira compor nós pequenos a criar heranças longas.
4. **Simples primeiro.** Uma abstração só entra quando houver um segundo uso real.
5. **Recursos nativos do Godot** antes de dependências externas.

## Comunicação entre cenas

Regra: **chamadas descem, Signals sobem.**

- O nó pai conhece os filhos e chama seus métodos.
- O filho não conhece o pai. Ele emite um Signal, e quem se interessa se conecta.

Exemplo do que está planejado para a stamina:

```text
Player
├── Stamina    emite changed(value, maximum) e jump_denied
└── ...
HUD            escuta os dois Signals e atualiza a barra e o aviso
```

A stamina não sabe que existe uma interface. Por isso, é possível testá-la sem tela e trocar a interface sem mexer na regra.

## Dados

Valores de ajuste, como velocidades e custos de stamina, ficam em arquivos `Resource` (`.tres`), não no meio do código. Assim, dá para ajustá-los no Inspector. Itens, plantas e animais seguirão o mesmo caminho.

## Autoloads

Autoload é um nó que o Godot mantém vivo em todas as cenas. **Hoje não há nenhum.** Um Autoload só é criado quando o estado precisa sobreviver à troca de cena ou ser único no jogo inteiro.

| Previsto | Avaliação atual |
|---|---|
| SaveManager | Provável, na fase de salvamento |
| TimeManager | Provável, no ciclo de dia e noite |
| AudioManager | Avaliar com o áudio ambiental; os nós de áudio podem bastar |
| InventoryManager | Avaliar; o inventário pode ser um componente do personagem |
| SurvivalManager | Avaliar; os indicadores podem ser componentes do personagem |
| GameManager | Só se houver necessidade clara; nunca como centro de todas as regras |

## Pastas

| Pasta | Conteúdo | Situação |
|---|---|---|
| `scenes/` | Cenas, agrupadas por assunto | Existe |
| `translations/` | Textos do jogo | Existe |
| `tests/` | Testes automáticos | Existe |
| `docs/` | Documentação | Existe |
| `scripts/` | Scripts, agrupados por assunto | Criar na Fase 5 |
| `resources/` | Dados e configurações (`.tres`) | Criar na Fase 5 |
| `assets/` | Modelos, texturas, animações e áudio | Criar com o primeiro arquivo |

Pastas são criadas junto com o primeiro arquivo que as utiliza.

## Convenções

- Arquivos e pastas em `snake_case`; nós e classes em `PascalCase`.
- Código em inglês; comentários e documentação em português.
- GDScript com tipos declarados.
- Comentários explicam o motivo, não repetem o código.
- Medidas em metros: 1 unidade do Godot equivale a 1 metro.

## Testes

Os testes rodam sem janela e devolvem código de saída 0 quando passam:

```bash
godot --headless --path . --script res://tests/test_foundation.gd
```

Eles cobrem regras e dados. Sensação de movimento, câmera e visual precisam ser avaliados jogando.
