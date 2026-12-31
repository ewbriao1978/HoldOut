# Direção de arte e referências da região

## Estilo

**Stylized Naturalistic**: naturalista, com formas e texturas simplificadas.

| Buscar | Evitar |
|---|---|
| Floresta densa, com espécies variadas | Vegetação distribuída de modo artificial |
| Luz natural e sombras coerentes | Cartoon exagerado ou aparência infantil |
| Neblina e sensação de profundidade | Fotorrealismo pesado |
| Rochas de formas naturais e água convincente | Texturas genéricas repetidas |

## Ambientes das regiões

**Planejado.** As cinco são ambientes diferentes da mesma floresta amazônica. Os tamanhos estão no [GDD](GDD.md#regiões).

| Região | Luz e clima | Espécies que a marcam |
|---|---|---|
| Clareira e igarapé | Aberta, com neblina leve | Açaizeiro, paxiúba, taperebá |
| Mata alta | Escura, poucos raios de sol | Angelim-vermelho, jacitara, cutia, guariba |
| Buritizal | Úmida, com reflexos na água | Buritizeiro, araras, sucuri |
| Morro de pedra | Sol forte, horizonte aberto | Bromélias, cactos |
| Rio e cachoeira | Brilho e névoa de água | Traíra, jacaré-coroa, rastros de onça |

## Personagem

Arthur Monteverde: homem comum de meia-idade, robusto, de barba curta e expressão cansada. Usa camisa polo cinza mescla, com pala preta na frente, vivo vermelho e um escudo no peito, jeans azul-escuro desbotado, botas e relógio, um pouco sujos por causa do acidente. O escudo é inventado para o jogo: montanha e sol em um triângulo dourado, sem marca nem clube real. A referência de tom é o sobrevivente maduro de jogos como *The Last of Us*, sem copiar o personagem.

### Proporções

Altura de 1,73 m, com pernas um pouco mais curtas e tronco mais longo, para um porte robusto. A barra da camisa cobre o quadril. O ajuste fica em `LEG_CUT`, no script `tools/build_provisional_human.py`: aumentar o valor encurta as pernas e mantém a altura total.

### Movimento dos braços

O braço se move como uma corrente: o ombro lidera, e braço, cotovelo e punho o seguem com atraso crescente. O cotovelo fecha ao avançar e abre ao recuar. Mover tudo ao mesmo tempo deixa o personagem duro. Os valores estão em `WALK_ARMS` e `RUN_ARMS`, no script `tools/build_provisional_human.py`.

### Rastejar

O peso fica nos antebraços. O cotovelo avança com o joelho oposto; uma perna finca o pé e empurra até esticar, enquanto a outra volta erguida e só se recolhe no fim. Nenhum apoio desliza. Ombros e bacia giram em sentidos contrários. Duas pernas abertas ao mesmo tempo ou cotovelos altos dão aparência de inseto. A técnica segue a descrição do [Exército dos EUA](https://www.armystudyguide.com/content/SMCT_CTT_Tasks/Skill_Level_1/0713260502-sl1-move-under.shtml), lida em resumo de busca.

### Texturas

`tools/human_textures.py` calcula cor e relevo pela posição de cada ponto no corpo. Por isso, a mescla e as costuras não têm emenda. Para mudar a roupa, altere as cores `GREY_LIGHT`, `GREY_DARK`, `YOKE`, `PIPING`, `DENIM` e `FADED`, ou o desenho do escudo, em `crest()`; rode `build_provisional_human.py` e importe de novo.

### Rosto

`tools/human_head.py` modela e pinta a cabeça. A forma é um perfil liso com relevos somados, em `surface()`; cada linha `add()` é uma parte do rosto. A textura é só dela, com 2048 pixels. Cabelo, barba, sobrancelhas e cílios são tiras finas com fios pintados, em `build_hair()`. O rosto é original: a referência enviada pelo Eduardo serviu de meta de qualidade, não de molde.

Os poros, pequenos demais para a textura, vêm de um ruído repetido, `skin_detail.tres`, que o shader aplica só na pele. A força fica em `detail_depth`.

A sujeira fica em uma camada própria: `dirt_amount`, em `character_body.tres` e `character_details.tres`, vai de 0 (limpo) a 1. No editor, a mudança aparece na hora, sem gerar nada.

**Planejado para o modelo definitivo:**

- mais ferimentos do acidente: hematomas e sangue seco (os arranhões do rosto já existem);
- roupa rasgada e molhada.

Ferimentos e desgaste devem poder mudar durante o jogo, para refletir a saúde e o tempo. Isso pede camadas separadas da textura de base, como já é a da sujeira.

## Limites técnicos

- Referência: GTX 1050 Ti com 4 GB, em 1280 × 720, a 30 FPS estáveis.
- Renderizador: Forward+. As medições estão em [ENVIRONMENT_SETUP.md](ENVIRONMENT_SETUP.md#desempenho-medido).
- A memória de vídeo e a folhagem sobreposta devem ser os principais limites. Cada conjunto novo de vegetação precisa ser medido na cena real.

## Som

O ambiente sonoro é parte da ambientação: insetos, aves, água, vento e chuva, variando com a hora e o lugar.

## Geografia de referência

O mapa é fictício. Estes dados orientam a coerência da paisagem.

| Aspecto | Referência | Uso no jogo | Fonte |
|---|---|---|---|
| Relevo | Colinas com vales encaixados, a altitudes de 150 a 200 m | Terreno ondulado, sem montanhas gigantes | [1] |
| Serras | Serras locais, cristas e pontões; o Monte Tumucumaque é um símbolo do parque | Uma silhueta distante e reconhecível | [1] |
| Inselbergs | Morros graníticos isolados, do tipo pão de açúcar, com bromélias e cactos | Marcos no horizonte e limites do mapa | [2] |
| Clima | Tropical superúmido, com um ou dois meses secos (setembro e outubro) | Chuva frequente e estação seca curta | [1] |
| Temperatura e chuva | Média de 25 °C; 2.000 a 3.250 mm por ano | Calor úmido constante | [2] |
| Rios | Bacias dos rios Jari, Oiapoque e Araguari | Igarapés que levam a rios maiores | [1] |
| Vegetação | Floresta de terra firme e floresta aluvial, de alto e baixo porte | Variar a mata conforme a distância da água | [1], [3] |
| Árvores gigantes | Angelim-vermelho, com exemplares acima de 80 m na região | Árvore emergente como referência visual | [4], [5] |

Os dados da fonte [2] vêm de um portal educativo e devem ser confirmados no plano de manejo do parque antes de virarem regra de jogo.

## Fauna e flora

Consulta feita em 30/12/2026 à base GBIF [6]. A coluna **AP** conta registros no Amapá. A coluna **Região** conta registros em um retângulo que cobre o parque e partes da Guiana Francesa e do Suriname.

Os números medem o esforço de coleta, **não a abundância**. Poucos registros não provam ausência, e um registro não prova que a espécie seja nativa.

### Animais

| Animal | Espécie | AP | Região | Avaliação |
|---|---|---|---|---|
| Onça-pintada | *Panthera onca* | 43 | 79 | Coerente |
| Cutia | *Dasyprocta leporina* | 303 | 844 | Coerente; boa primeira espécie |
| Paca | *Cuniculus paca* | 39 | 1189 | Coerente; hábito noturno |
| Quati | *Nasua nasua* | 16 | 49 | Coerente |
| Macaco-prego | *Sapajus apella* | 6 | 1521 | Coerente |
| Tucano | *Ramphastos tucanus* | 590 | 3753 | Coerente |
| Arara-vermelha | *Ara chloropterus* | 105 | 259 | Coerente |
| Araracanga | *Ara macao* | 103 | 582 | Coerente |
| Arara-canindé | *Ara ararauna* | 53 | 26 | Coerente |
| Jararaca | *Bothrops atrox* | 29 | 56 | Coerente; no jogo |
| Aranha-golias | *Theraphosa blondi* | 5 | 67 | Coerente; no jogo |
| Sucuri-verde | *Eunectes murinus* | 3 | 14 | Coerente; poucos registros |
| Capivara | *Hydrochoerus hydrochaeris* | 0 | 65 | Presente na região; confirmar no Amapá |
| Jacaré-açu | *Melanosuchus niger* | 18 | 0 | No Amapá, mas sem registro no retângulo |

O macaco-prego e a araracanga também já estão no jogo. A caninana (*Spilotes pullatus*) e a borboleta-azul (gênero *Morpho*) entraram na 0.15.1; falta confirmar os registros delas no Amapá.

**Comportamento usado como base:** a jararaca vibra a cauda e arma o corpo em S antes do bote [8], [9]. A aranha-golias chia esfregando as cerdas e ergue as patas da frente; vive em tocas, e a mordida dói, mas não costuma ser grave [10], [11]. Morrer por mordidas dela é exagero do jogo. As distâncias de alerta e de ataque foram ajustadas para jogar e não vêm das fontes.

Sugestões ainda não aprovadas:

- **Jacaré-coroa** (*Paleosuchus trigonatus*, 61 na região) ou **jacaretinga** (*Caiman crocodilus*, 71) combinam melhor com igarapés de floresta do que o jacaré-açu.
- **Anta** (*Tapirus terrestris*, 845), **guariba** (*Alouatta macconnelli*, 19) e **sagui-de-mãos-douradas** (*Saguinus midas*, 397) reforçam a identidade local.

### Acrescentadas no planejamento

**Planejado.** Consulta de 31/12/2026, só pelo nome científico. As contagens podem não ser comparáveis às das outras tabelas.

| Nome | Espécie | AP | Região | Uso no jogo e cuidado |
|---|---|---|---|---|
| Aranha-armadeira | *Phoneutria reidyi* | 8 | 20 | Inimiga; confirmar o comportamento |
| Sapo-garimpeiro | *Dendrobates tinctorius* | 76 | 277 | Não tocar; confirmar a toxicidade |
| Borboleta-azul | *Morpho menelaus* | 4 | 42 | Descoberta |
| Ingá | *Inga edulis* | 53 | 46 | Fruta; polpa comida crua [13] |
| Cupuaçu | *Theobroma grandiflorum* | 5 | 11 | Fruta; polpa comestível, solta-se quando madura [14] |
| Jacitara | *Desmoncus polyacanthos* | 9 | 32 | Cipó de espinhos curvos e frutos avermelhados ou alaranjados [15] |
| Palmeira de espinho | *Astrocaryum paramaca* | 20 | 83 | Fere; confirmar o visual dos espinhos |
| Comigo-ninguém-pode | *Dieffenbachia seguine* | 17 | 44 | Irrita a boca [16] |
| Dormideira | *Mimosa pudica* | 11 | 42 | Pista de passagem |
| Cipó-titica | *Heteropsis flexuosa* | 30 | 57 | Amarração [17] |
| Cuieira | *Crescentia cujete* | 5 | 9 | Cultivada; indica presença humana [18] |

A sucuri, a cutia, a traíra, o buriti e a castanheira, já listados, também estão no planejamento. O buriti pode ser amolecido em água [19].

**Cogumelos:** são fictícios, inspirados em formas reais, para o jogo não servir de guia de identificação.

**Liberdades do jogo:** cobras e aranhas são mais agressivas do que na natureza. A resina de breu-branco para acender fogo não foi confirmada e ficou de fora.

### Comunidade fictícia

Tiriyó, Katxuyana, Txikiyana, Wayana, Aparai e Wajãpi vivem na região real [20]. A comunidade do jogo é inventada e não usa os seus costumes, pinturas ou objetos. O visual só será definido depois de pesquisa e, de preferência, da leitura de alguém indígena.

### Peixes

| Peixe | Espécie | AP | Região | Avaliação |
|---|---|---|---|---|
| Traíra | *Hoplias malabaricus* | 95 | 234 | Coerente; boa primeira espécie |
| Trairão | *Hoplias aimara* | 55 | 217 | Coerente (sugestão) |
| Pacu | *Myloplus rhomboidalis* | 30 | 223 | Coerente |
| Tucunaré | *Cichla ocellaris* e *C. monoculus* | 29 | 43 | Coerente |
| Piranha-preta | *Serrasalmus rhombeus* | 39 | 62 | Coerente (sugestão); consta no guia do parque [7] |
| Piranha-vermelha | *Pygocentrus nattereri* | 19 | 6 | No Amapá; rara na região |
| Pirarucu | *Arapaima gigas* | 9 | 1 | Combina mais com lagos e várzeas |
| Tambaqui | *Colossoma macropomum* | 1 | 0 | Ligado a várzeas; evitar na primeira área |

### Plantas

| Planta | Espécie | AP | Região | Avaliação |
|---|---|---|---|---|
| Açaizeiro | *Euterpe oleracea* | 50 | 138 | Coerente; áreas úmidas; consta no guia [7] |
| Buritizeiro | *Mauritia flexuosa* | 46 | 26 | Coerente; áreas alagadas |
| Paxiúba | *Socratea exorrhiza* | 10 | 320 | Coerente (sugestão); raízes aparentes; consta no guia [7] |
| Taperebá | *Spondias mombin* | 8 | 7 | Coerente; fruta no jogo, ainda sem a árvore [12]. Confirmar em guia botânico a queda do fruto maduro |
| Bacaba | *Oenocarpus bacaba* | 8 | 118 | Coerente (sugestão) |
| Embaúba | *Cecropia obtusa* | 32 | 67 | Coerente; clareiras e bordas |
| Helicônia | *Heliconia acuminata* | 21 | 120 | Coerente; sub-bosque |
| Bromélia | *Guzmania lingulata* | 40 | 153 | Coerente; consta no guia [7] |
| Angelim-vermelho | *Dinizia excelsa* | 43 | 27 | Coerente (sugestão); identidade local forte |
| Castanheira | *Bertholletia excelsa* | 14 | 2 | No Amapá; rara na região |
| Vitória-régia | *Victoria amazonica* | 0 | 0 | Evitar na primeira área; exige água parada |

Os cipós são um grupo de muitas espécies. O guia [7] traz exemplos, como *Bauhinia guianensis*.

## Fontes

1. Araujo, A. P. de. *Montanhas do Tumucumaque: desafios de um Parque Nacional de grandes dimensões*. Dissertação de mestrado, USP, 2023. Reproduz dados do IEPA (2008). [PDF](https://www.teses.usp.br/teses/disponiveis/8/8135/tde-15022023-123113/publico/2022_AngelicaPastoriDeAraujo_VCorrig.pdf)
2. Portal São Francisco. *Parque Nacional de Tumucumaque*. Lido apenas em resumo de busca. [Página](https://www.portalsaofrancisco.com.br/meio-ambiente/parque-nacional-de-tumucumaque)
3. ((o))eco. *Natureza em estado bruto*. Reportagem sobre a primeira expedição científica. [PDF](https://www.oeco.org.br/wp-content/uploads/wp-post-to-pdf-enhanced-cache/1/873-oeco_10657.pdf)
4. Gazeta de S. Paulo. *Maior parque do Brasil tem árvores que passam de 80 metros de altura*. Lido apenas em resumo de busca. [Página](https://www.gazetasp.com.br/turismo/maior-parque-do-brasil-tem-arvores-que-passam-de-80-metros-de-altura/)
5. Jardim Botânico do Rio de Janeiro. *Lista de plantas do parque*. Lido apenas em resumo de busca. [Página](https://www.gov.br/jbrj/en/subjects/news/pn-montanhas-do-tumucumaque-and-flona-jamari-have-their-lists-published-in-the-catalog-of-plants-of-brazils-conservation-units)
6. GBIF. *Global Biodiversity Information Facility*. Consulta pela API de ocorrências. [Site](https://www.gbif.org/)
7. WWF-Brasil e parceiros. *Guia de campo BNC-Tumucumaque*. 1ª edição, 2014. [PDF](https://wwfbr.awsassets.panda.org/downloads/guia_de_campo_isbn_fev2016.pdf)
8. Estudo sobre o bote defensivo de *Bothrops*. Brazilian Journal of Biology. [Página](https://www.scielo.br/j/bjb/a/GcKrbKPwTntB5HRksQSBDyn/?lang=en)
9. University of the West Indies. *Bothrops atrox*, guia de espécies. [PDF](https://sta.uwi.edu/fst/lifesciences/sites/default/files/lifesciences/images/Bothrops_atrox%20-%20Mapepire%20Balsain%20or%20Fer-de-Lance.pdf)
10. Live Science. *Goliath birdeater*. [Página](https://www.livescience.com/56525-goliath-birdeater-spider-photos.html)
11. National Geographic. *Goliath birdeater tarantula*. [Página](https://www.nationalgeographic.com/animals/article/goliath-birdeater-tarantula-worlds-biggest-spider-science)
12. Embrapa. *Processamento e utilização da polpa de cajá*. Consumo da fruta in natura; lido apenas em resumo de busca. [PDF](https://www.alice.cnptia.embrapa.br/alice/bitstream/doc/942997/1/PROCESSAMENTOEUTILIZACAODAPOLPADECAJA.pdf)
13. Portal São Francisco. *Ingá*. [Página](https://www.portalsaofrancisco.com.br/inga)
14. Embrapa. *Cupuaçueiro na Amazônia*. [PDF](https://www.alice.cnptia.embrapa.br/alice/bitstream/doc/1176247/1/LV-CupuacueiroAmazonia-58-82.pdf)
15. ESALQ/USP. *Desmoncus polyacanthos*. [Página](https://www.esalq.usp.br/d-plant/node/2339)
16. MedlinePlus. *Dieffenbachia*. [Página](https://nlm.nih.gov/medlineplus/ency/article/002866.htm)
17. Embrapa. *Cipó-titica*. [PDF](https://www.infoteca.cnptia.embrapa.br/bitstream/doc/859448/1/doc95cipotitica.pdf)
18. USP. *A produção, uso e tradição das cuias na Amazônia*. [Página](https://revistas.usp.br/ceru/en/article/view/250529)
19. Slow Food. *Buriti*. [Página](https://www.fondazioneslowfood.com/en/ark-of-taste-slow-food/buriti/)
20. Iepé. *Cuidando do nosso bem viver no Tumucumaque Oeste*. [PDF](https://institutoiepe.org.br/wp-content/uploads/2024/01/oeste_cuidando-do-nosso-Bem-Viver-no-Tumucumaque-oeste.pdf)

As fontes 13 a 20 foram lidas apenas em resumo de busca.

**Para aprofundar:** o inventário biológico do parque (Bernard, E., ed., *RAP Bulletin of Biological Assessment* 48, Conservação Internacional) é a melhor fonte de espécies, mas o endereço oficial respondia 404 na data da consulta. O plano de manejo do ICMBio também não foi lido.
