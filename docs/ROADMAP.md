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
| — | Planejamento da experiência | Concluído |
| 9 | Salvamento | Concluída |
| 10 | Dia, noite e chuva | Concluída |
| 11 | Inventário e destroços | Concluída |
| 12 | O corpo: dor, frio, cansaço e curativos | Concluída |
| 13 | Fogo, cama e dormir | Implementada; aguarda aprovação |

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

Pedida pelo Eduardo antes da ordem prevista. Quatro espécies reais, com mais a acrescentar aos poucos: jararaca, aranha-golias, macaco-prego e araracanga. Inclui a vida do personagem, porque duas delas ferem.

Pronta quando:

- cada bicho se move e reage como a sua espécie;
- os perigosos avisam antes de atacar, e quem segue a trilha não é ferido;
- a tela mostra o ferimento e, na morte, a causa;
- o `benchmark.gd` continua acima da meta.

**Fora desta fase:** curar ferimentos, caçar, salvar, enciclopédia e outras espécies.

## Fase 8A: sede e fome

Sede e fome com avisos, beber no igarapé e comer frutas. As regras estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#sede-e-fome).

As antigas propostas 8B (fraqueza), 8C (inventário) e 8D (ferimentos) foram substituídas pelas Fases 11 e 12, abaixo.

## Planejamento da experiência

Concluído em 31/12/2026, em nove etapas, da 0 à 8. O resultado está em [NARRATIVE_AND_GAMEPLAY.md](NARRATIVE_AND_GAMEPLAY.md).

## Fase 9: salvamento

O jogo salva ao chegar ao igarapé, ao mirante e ao abrigo de pedra, e a morte volta ao último ponto. Ao abrir, pergunta se o jogador quer continuar ou começar de novo. As regras estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#morte-e-salvamento).

Ficou para depois: salvar ao dormir (Fase 13), ao trocar de região (Fase 16) e em momentos da história.

## Fase 10: dia, noite e chuva

A luz muda ao longo do dia, a noite tem lua e estrelas, e a chuva vem com aviso. As regras estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#tempo-e-chuva).

Ficou para depois: encher a garrafa (Fase 11), molhar-se e sentir frio (Fase 12), apagar o fogo (Fase 13), a golias caçar à noite (Fase 14) e a fenda alagada (Fase 16).

## Fase 11: inventário e destroços

O que se pega vai para a bolsa. A mala e o rádio podem ser revistados, e a garrafa leva água para longe do igarapé. As regras estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#inventário).

Ficou para depois: kit de primeiros socorros (Fase 12); isqueiro, canivete, fabricação e uso de galhos, pedras, dinheiro e peças do rádio (Fase 13).

## Fase 12: o corpo

Um jogo novo começa com um prólogo e o despertar. Ferimentos doem, a roupa molhada esfria à noite, o cansaço pesa e comer mal cobra aos poucos. Um tecido ou o kit cuidam do ferimento. As regras estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#sobrevivência).

Ficou para depois: dormir, que cura o cansaço, e o fogo, que seca e aquece (Fase 13); o diário (Fase 14).

## Fase 13: fogo, cama e dormir

Dá para passar uma noite na região 1: juntar galhos e folhas, acender uma fogueira, fazer uma cama e dormir até amanhecer. As regras estão em [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md#fogo-e-sono).

A fase foi reduzida durante o trabalho: o Eduardo pediu para não complicar e para o jogo ter início, meio e fim. Tocha, cobertura e os outros objetos fabricáveis só entram se o caminho até a vitória precisar deles.

**Ajustes da 0.15.1, depois do primeiro teste do Eduardo:** subida contínua nos morros e barrancos, itens usados com E, mais cobras e macacos, e os primeiros insetos.

A fogueira e a primeira noite pertencem ao capítulo 2. Já funcionam na região 1 porque ela é a única que existe.

## Sistema de objetivos

Diz ao jogador o que fazer, nos cinco capítulos. Cada etapa precisa de autorização própria.

| Etapa | Conteúdo | Situação |
|---|---|---|
| A1 | Auditoria | Concluída |
| A2 | Definições dos objetivos do capítulo 1 | Concluída |
| A3 | `ObjectiveManager`: estados e fatos, sem o jogo | Concluída |
| A4 | Ligação com os Signals do jogo | Concluída |
| A5 | Ponto salvo e morte | Concluída |
| B | Objetivo no canto da tela | Concluída |
| A6 | Validação do conjunto | Testes e FPS conferidos; falta o Eduardo jogar |
| C a E | Diário, dicas e mapa | Não autorizadas |

As decisões estão em [T49 e T50](DECISIONS.md#t49-objetivos-em-duas-classes).

## Missão 2: "Alguém passou aqui"

- **2A, no mapa atual: feita.** Avião, pedaço da carta, cortes de facão, tocha e entrada da fenda.
- **2B, na região 2, em três etapas**, cada uma com a sua autorização:
  - **2B-1, a travessia: feita.** Túnel de breu, troca de região, salvamento e um mapa de teste. Falta o Eduardo jogar.
  - **2B-2, a região 2 de verdade: aguarda autorização.** Terreno de 150 × 150 m, mata fechada, água, itens, bichos e cortes mais difíceis de seguir.
  - **2B-3, a segunda noite: aguarda autorização.** Cobertura de folhas, fogueira e cama em qualquer lugar, a pegada e o galho verde.

A história está em [NARRATIVE_AND_GAMEPLAY.md](NARRATIVE_AND_GAMEPLAY.md#dificuldade-crescente).

## Próximas fases (proposta)

A ordem é uma sugestão. **Nenhuma está autorizada**, e cada uma pode ser dividida.

| Fase | Conteúdo | Pronta quando |
|---|---|---|
| 14 | **Ameaças, plantas e diário** na região 1 | Cobras e aranhas avançam, com aviso; descobertas ficam registradas |
| 15 | **Capítulo 1 completo** e a saída "O céu" em versão simples | O jogo pode ser jogado do começo a um fim |
| 16 | **Região 2** e a passagem pela fenda | A troca de região não trava e conserva o estado |
| 17 | **Região 3** | O caminho curto e o longo funcionam |
| 18 | **Região 4** | Do morro se reconhecem as três saídas |
| 19 | **Região 5** e a comunidade | A pesquisa e a leitura crítica foram feitas antes |
| 20 | **Três saídas e epílogo** | Todas chegam ao mesmo encontro |
| 21 | **Acabamento:** abertura, menus, som, inglês e modelo definitivo | O jogo inteiro foi jogado por outra pessoa |

**A cada fase:** o que ela criar e que deva durar entra também no ponto salvo e em `test_save.gd`.

### Riscos do plano

| Risco | Cuidado |
|---|---|
| Quatro regiões novas são o maior custo | Provar a troca de região na Fase 16, antes de produzir as outras |
| O gerador de terreno faz só uma área | Adaptá-lo na Fase 16 |
| Muitos modelos e animações novos | Produzir por região, só o que ela usa |
| Representação indígena | Pesquisa e leitura crítica antes da Fase 19 |
| Repositório maior | Decidir o Git LFS antes da região 2 |
