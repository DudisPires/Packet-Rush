# Packet Rush: arquitetura e convenções

Jogo de puzzle educativo sobre Redes de Computadores feito em **Godot 4.7**.
O projeto Godot fica em `jogo-packet-rush/`; documentos de design ficam em `docs/`
(`docs/mockup.png` é a referência visual da interface).

## Como rodar e validar

```bash
# abrir no editor
godot --path ./jogo-packet-rush -e

# checar erros de script sem abrir janela (roda a cena principal e sai)
godot --headless --path ./jogo-packet-rush --quit

# rodar uma cena específica por alguns frames (útil para checar a fase)
godot --headless --path ./jogo-packet-rush res://scenes/level/level.tscn --quit-after 60

# abrir o editor de fases (ferramenta separada do jogo)
godot --path ./jogo-packet-rush res://tools/level_editor/level_editor.tscn

# jogar uma fase só, sem a campanha (é o que o botão "Testar no jogo" do editor faz)
godot --path ./jogo-packet-rush -- --fase=res://levels/fase_2.json
```

Se `godot` não estiver no PATH, use o caminho completo do executável.

## Estrutura de pastas

```
jogo-packet-rush/
├─ autoload/game_state.gd      Autoload "GameState": fase atual, troca de cenas e
│                              progresso salvo (estrelas por fase)
├─ levels/*.json               Fases, textos, glossário, catalogo.json (preços padrão)
│                              e fases.json (ordem da campanha)
├─ tools/level_editor/         Editor de fases (NÃO faz parte do jogo exportado)
├─ tools/cover/                Capa do jogo (gera docs/capa.png; também fora do jogo exportado)
├─ assets/icons/               Sprites futuros (hoje os ícones são desenhados)
├─ scenes/
│  ├─ title/                   Tela de título com a arte da capa animada (Jogar / Glossário / Sair / Editor)
│  ├─ level/                   Cena da fase: junta UI + rede + simulação
│  ├─ level_select/            Seleção de fases (estrelas e fases liberadas)
│  ├─ devices/                 Dispositivos (cena base + uma cena por tipo)
│  ├─ network/                 Área da rede (grid), cabos e pacotes
│  └─ ui/                      Cards, log, estrelas, diálogo de vitória
└─ scripts/
   ├─ ui_style.gd              Cores e estilos (UIStyle)
   ├─ level_loader.gd          Lê o JSON da fase (LevelLoader)
   ├─ catalog.gd               Itens/preços da loja e formatação em R$ (Catalog)
   ├─ effects/                 Efeitos especiais das fases (um script por efeito)
   └─ sim/                     Lógica de rede pura (sem nós visuais)
```

## Fluxo geral

1. `title_screen` → `GameState.start_game()` → abre `level_select.tscn` (seleção de
   fases). Cada fase libera quando a anterior tem ao menos 1 estrela; ao escolher uma,
   `GameState.start_level(i)` abre `level.tscn`.
2. `level.gd` pede ao `LevelLoader` o JSON de `GameState.get_current_level_path()`,
   preenche os cards e a Loja; os dispositivos da fase ficam fixos no mapa.
3. Introdução (`level.gd::_run_intro`, janelas do `InfoDialog`): boas-vindas (só ao
   clicar Jogar), conceito da fase e apresentação de cada dispositivo em
   `"introduz"`, que só então é desbloqueado na Loja. "Repetir fase" pula isso.
4. O jogador compra itens arrastando da Loja para a `NetworkArea` (drag and drop do
   Godot: `PaletteEntry._get_drag_data` → `NetworkArea._drop_data` →
   `place_device(model_id)`), move, devolve (clique direito, reembolso total) e liga
   com cabos. Toda ação que passaria do orçamento é recusada com uma mensagem;
   o sinal `NetworkArea.cost_changed` atualiza Gasto/Saldo e os preços da Loja.
5. "Iniciar Transmissão": `LevelData.generate_packets` sorteia os pacotes desta
   transmissão (veja "Pacotes sorteados" abaixo). Para **cada pacote**, `level.gd` chama os efeitos especiais
   (`before_packet`), monta um `NetworkGraph` a partir dos cabos e das ligações Wi-Fi
   (`NetworkArea.get_wireless_links`) e chama o `NetworkSimulator`, que devolve rota,
   latência e (se falhar) o motivo. A rota é recalculada por pacote porque um efeito
   pode derrubar um servidor ou romper um cabo no meio da transmissão. No fim, as
   falhas temporárias são desfeitas (`EffectContext.clear_failures`).
6. `level.gd` anima os pacotes pela rota, atualiza o Status da Rede e o log.
7. Se o objetivo foi cumprido, abre o diálogo de vitória com 1–3 estrelas.

**Separação importante:** tudo em `scripts/sim/` é lógica pura (`RefCounted`),
sem depender de nós da árvore. Isso deixa as regras de rede fáceis de testar e
de mudar sem mexer na interface.

## Regras da simulação (`scripts/sim/network_simulator.gd`)

- A rota é achada por **BFS** (menor número de saltos). O estado da busca é
  `(dispositivo, já passou por roteador?)`.
- Computadores e servidores **não repassam** pacotes; só switches e roteadores.
- Origem e destino na mesma `/24` → basta cabo direto ou switch.
  Em `/24` diferentes → a rota precisa passar por pelo menos um roteador.
- Cada ligação do grafo tem latência própria: cabo = `latencia_cabo` da fase,
  Wi-Fi = `latencia_wifi` do catálogo. Latência de um pacote = soma das ligações +
  `latency_ms` de cada switch/roteador no caminho (`switch.tscn`/`router.tscn`).
- **Wi-Fi:** todo computador a até `alcance` metros de um roteador ganha uma ligação
  sem fio com ele (não ocupa porta). Servidores e switches só se ligam por cabo.
- Quando falha, o simulador descobre o motivo (sem cabo, host no meio do caminho,
  redes diferentes sem roteador) e devolve um texto didático para o log. O
  pacote anda até onde consegue (ex.: até o switch) e é descartado ali.
- Simplificações conscientes: roteador não tem interfaces/IPs por rede nem tabela
  de rotas; não há congestionamento nem perda aleatória (ainda).

## Pacotes sorteados

- A fase só define **quantos** pacotes cada transmissão envia (`quantidade_pacotes`,
  ajustável no editor; padrão 30). Origem e destino são sorteados **a cada pacote e a
  cada transmissão**, entre os computadores e servidores do mapa:
  computador → computador, computador → servidor, servidor → computador
  (servidor não envia para servidor).
- **Cada computador e servidor envia pelo menos 1 pacote** (em ordem aleatória); o
  restante sai de remetentes sorteados. Por isso `quantidade_pacotes` precisa ser ≥ o
  número de computadores + servidores (o carregador e o editor acusam o erro).
- O jogador **não sabe** antes quem vai falar com quem: nada é anunciado. A rede
  precisa ligar todos a todos. O log só mostra a rota de cada par quando ele aparece.
- Com muitos pacotes, o intervalo entre envios encurta (`MAX_SEND_SECONDS` em
  `level.gd`) para a transmissão não demorar demais. Pacotes que saem de um servidor
  são desenhados em amarelo.
- O antigo formato `"pacotes": [{ "origem", "destino", "quantidade" }]` não é mais
  aceito; o editor converte ao abrir uma fase antiga.

## Vitória e estrelas

- Vitória: perdas ≤ `perdas_permitidas` **e** todo pacote entregue com latência
  ≤ `latencia_maxima`.
- Estrelas (`LevelData.stars_for_cost`): gasto até `custo_ideal` = 3, até `custo_bom`
  (padrão: `custo_ideal` + 25%) = 2, acima disso = 1.
- O melhor resultado de cada fase fica salvo em `user://progresso.cfg`
  (`GameState.record_result`), indexado pelo nome do arquivo da fase (ex.: `fase_3`).
  Assim, mudar a ordem em `fases.json` não bagunça o progresso. Fases abertas pelo
  botão "Testar no jogo" do editor não salvam progresso.

## Orçamento e custos

- Preços em `levels/catalogo.json`: `itens` (id, tipo, nome, detalhe, preço, portas,
  `alcance` do Wi-Fi), `cabo_ethernet_por_metro`, `metros_por_celula` e `latencia_wifi`.
- Gasto = equipamentos comprados + cabos. O cabo mede o caminho inteiro (com as
  curvas), em metros arredondados para cima (`Cable.meters_for_path`).
- Dispositivos da fase (computadores e, se o criador quiser, switches/roteadores já
  instalados) são do cenário: custo zero, não podem ser movidos nem devolvidos.
- **Servidores** podem ser fixos (colocados pelo criador no editor, com selo FIXO) ou
  comprados na Loja (item `servidor_basico`). `servidores_minimos` é quantos servidores
  precisam estar na rede, contando os fixos; sem eles a transmissão não começa. Um
  servidor comprado recebe um IP livre na rede dos computadores (a partir de .100).
- **Servidor espelho (redundância)**: se o servidor de um pacote está fora do ar (DDoS)
  ou inalcançável (cabo rompido no caminho), outro servidor da rede que esteja no ar e
  alcançável assume o pacote, e o painel avisa. É assim que o jogador mitiga as perdas.
- `"trafego": "servidores"` (editor: aba Objetivo, "Só cliente-servidor"): os pacotes vão
  só de computador para servidor e de servidor para computador; não há pacotes entre
  computadores. Sem essa chave, o sorteio inclui PC → PC.

## Mapa, paredes e cabos com curvas

- `tamanho` = [largura, altura] da área jogável em células (de 6x4 a 40x24; padrão
  17x9). Dispositivos ficam de 1 até largura/altura. O tabuleiro do jogo é escalado e
  centralizado para caber no painel (`NetworkArea._fit_board`); por isso a entrada do
  mouse passa por `_to_board()`.
- `obstaculos` (regras em `scripts/sim/map_geometry.gd`, classe `MapGeometry`):
  - **Parede** `{ "tipo": "parede", "de": [x, y], "ate": [x, y], "espessura": m }`:
    linha com espessura (0,1 a 3 m), pode ser diagonal. **Cabo pode atravessar ou correr
    por dentro**, pagando o adicional `cabo_parede_por_metro` (catálogo, padrão R$ 15/m,
    ajustável por fase) por metro dentro da parede, no mínimo 1 m por travessia
    (`MapGeometry.wall_meters`). Wi-Fi passa por paredes finas e é barrado por paredes
    com 0,5 m ou mais (`WIFI_BLOCK_THICKNESS_M`).
  - **Bloco** `{ "tipo": "bloco", "posicao": [x, y], "tamanho": [l, a] }`: retângulo
    maciço; barra cabo e Wi-Fi. O formato antigo de "parede" retangular vira bloco.
  - Nenhum dos dois aceita dispositivo em cima (meia célula de folga).
  - Paredes têm pontas quadradas e, onde se encontram (L, T, cruz, ou com blocos),
    são desenhadas fundidas, sem contorno atravessando o encaixe
    (`MapGeometry.draw_obstacles`). No editor, a ponta de uma parede nova gruda na
    ponta ou na linha de uma parede próxima, mesmo com o grid livre (cruz verde).
  - **Borda do mapa** (`MapGeometry.board_size`): largura+1 por altura+2 células (folga
    de 1 nas laterais e em cima, 2 embaixo para os nomes). É a mesma no jogo e no
    editor (linha azul); paredes e blocos podem ir até ela, dispositivos ficam de 1 até
    largura/altura (o editor recusa e marca em vermelho o que ficar fora).
- Posições podem ser fracionárias (ex.: `[3.5, 2.5]`), para plantas que não seguem o
  grid. No jogo, o botão **Grid** (canto de baixo do mapa, `NetworkArea.snap_enabled`)
  liga/desliga o encaixe: desligado, comprar, mover equipamentos e fazer curvas aceitam
  qualquer posição em passos de 0,1 célula (`FREE_STEP`); as regras de distância,
  paredes e blocos continuam valendo.
- **Câmera:** roda do mouse dá zoom (0,6x a 3x) mantendo o ponto sob o cursor;
  arrastar um espaço vazio (ou com o botão do meio) move a câmera, sem deixar o mapa
  sair de vista; o botão "Ajustar visão" volta ao enquadramento inicial
  (`NetworkArea.zoom_at`, `reset_view`, `_handle_camera`). Funciona também durante a
  transmissão.
- **Selo FIXO:** tudo que o criador coloca no editor é fixo. Dispositivos mostram o
  selo de cadeado "FIXO" sempre; paredes e blocos mostram ao passar o mouse (numa
  planta com muitas paredes, o selo em todas poluiria o mapa). O Painel de Controle
  explica o selo quando a fase começa (`Device.draw_fixed_badge`).
- **Fios por trechos** (`scenes/network/cable.gd`): o fio é uma linha de pontos
  (`Cable.path`) com um dispositivo em cada ponta, ou ponta solta (`null`).
  - Construção **em partes**: clique num dispositivo e depois em pontos vazios; cada
    trecho clicado já vira fio de verdade (cobrado, com ponta solta) até você clicar num
    destino. Um rótulo junto ao cursor mostra metros (e metros em parede) e o preço do
    próximo trecho; vermelho se passar do saldo. Clique direito desfaz o último trecho
    (devolve o dinheiro). Esc ou clicar de novo na origem encerra e o fio fica no mapa
    com ponta solta (`NetworkArea._add_bend`, `_undo_last_segment`).
  - Clique direito num fio pronto remove **só o trecho** sob o mouse (destacado em
    vermelho); o resto vira pedaços com ponta solta (amarelos, com anel na ponta), que
    continuam custando e ocupando porta, mas não levam pacotes
    (`NetworkArea.remove_cable_segment`). Shift + clique direito remove o fio inteiro.
  - Clique no anel de uma ponta solta continua o fio dali (`try_extend`).
  - Mover um equipamento é recusado se algum cabo dele passar a atravessar um bloco.
    O pacote animado segue o desenho do cabo.
- **Carinha dos computadores:** o ícone do computador tem um rosto pixelado
  (`DeviceIcon.face`: feliz, falando, surpreso, triste; cada expressão é um pequeno
  desenho em "pixels" no `device_icon.gd`). Ao enviar um pacote o computador faz a
  animação de falar (`Device.talk`, boca abrindo e fechando, sem texto); quem recebe
  fica surpreso (`Device.react("surpreso")`); se o pacote se perde, o remetente fica
  triste por um instante.

## Fibra óptica

- Dois tipos de cabo (`Catalog.CABLE_ETHERNET` e `CABLE_FIBER`), escolhidos clicando na
  Loja (`DevicePalette.select_cable` → `NetworkArea.cable_type`). Um fio guarda o seu
  tipo (`Cable.cable_type`); continuar um fio solto mantém o tipo dele.
- Ethernet: R$ 10/m, sem custo fixo. Fibra: **custo inicial por cabo** (R$ 120) + metro
  mais barato (R$ 6/m) e o pacote leva só 30% do atraso (`fibra_fator_latencia`). Em
  trechos curtos o Ethernet compensa; em trechos longos, a fibra. Valores em
  `catalogo.json` (`cabo_fibra_inicial`, `cabo_fibra_por_metro`), ajustáveis por fase em
  `"precos"`. Ao cortar um trecho, o custo inicial fica num pedaço só.
- A fibra só está à venda se a `"loja"` da fase tiver `"cabo_fibra"` (no editor: caixa
  "Fibra óptica" na aba Loja e preços). Ela não conta para a regra "loja vazia = vende
  tudo": `"loja": ["cabo_fibra"]` vende todos os equipamentos liberados e a fibra. As
  fases sem `"cabo_fibra"` (1 a 8) não vendem fibra.

## Distâncias grandes

- Fase com `"distancias_grandes": true`: cada quadrado vale `"metros_por_quadrado"`
  metros (padrão 10) e os equipamentos, cabos e pacotes aparecem a 60%
  (`LevelData.BIG_DEVICE_SCALE`); a distância mínima entre equipamentos diminui na mesma
  proporção e o zoom máximo aumenta. Cabos ficam proporcionalmente mais caros e o Wi-Fi
  (alcance em metros) fica pequeno no mapa. No editor: aba Objetivo, "Escala do mapa".

## Rede guardada por fase

- Tudo que o jogador monta (equipamentos comprados, fios com tipo, curvas e pontas
  soltas) é guardado a cada mudança em `user://redes.json`
  (`NetworkArea.export_network` → `GameState.save_network`) e restaurado quando a fase
  é aberta de novo, pelo "Repetir" ou pela seleção de fases (`import_network`). O que
  não couber mais (fase mudada no editor, sem saldo, sem porta) é ignorado e avisado.
  O botão "Limpar rede" devolve tudo. No modo teste do editor fica só na memória.

## Tela de título

- Usa a arte da capa (`scenes/title/cover_art.gd`, classe `CoverArt`) animada: os
  pacotes andam pelos cabos, os computadores piscam de vez em quando e os botões ficam
  no lugar das etiquetas (`CoverArt.MENU_POSITION`). Easter egg: clicar num computador
  deixa ele surpreso. A bolinha do logo (`LogoIcon`) vai a um canto sorteado, entra no
  quadradinho, some e recomeça. A capa (`tools/cover`) usa a mesma arte, parada.
- Embaixo da linha de botões fica o botão **Editor de Fases**, visível só quando o jogo
  roda pelo Godot (`GameState.can_open_level_editor`).

## Convenções

- **Identificadores em inglês** (convenção do Godot); **comentários, textos do jogo
  e chaves do JSON em português**.
- `snake_case` para arquivos, variáveis e funções; `PascalCase` para `class_name`.
- Um script por cena, com o mesmo nome (`card.tscn` ↔ `card.gd`).
- **UI por cenas simples + código:** os `.tscn` têm só a estrutura (containers e nós
  principais com *unique name* `%Nome`); cores e conteúdo dinâmico são definidos
  no script. Cores **sempre** vêm de `UIStyle`, nada de cor "solta" no código.
- Cards herdam de `Card` (`scenes/ui/card.gd`); para um card com comportamento
  próprio, crie um script `extends Card` e troque o script da instância no `.tscn`.
- Mensagens para o jogador passam pelo log (`ControlPanelLog.log_message`) e devem
  ser **didáticas**: dizer o que aconteceu e por quê, em termos de redes.

## Loja

- Mostra todos os itens do catálogo com o preço. Preço em vermelho = não cabe no saldo.
- "Fora de estoque" = o item não está na `"loja"` desta fase. Sombra + "Em breve" =
  tipo ainda não apresentado (nenhuma fase até a atual o listou em `"introduz"`).

## Glossário

> **Liberado.** `Glossary.ENABLED = true` (em `scripts/glossary.gd`). Com `false`,
> os botões mostram "Glossário (Em breve)" e os termos marcados com o livro abrem
> só um aviso.

- Termos em `levels/glossario.json` (`id`, `termo`, `categoria`, `texto`), lidos por
  `scripts/glossary.gd` (classe `Glossary`) e exibidos pelo `GlossaryPanel`
  (botão "Glossário" na capa e no topo da fase).
- Em **qualquer texto** do jogo (JSON das fases, `textos.json`, o próprio
  glossário), marque um termo com `[g=endereco_ip]endereço IP[/g]`. Ele vira um
  link com ícone de livro que abre o glossário naquele termo.
- Para um `RichTextLabel` novo aceitar esses links: `label.text =
  Glossary.linkify(texto)` e `Glossary.connect_links(label)`. Nos cards, use
  `Card.add_rich_line()`, que já faz isso.
- O painel se registra no grupo `glossary_panel`, então o link funciona em qualquer
  cena que tenha um `GlossaryPanel`.

## Editor de fases (`tools/level_editor/`)

Ferramenta **separada do jogo**: nenhuma cena do jogo abre o editor, e ele não deve ir
no jogo exportado. Abra pelo botão **Editor de Fases** do menu principal (visível só
quando o jogo roda pelo Godot, `GameState.can_open_level_editor()`) ou com:

```bash
godot --path ./jogo-packet-rush res://tools/level_editor/level_editor.tscn
```

O botão **Menu** do editor volta para a capa (perguntando antes se houver alterações
não salvas) e recarrega a ordem da campanha, caso ela tenha mudado.

- **Barra de cima:** abrir uma fase de `levels/`, criar uma nova, nome do arquivo,
  "Na campanha" (inclui/retira a fase de `levels/fases.json`), Validar, Salvar e
  **Testar no jogo** (salva e abre o jogo direto nessa fase, em outra janela).
- **Geral:** nome, objetivo, dica, conceitos, janela de conceito e duas listas de tipos:
  - **Apresentados** (`introduz`): janela explicando o dispositivo + liberação na Loja.
  - **Desbloqueados** (`desbloqueados`): já liberados na Loja desde o início, sem janela.
  O que não estiver em nenhuma das duas aparece na Loja como "Em breve". Fases antigas
  sem `desbloqueados` usam o que as fases anteriores da campanha apresentaram; o editor
  preenche a lista ao abrir uma fase assim.
- **Objetivo:** orçamento, metas de 3 e 2 estrelas, latência máxima, perdas
  permitidas, latência por cabo e a quantidade de pacotes por transmissão (mostra o
  mínimo para o mapa atual). Origem e destino não são escolhidos: são sorteados no jogo.
  O objetivo aparece em até 4 linhas no jogo; o editor avisa se o texto for longo.
- **Loja e preços:** o que está à venda (nenhum marcado = tudo que estiver apresentado
  ou desbloqueado fica à venda; marcar alguns limita a esses; liberar um tipo na aba
  Geral já põe os itens dele à venda) e o **preço desta fase** de cada item, do
  cabo e do adicional de cabo em parede. O preço padrão aparece só para leitura: ele vem
  de `levels/catalogo.json` e só muda editando esse arquivo.
- **Efeitos:** adicionar/remover efeitos especiais e ajustar os parâmetros de cada um.
  O formulário é gerado a partir de `get_param_defs()` do efeito.
- **Mapa:** escolha Computador, Servidor, Switch ou Roteador em "Colocar" e clique no
  mapa; arraste para mover, clique direito para remover. Para o jogador comprar
  servidores além dos fixos, aumente "Servidores obrigatórios" (aba Objetivo) e ponha o
  Servidor à venda.
  - **Parede:** arraste de um ponto a outro; a espessura vem do campo "Espessura da
    parede (m)" (0,1 = fina, 1+ = grossa). Pode ser diagonal; deixe vãos para portas.
  - **Bloco:** arraste de um canto ao outro (obstáculo maciço).
  - **Encaixar no grid:** ligado, tudo cai nas interseções; desligado, posição livre em
    passos de 0,1 m (para plantas como salas e corredores).
  - Sem ferramenta, clicar numa parede seleciona; o painel abaixo do mapa mostra o
    tamanho e a espessura (editável) e o botão Remover. Clique direito remove direto.
  - **Tamanho** (canto direito) muda largura e altura; o retângulo claro é a área
    jogável. Abaixo do mapa ficam id, nome, IP, portas e alcance do Wi-Fi do
    dispositivo selecionado. **Zoom:** roda do mouse; botão do meio arrasta o mapa;
    "Ajustar" volta ao mapa inteiro.
- A validação usa o mesmo `LevelLoader.parse` do jogo (dispositivo fora do mapa ou em
  cima de parede, servidores obrigatórios sem servidor à venda, perdas maiores que os
  pacotes...) e ainda avisa sobre IPs repetidos, objetivo longo e itens à venda de um
  tipo que o jogador ainda não conheceu (apareceriam como "Em breve").
- Ao abrir uma fase antiga com servidor fixo, o editor converte: tira o servidor do
  mapa, põe o Servidor à venda e ajusta "Servidores obrigatórios".
- Para achar o `custo_ideal`, use "Testar no jogo" e monte a solução mais barata.
- Ao exportar o jogo: exclua `tools/*` em *Export → Resources → Filters to exclude*
  e inclua `*.json` em *Filters to export non-resource files* (senão as fases não vão).

O formato do JSON está comentado no topo de `scripts/level_loader.gd`, caso precise
editar uma fase à mão.

## Preços por fase

- `levels/catalogo.json` guarda o **preço padrão** de cada item e do metro de cabo.
  Mudar ali vale para todas as fases.
- Uma fase pode sobrescrever preços só para ela com `"precos": { "switch_4": 80,
  "cabo_ethernet_por_metro": 15 }`. O que não estiver em `precos` usa o padrão.
- No código, peça sempre o preço à fase: `LevelData.item_price(id)` e
  `LevelData.cable_price_per_meter()`.

## Efeitos especiais (`scripts/effects/`)

Na fase: `"efeitos": [{ "tipo": "ataque_ddos", "parametros": { "chance": 100, ... } }]`.
Parâmetros que faltarem usam o padrão do efeito. A fase pode ter vários efeitos.

| Efeito (`tipo`) | O que faz | Parâmetros |
| --- | --- | --- |
| `ataque_ddos` | Um servidor no ar (fixo ou comprado), sorteado, sai do ar; pacotes para ele se perdem se não houver espelho | `chance` (%, sorteada a cada ataque), `pacote_inicio`, `duracao_pacotes` (0 = até o fim), `intervalo_pacotes` (0 = um ataque só; senão, pacotes entre o fim de um ataque e o começo do próximo) |
| `rompimento_cabo` | Obras: um cabo aleatório do jogador deixa de funcionar (e é consertado depois de `duracao_pacotes`) | `chance` (%), `pacote_inicio`, `duracao_pacotes` (0 = até o fim), `intervalo_pacotes` (0 = um rompimento só; senão, pacotes entre o conserto e o próximo rompimento), `so_fibra` (true = só rompe cabos de fibra óptica), `apenas_infraestrutura` (só cabos entre switches e roteadores; se não houver nenhum, vale qualquer cabo) |
| `interferencia` | Reduz o alcance do Wi-Fi na fase toda | `reducao_alcance` (%) |

Como funciona:

- `LevelEffect` (`level_effect.gd`) é a base. Cada efeito declara nome, descrição
  (mostrada ao jogador numa janela "EVENTO ESPECIAL"), parâmetros
  (`get_param_defs()`) e reage a ganchos: `on_level_start`, `on_transmission_start`,
  `before_packet(ctx, número_do_pacote)` e `on_transmission_end`.
- Os efeitos só mexem na rede pelo `EffectContext` (`effect_context.gd`): derrubar e
  restaurar dispositivos (`take_down`), romper cabos (`cut_cable`), mudar o alcance
  do Wi-Fi, sortear alvos (`pick_device`, `pick_cable`) e escrever no log (`notify`).
- O simulador trata dispositivo fora do ar (não repassa nem recebe) e ignora cabo
  rompido. O jogo desenha "FORA DO AR" e "ROMPIDO".

**Criando um efeito novo:**

1. Crie `scripts/effects/meu_efeito.gd` com `extends LevelEffect` e sobrescreva
   `get_id`, `get_display_name`, `get_description`, `get_param_defs` e os ganchos
   que precisar (veja `ddos_attack.gd` como modelo).
2. Registre em `EffectRegistry.SCRIPTS` (`effect_registry.gd`): `"meu_efeito": preload(...)`.
3. Pronto: o efeito aparece no editor com o formulário dos parâmetros. Se ele precisar
   de algo que o `EffectContext` ainda não oferece, acrescente o método lá.

## Adicionando uma fase

Use o editor de fases (acima). A ordem da campanha fica em `levels/fases.json`.

## Capa do jogo (`tools/cover/`)

`docs/capa.png` (1920x1080) é desenhada pela cena `tools/cover/cover.tscn`, que usa a
mesma arte da tela de título (`scenes/title/cover_art.gd`), parada e com as etiquetas.
Para mudar, edite `cover_art.gd` (posições dos dispositivos, cabos, pacotes e textos
estão em constantes no topo) e gere de novo, da pasta do projeto Godot:

```bash
godot --path . -s res://tools/cover/render_cover.gd
# versão maior, em 4K (16:9):
godot --path . -s res://tools/cover/render_cover.gd -- 3840
```

