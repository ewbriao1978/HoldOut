# Histórico de mudanças

As versões seguem o formato `MAIOR.MENOR.CORREÇÃO`.

## 0.5.0 (30/12/2026)

### Adicionado

- Primeira área, com 150 × 150 m (Fase 6A): colinas, mirante, leito do igarapé e limites naturais.
- Chão com folhas secas, terra e pedra, misturadas por um shader.
- Gerador do terreno e teste automático que percorre o mapa inteiro.

### Alterado

- O jogo começa na clareira da queda. A área de teste virou uma cena usada só pelos testes.
- Itens em ladeira: a altura desconta a inclinação, e o personagem se ajusta ao terreno para pegá-los.

### Corrigido

- O corpo não acompanhava o giro inicial do personagem dado na cena.
- Rastejo: os pés deslizavam 58 cm por ciclo. Agora cada pé finca, empurra e volta à frente fora do chão, e o cotovelo fica no ponto de apoio. A velocidade passou de 0,5 para 0,45 m/s.

## 0.4.0 (30/12/2026)

### Adicionado

- Pegar itens (Fase 5C): destaque, comando na tela, aproximação e coleta, em pé, agachado ou rastejando.
- Cinco animações de pegar, escolhidas pela altura do item e pela postura. A mão alcança o ponto exato com cinemática inversa.
- Três itens de teste: pedra, galho seco e garrafa d'água.
- Teste automático da coleta.

## 0.3.0 (30/12/2026)

### Adicionado

- Agachar e rastejar (Fase 5B), com animações próprias e passagem gradual entre as posturas.
- Rastejo sobre os antebraços: o cotovelo avança com o joelho oposto, uma perna empurra e a outra é arrastada.
- Colisor que acompanha a postura. O personagem só se levanta se houver espaço, e o jogo avisa quando não há.
- Recuo sem girar ao rastejar, para sair de passagens estreitas.
- Câmera que acompanha a altura do corpo.
- Duas passagens baixas na área de teste, de 1,30 m e de 70 cm.
- Teste automático das posturas.

## 0.2.0 (30/12/2026)

### Adicionado

- Personagem humano provisório: homem de meia-idade, barba curta, camisa de mangas dobradas e botas, com esqueleto e animações próprios (Fase 5A).
- Braços em cadeia: ombro, cotovelo e punho se movem com atraso, e os dedos dobram.
- Pulo em fases: agachar, impulsionar, encolher as pernas, estendê-las e amortecer.
- Andar, correr, pular e subir degraus de até 30 cm, com teclado e mouse ou controle.
- Stamina, com aviso visual, corporal e sonoro quando falta força para pular.
- Câmera em terceira pessoa sobre o ombro, que desvia de paredes.
- Área de teste com degraus, rampas, raízes, paredes, árvores e escada de pedra.
- Árvores provisórias (emergente com sapopemas e cipós, árvore de dossel e touceira de açaí) e escada de pedra com musgo, com texturas próprias.
- Suavização de serrilhado MSAA 2x.
- Testes automáticos de stamina, movimento e câmera.
- Documentação técnica, GDD e referências da região (Fase 4).

## 0.1.0 (30/12/2026)

### Adicionado

- Projeto Godot 4.8 com renderizador Forward+ e física Jolt.
- Cena inicial com chão, céu, sol, neblina e câmera fixa.
- Textos em português, com o inglês preparado e desativado.
- Testes automáticos da cena principal e das traduções.
