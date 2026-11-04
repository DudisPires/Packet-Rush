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
```

Se `godot` não estiver no PATH, use o caminho completo do executável.

## Estrutura de pastas

```
jogo-packet-rush/
├─ autoload/game_state.gd      Autoload "GameState": fase atual e troca de cenas
├─ levels/*.json               Definição das fases (dados, sem código)
├─ assets/icons/               Sprites futuros (hoje os ícones são desenhados)
├─ scenes/
│  ├─ title/                   Tela de título (Jogar / Sair)
│  ├─ level/                   Cena da fase: junta UI + rede + simulação
│  ├─ devices/                 Dispositivos (cena base + uma cena por tipo)
│  ├─ network/                 Área da rede (grid), cabos e pacotes
│  └─ ui/                      Cards, log, estrelas, diálogo de vitória
└─ scripts/
   ├─ ui_style.gd              Cores e estilos (UIStyle)
   ├─ level_loader.gd          Lê o JSON da fase (LevelLoader)
   └─ sim/                     Lógica de rede pura (sem nós visuais)
```

## Fluxo geral

1. `title_screen` → `GameState.start_game()` → abre `level.tscn`.
2. `level.gd` pede ao `LevelLoader` o JSON de `GameState.get_current_level_path()`,
   preenche os cards e o painel Dispositivos (estoque da fase).
3. Introdução (`level.gd::_run_intro`, janelas do `InfoDialog`): boas-vindas (só ao
   clicar Jogar), conceito da fase e apresentação de cada dispositivo em
   `"introduz"`, que só então é desbloqueado no painel. "Repetir fase" pula isso.
4. O jogador arrasta dispositivos do painel para a `NetworkArea` (drag and drop do
   Godot: `PaletteEntry._get_drag_data` → `NetworkArea._drop_data`), move,
   devolve (clique direito) e liga com cabos.
5. "Iniciar Transmissão": `level.gd` confere se todos os obrigatórios estão na
   rede, monta um `NetworkGraph` a partir dos cabos e
   chama o `NetworkSimulator`, que devolve rota, latência e (se falhar) o motivo.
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
- Latência de um pacote = nº de cabos × `latencia_cabo` + `latency_ms` de cada
  switch/roteador no caminho (valores padrão nas cenas `switch.tscn`/`router.tscn`).
- Quando falha, o simulador descobre o motivo (sem cabo, host no meio do caminho,
  redes diferentes sem roteador) e devolve um texto didático para o log. O
  pacote anda até onde consegue (ex.: até o switch) e é descartado ali.
- Simplificações conscientes: roteador não tem interfaces/IPs por rede nem tabela
  de rotas; não há congestionamento nem perda aleatória (ainda).

## Vitória e estrelas

- Vitória: perdas ≤ `perdas_permitidas` **e** todo pacote entregue com latência
  ≤ `latencia_maxima`.
- Estrelas (`LevelData.stars_for_cables`): até `cabos_ideais` = 3, um cabo a mais
  = 2, mais que isso = 1.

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

## Painel Dispositivos

- Cada tipo mostra quantos ainda podem ser colocados (`x3`) e a marca
  **Obrigatório** quando algum restante é obrigatório.
- Escurecido = sem estoque nesta fase. Sombra + "Em breve" = ainda não apresentado
  (nenhuma fase até a atual o listou em `"introduz"`).

## Glossário

> **Ainda não liberado.** Com `Glossary.ENABLED = false` (em `scripts/glossary.gd`),
> os botões mostram "Glossário (Em breve)" e os termos marcados com o livro abrem
> só um aviso. Todo o código e os textos já estão prontos: para liberar, basta
> mudar a constante para `true`.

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

## Adicionando uma fase

1. Crie `jogo-packet-rush/levels/fase_N.json` (copie uma existente como modelo; o
   formato completo está comentado no topo de `scripts/level_loader.gd`).
   - `dispositivos` é o estoque; IPs/nomes são atribuídos na ordem da lista.
   - `posicao` opcional deixa um dispositivo fixo no cenário.
   - `obrigatorio` opcional (padrão: obrigatório se for origem/destino de pacote).
   - `introduz` lista tipos novos; o texto de apresentação vem de
     `levels/textos.json`.
2. Adicione o caminho em `LEVEL_PATHS` em `autoload/game_state.gd`.
3. Ao exportar o jogo, inclua `*.json` em *Export → Resources → Filters to export
   non-resource files*, senão as fases não vão junto.
