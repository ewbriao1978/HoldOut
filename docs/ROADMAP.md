# Roadmap

Cada fase começa só com autorização e termina com validação e relatório.

| Fase | Conteúdo | Situação |
|---|---|---|
| 0 | Auditoria do ambiente | Concluída |
| 1 | Planejamento da instalação do Godot | Concluída |
| 2 | Instalação e validação do Godot | Concluída |
| 3 | Fundação do projeto | Concluída |
| 4 | Documentação técnica e GDD | Concluída |
| 5A | Andar, correr e pular | Concluída |
| 5B | Agachar e rastejar | Concluída |
| 5C | Pegar um item | Concluída |
| 6A | Lugar: terreno | Concluída |
| 6B | Lugar: floresta | Concluída |
| 6C | Lugar: igarapé | Concluída |
| 6D | Lugar: clareira do acidente | Concluída |
| 7 | Vida: primeiros bichos | Concluída |
| 8A | Sobrevivência: sede e fome | Concluída |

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

## Fase 6: Lugar

O plano foi aprovado em 30/12/2026. Cada etapa ainda precisa de autorização própria.

**Objetivo:** trocar a área de teste por um primeiro pedaço da região, de 150 × 150 m, que dê vontade de explorar e rode a 30 FPS estáveis. O mapa está no [GDD](GDD.md#primeira-área).

O lugar tem uma cena própria. A área de teste continua existindo em uma cena separada, porque os testes automáticos dependem dela.

### 6A. Terreno

Relevo ondulado, leito do igarapé já escavado, chão com texturas de folhas secas, terra e pedra, e limites naturais.

Pronta quando:

- dá para ir a pé do local da queda ao igarapé e ao abrigo;
- os caminhos têm até 30° de inclinação, e as encostas de limite, mais de 60° (o personagem sobe até 45°);
- nenhum ponto da borda permite sair do mapa nem cair dele;
- andar, rastejar e pegar itens funcionam em ladeira;
- os testes antigos continuam passando.

### 6B. Floresta

Árvores emergentes, dossel, palmeiras, arbustos e plantas baixas, mais altas e densas do que as atuais. Versões simplificadas à distância e colisão só nos troncos.

Pronta quando:

- dentro da mata, as copas cobrem a maior parte do céu;
- o 1% de quadros mais lento fica acima de 35 FPS em todos os pontos medidos, com reserva para clima e fauna;
- a câmera não treme nem atravessa troncos;
- nenhuma planta próxima aparece ou some de repente.

**Evidências, em 30/12/2026:**

| Critério | Resultado | Como foi conferido |
|---|---|---|
| Céu coberto | 89% em média, 82% no mínimo, em 14 pontos | Script temporário, fora do projeto |
| Desempenho | Pior ponto com 56 FPS no 1% mais lento | `tools/benchmark.gd` ([método](ENVIRONMENT_SETUP.md#floresta-da-primeira-área)) |
| Câmera | Nunca dentro de um tronco; até 10 cm por quadro | `test_place.gd` |
| Troca de modelos | Sem saltos perceptíveis nas fotos comparadas | Script temporário, fora do projeto |

### 6C. Igarapé

Água rasa e transparente, com correnteza leve, pedras e margens úmidas. O personagem atravessa a pé, mais devagar.

Pronta quando:

- a água acompanha o leito, sem falhas nas margens, e some entre as pedras do dique, na foz;
- atravessar reduz a velocidade, e o personagem não rasteja dentro da água;
- o `benchmark.gd` continua acima da meta de 35 FPS em todos os pontos.

### 6D. Clareira do acidente

Destroços provisórios de um monomotor fictício, árvores quebradas, objetos espalhados e a rocha que pode servir de abrigo.

Pronta quando:

- a cena conta a queda sem texto;
- o avião não tem marca nem matrícula real;
- dá para reconhecer a clareira de longe e voltar a ela;
- o jogo começa ali.

**Fora da Fase 6:** dia e noite, clima, som ambiente, beber água, nadar, fauna, abrigo funcional e a cena da queda.

### Riscos

| Risco | Cuidado |
|---|---|
| Folhagem pesada demais | Medir ao fim de cada etapa e reduzir densidade antes de detalhe |
| Câmera presa entre troncos | Teste automático em um corredor de árvores |
| Item encostado no chão inclinado | O raio de alcance pode bater no terreno; testar em ladeira |
| Repositório maior | Gerar por script e reaproveitar texturas; decidir o Git LFS se os arquivos versionados passarem de 100 MB |

## Fase 7: primeiros bichos

Pedida pelo Eduardo antes da ordem sugerida abaixo. Quatro espécies reais, com mais a acrescentar aos poucos: jararaca, aranha-golias, macaco-prego e araracanga. Inclui a vida do personagem, porque duas delas ferem.

Pronta quando:

- cada bicho se move e reage como a sua espécie;
- os perigosos avisam antes de atacar, e quem segue a trilha não é ferido;
- a tela mostra o ferimento e, na morte, a causa;
- o `benchmark.gd` continua acima da meta.

**Fora desta fase:** curar ferimentos, caçar, salvar, enciclopédia e outras espécies.

## Plano da sobrevivência (proposta)

A 8A está implementada, com valores provisórios. As demais não estão autorizadas.

| Etapa | Conteúdo | Pronta quando |
|---|---|---|
| 8A | **Sede e fome.** A sede aperta primeiro. Beber no igarapé e comer algo da mata. | O personagem dá sinais antes de a falta reduzir a vida |
| 8B | **Fraqueza.** Fome e sede baixam aos poucos o fôlego máximo e a velocidade com que ele volta. | Dá para sentir a diferença sem ler números |
| 8C | **Inventário simples.** Guardar, usar e largar o que já se pega. | Os três itens atuais têm uso |
| 8D | **Cuidar de ferimentos.** Limpar e cobrir a ferida; repouso contra o veneno. | Uma picada vira problema a resolver, não só espera |

Como encaixa no que existe:

- cada indicador é um nó do personagem, como `Stamina` e `Health`, com valores em `.tres`;
- a falta prolongada tira vida por `Health`, com a sua própria causa na tela;
- as frutas não voltam a nascer; a reposição depende da duração do dia;
- `Stamina` recebe um limite máximo variável; hoje ele é fixo;
- a fome só machuca depois de muito tempo, com avisos do corpo antes: respiração, postura e tom de pele.

A decidir com o Eduardo: a duração de um dia no jogo, que define o ritmo de fome e sede, e se a água do igarapé pode fazer mal. Na 8A, ela é segura.

**Recomendação:** fazer o salvamento logo após a 8A. Com risco de morte, perder o progresso passa a pesar.

## Depois do protótipo

Ordem sugerida, sujeita a revisão:

1. **Lugar:** detalhado na Fase 6, acima.
2. **Ambiente:** dia e noite, clima e áudio.
3. **Sobrevivência:** detalhada no plano acima. A fome e a fraqueza passam a reduzir o fôlego aos poucos. Bom momento para o modelo definitivo, com texturas, ferimentos e roupa rasgada.
4. **Salvamento.** Vale antecipá-lo: quanto mais sistemas existirem, mais difícil será incluí-lo.
5. **Recursos:** coleta, fabricação, abrigo e fogueira.
6. **Vida:** mais espécies, pesca, diário e enciclopédia. Os primeiros bichos vieram na Fase 7.
7. **História:** exploração e progressão narrativa.

Nenhuma dessas etapas está autorizada.
