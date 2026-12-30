# Decisões

Registro do que foi decidido e por quê. Decisões aprovadas só mudam com autorização do Eduardo.

## Definidas no documento inicial

| Item | Decisão |
|---|---|
| Nome | Hold Out |
| Idioma inicial | Português brasileiro |
| Idioma futuro | Inglês |
| Região | Tumucumaque, ambientação fictícia inspirada na região real |
| Engine | Godot 4.x |
| Linguagem | GDScript |
| Câmera | Terceira pessoa |
| Estilo | Stylized Naturalistic |
| Dificuldade | Realista e equilibrada |
| Fauna | Comportamento naturalista misto |
| Morte | Retorno ao último salvamento válido, sem morte permanente |
| Enciclopédia | Descoberta progressiva |
| Modo | Um jogador, offline |

## Pedidos de jogabilidade (30/12/2026)

- O personagem deve parecer e se mover como um ser humano.
- Ele anda, corre, pula, se abaixa e rasteja.
- O pulo exige stamina, e o jogo avisa quando falta força.
- A câmera tem referência em Tomb Raider, inclusive para pegar itens.

## Técnicas

### T1. Godot 4.8, edição padrão

**Motivo:** era a versão estável atual, com suporte completo, e o projeto começava do zero. A edição .NET não é necessária com GDScript.
**Alternativa:** 4.7.2, reservada para o caso de falha nos testes. Não foi preciso.

### T2. Instalação pelo zip oficial, na pasta do usuário

**Motivo:** dispensa sudo, fixa a versão e é fácil de remover. O modo autocontido separa a instalação das configurações antigas.
**Alternativas:** Flathub, Snap e lojas. O apt só oferecia Godot 3.

### T3. Renderizador Forward+

**Motivo:** passou com folga na cena de teste e é o único com neblina volumétrica, útil para a floresta.
**Alternativa:** Mobile, se a floresta real não mantiver 30 FPS.
**Limite:** a cena de teste era simples. A decisão deve ser conferida com vegetação de verdade.

### T4. Física Jolt

**Motivo:** já vem no Godot e dispensa dependência externa.

### T5. Traduções em CSV, com os arquivos compilados no Git

**Motivo:** o CSV é simples de editar. Sem os arquivos compilados, a primeira abertura de um clone novo mostrava erros.
**Alternativa:** gettext (`.po`), se um dia houver tradutores externos.

### T6. Inglês preparado e desativado

**Motivo:** o português aparece em qualquer sistema até a tradução estar completa.

## Propostas aguardando aprovação

| Proposta | Onde está |
|---|---|
| Dividir a Fase 5 em 5A, 5B e 5C | [ROADMAP.md](ROADMAP.md) |
| Câmera no estilo dos Tomb Raider modernos, sobre o ombro | [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#câmera) |
| Valores iniciais de movimento e stamina | [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#movimento) |
| Ajustes na lista de espécies | [ART_DIRECTION.md](ART_DIRECTION.md#fauna-e-flora) |

## Em aberto

- **Git LFS:** decidir antes de versionar modelos e texturas. Exige instalar um pacote.
- **Origem do modelo e das animações do personagem:** criar, comprar ou usar material livre, sempre com a licença registrada.
- **Licença do projeto.**

## Como registrar

Uma decisão técnica nova recebe o próximo número e traz motivo, alternativas e limites conhecidos. Uma decisão substituída não é apagada: recebe a indicação de qual a substituiu.
