# Packet Rush

**Packet Rush** é um jogo de puzzle educativo sobre **Redes de Computadores**, feito em
[Godot 4.7](https://godotengine.org/). O jogador assume o papel de um administrador de
redes e precisa montar e conectar redes para que os pacotes de dados cheguem ao destino,
aprendendo conceitos como endereço IP, sub-rede, switch, roteamento, latência e perda
de pacotes na prática, e não com perguntas teóricas.

![Tela da Fase 2](docs/screenshot.png)

- **Plataforma:** PC
- **Público:** 14+ (classificação Livre)
- **Inspirações:** Poly Bridge, while True: learn(), Turing Complete

## Como jogar

Em cada fase você recebe um objetivo de transmissão e um estoque de dispositivos.

1. **Monte a rede:** arraste os dispositivos do painel **Dispositivos** (à esquerda) para
   o grid. Itens marcados como **Obrigatório** precisam estar na rede.
2. **Ligue os cabos:** clique em um dispositivo e depois em outro. Cada dispositivo tem
   um número limitado de portas (um computador tem só uma!).
3. **Transmita:** clique em **Iniciar Transmissão** e acompanhe os pacotes percorrendo
   os cabos. O **Status da Rede** mostra pacotes enviados, latência média e perdas.
4. **Aprenda com os erros:** se algo der errado, o **Painel de Controle** explica o
   motivo em termos de redes (ex.: "o switch só entrega pacotes dentro da mesma rede").
5. **Ganhe estrelas:** cumpra o objetivo dentro da latência máxima e das perdas
   permitidas. Quanto menos cabos usar, mais estrelas (de 1 a 3).

Antes de cada fase uma janela explica um conceito de redes, e cada dispositivo novo é
apresentado antes de ser desbloqueado. Termos marcados com o ícone de livro 📖 levam ao
**Glossário**, que também pode ser aberto pelo botão no topo da tela ou na capa.

### Controles

| Ação | Como fazer |
| --- | --- |
| Colocar dispositivo | Arrastar do painel Dispositivos para o grid |
| Mover dispositivo | Arrastar o dispositivo no grid |
| Devolver dispositivo ao painel | Clique direito no dispositivo |
| Criar cabo | Clicar em um dispositivo e depois em outro |
| Remover cabo | Clique direito no cabo |
| Cancelar seleção / fechar glossário | `Esc` |

### Fases atuais

| Fase | Conceito | Dispositivos |
| --- | --- | --- |
| 1 - Cabo Direto | O que é uma rede, pacotes, origem e destino | 2 computadores |
| 2 - Switch | Rede local (LAN), sub-rede | 3 computadores, 1 switch, 1 servidor |

## Como rodar localmente

### 1. Pré-requisitos

- [Godot Engine **4.7**](https://godotengine.org/download) (versão padrão, não precisa da
  versão .NET/C#). No Linux, o Godot é um único executável: basta baixar, extrair e dar
  permissão de execução (`chmod +x Godot_v4.7*`).
- Git (para clonar o repositório).

### 2. Clonar o repositório

```bash
git clone git@github.com:DudisPires/Packet-Rush.git
cd Packet-Rush
```

### 3. Abrir e jogar

**Pelo editor (recomendado):**

1. Abra o Godot.
2. No Gerenciador de Projetos, clique em **Importar** e escolha o arquivo
   `jogo-packet-rush/project.godot`.
3. Com o projeto aberto, aperte **F5** (ou o botão ▶ no canto superior direito) para jogar.

**Pela linha de comando** (troque `godot` pelo caminho do executável, se ele não estiver
no PATH):

```bash
# jogar direto
godot --path ./jogo-packet-rush

# abrir no editor
godot --path ./jogo-packet-rush -e
```

### 4. Checar erros sem abrir janela

Útil antes de fazer commit: carrega o projeto, roda a cena principal e sai, mostrando
erros de script no terminal.

```bash
godot --headless --path ./jogo-packet-rush --quit
godot --headless --path ./jogo-packet-rush res://scenes/level/level.tscn --quit-after 60
```

## Estrutura do projeto

```
Packet-Rush/
├─ ARQUITETURA.md        Arquitetura, convenções e como adicionar fases
├─ docs/                 Documento de design, mockup e capturas de tela
└─ jogo-packet-rush/     Projeto Godot
   ├─ levels/            Fases, textos e glossário em JSON (fácil de editar)
   ├─ scenes/            Cenas e scripts (título, fase, dispositivos, rede, UI)
   ├─ scripts/           Lógica de rede (grafo, BFS, regras) e utilitários
   └─ assets/            Ícones
```

Os detalhes de como o código está organizado, as regras da simulação e o passo a passo
para criar novas fases estão em **[ARQUITETURA.md](ARQUITETURA.md)**.

## Equipe

Eduardo Monteiro, Felipe Paiva, Davi Kreppel e Leonardo Vieira.
