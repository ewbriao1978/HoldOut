# Roadmap

Cada fase começa só com autorização e termina com validação e relatório.

| Fase | Conteúdo | Situação |
|---|---|---|
| 0 | Auditoria do ambiente | Concluída |
| 1 | Planejamento da instalação do Godot | Concluída |
| 2 | Instalação e validação do Godot | Concluída |
| 3 | Fundação do projeto | Concluída |
| 4 | Documentação técnica e GDD | Concluída |
| 5A | Andar, correr e pular | Implementada, aguardando avaliação do Eduardo |
| 5B | Agachar e rastejar | Não autorizada |
| 5C | Pegar um item | Não autorizada |

## Fase 5: primeiro protótipo

A divisão foi aprovada em 30/12/2026. O documento inicial previa só caminhada, corrida e salto; agachar, rastejar e pegar itens foram pedidos depois.

### 5A. Andar, correr e pular

Personagem provisório com proporções humanas, animações básicas, câmera em terceira pessoa, colisões, stamina e aviso de falta de força.

Pronta quando:

- o personagem anda, corre e pula sem travar em degraus pequenos;
- a corrida e o pulo gastam stamina;
- todo pulo negado gera aviso visual e sonoro;
- a câmera não atravessa paredes nem o chão.

### 5B. Agachar e rastejar

Pronta quando:

- o colisor acompanha cada postura;
- o personagem nunca se levanta dentro de um obstáculo;
- a câmera acompanha a altura.

### 5C. Pegar um item

Coleta simples, sem inventário.

Pronta quando:

- o item destacado é sempre o que será pego;
- não é possível pegar através de obstáculos;
- a animação combina com a altura do item.

**Fora da Fase 5:** fome, sede, fauna, inventário completo, enciclopédia e construção.

## Depois do protótipo

Ordem sugerida, sujeita a revisão:

1. **Lugar:** terreno, floresta, clareira do acidente e igarapé. Medir o desempenho com vegetação real.
2. **Ambiente:** dia e noite, clima e áudio.
3. **Sobrevivência:** interações, inventário e indicadores. Bom momento para o modelo definitivo, com texturas, ferimentos e roupa rasgada.
4. **Salvamento.** Vale antecipá-lo: quanto mais sistemas existirem, mais difícil será incluí-lo.
5. **Recursos:** coleta, fabricação, abrigo e fogueira.
6. **Vida:** fauna, pesca, diário e enciclopédia.
7. **História:** exploração e progressão narrativa.

Nenhuma dessas etapas está autorizada.
