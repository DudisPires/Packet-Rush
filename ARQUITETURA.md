# Packet Rush — Arquitetura e convenções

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
   preenche os cards e manda a `NetworkArea` instanciar os dispositivos.
3. O jogador liga os dispositivos com cabos na `NetworkArea`.
4. "Iniciar Transmissão": `level.gd` monta um `NetworkGraph` a partir dos cabos e
   chama o `NetworkSimulator`, que devolve rota, latência e (se falhar) o motivo.
5. `level.gd` anima os pacotes pela rota, atualiza o Status da Rede e o log.
6. Se o objetivo foi cumprido, abre o diálogo de vitória com 1–3 estrelas.

**Separação importante:** tudo em `scripts/sim/` é lógica pura (`RefCounted`),
sem depender de nós da árvore. Isso deixa as regras de rede fáceis de testar e
de mudar sem mexer na interface.

## Convenções

- **Identificadores em inglês** (convenção do Godot); **comentários, textos do jogo
  e chaves do JSON em português**.
- `snake_case` para arquivos, variáveis e funções; `PascalCase` para `class_name`.
- Um script por cena, com o mesmo nome (`card.tscn` ↔ `card.gd`).
- **UI por cenas simples + código:** os `.tscn` têm só a estrutura (containers e nós
  principais com *unique name* `%Nome`); cores e conteúdo dinâmico são definidos
  no script. Cores **sempre** vêm de `UIStyle` — nada de cor "solta" no código.
- Cards herdam de `Card` (`scenes/ui/card.gd`); para um card com comportamento
  próprio, crie um script `extends Card` e troque o script da instância no `.tscn`.
- Mensagens para o jogador passam pelo log (`ControlPanelLog.log_message`) e devem
  ser **didáticas**: dizer o que aconteceu e por quê, em termos de redes.

## Adicionando uma fase

1. Crie `jogo-packet-rush/levels/fase_N.json` (copie uma existente como modelo).
2. Adicione o caminho em `LEVEL_PATHS` em `autoload/game_state.gd`.
3. Ao exportar o jogo, inclua `*.json` em *Export → Resources → Filters to export
   non-resource files*, senão as fases não vão junto.
