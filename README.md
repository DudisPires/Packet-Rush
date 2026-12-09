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

Ao clicar em **Jogar**, a tela de **seleção de fases** mostra todas as fases, as estrelas
já conquistadas e quais estão liberadas: cada fase abre quando a anterior é concluída, e
o progresso fica salvo.

Em cada fase os computadores e servidores já estão no mapa, e você recebe um objetivo
de transmissão e um **orçamento**. O desafio é conectar tudo gastando o mínimo possível.

1. **Compre equipamentos:** arraste switches, roteadores e **servidores** da **Loja** (à
   esquerda) para o grid. Cada item tem um preço; servidores são caros, e a fase diz
   quantos você precisa ter.
2. **Ligue os cabos:** clique em um dispositivo e depois em outro. Para fazer **curvas**
   (por exemplo, contornar uma parede), clique em pontos vazios do grid antes de clicar
   no destino. O cabo é cobrado **por metro** do caminho inteiro (1 quadrado = 1 m).
   Cada dispositivo tem um número limitado de portas (um computador tem só uma!).
   Um rótulo junto ao cursor mostra os metros e o preço enquanto você constrói.
   Cabos podem **atravessar paredes** ou passar por dentro delas, pagando um pouco mais
   por metro; **blocos** maciços não deixam passar. Paredes grossas também barram o
   Wi-Fi. Tudo que tem o selo 🔒 **FIXO** faz parte do cenário da fase e não pode ser
   movido nem removido.
3. **Use o Wi-Fi:** computadores dentro do círculo de alcance de um roteador se conectam
   sem cabo. O roteador precisa de um cabo até o resto da rede.
4. **Transmita:** clique em **Iniciar Transmissão** e acompanhe os pacotes. Você não sabe
   quem vai falar com quem: cada pacote tem origem e destino sorteados (computador ↔
   computador, computador → servidor, servidor → computador), então a rede precisa ligar
   todo mundo. O **Status da Rede** mostra pacotes enviados, latência média e perdas.
5. **Aprenda com os erros:** se algo der errado, o **Painel de Controle** explica o
   motivo em termos de redes (ex.: "o switch só entrega pacotes dentro da mesma rede").
6. **Ganhe estrelas:** cumpra o objetivo dentro da latência máxima e das perdas
   permitidas. Quanto menos gastar, mais estrelas (de 1 a 3).

Antes de cada fase uma janela explica um conceito de redes, e cada dispositivo novo é
apresentado antes de ser desbloqueado. Termos marcados com o ícone de livro 📖 abrem
o **Glossário** direto na explicação daquele termo.

### Controles

| Ação | Como fazer |
| --- | --- |
| Comprar equipamento | Arrastar da Loja para o grid |
| Mover equipamento comprado | Arrastar o equipamento no grid |
| Devolver equipamento (reembolso total) | Clique direito no equipamento |
| Criar cabo | Clicar em um dispositivo e depois em outro |
| Fazer curva no cabo | Durante a criação, clicar em pontos vazios do grid |
| Desfazer o último trecho | Clique direito durante a criação (devolve o dinheiro do trecho) |
| Parar no meio (fio fica com ponta solta) | `Esc`, ou clicar de novo no dispositivo de origem |
| Continuar um fio com ponta solta | Clicar no anel amarelo da ponta |
| Zoom | Roda do mouse (aproxima na direção do cursor) |
| Mover a câmera | Arrastar um espaço vazio do mapa, ou arrastar com o botão do meio |
| Voltar à visão inicial | Botão **Ajustar visão** (canto do mapa, aparece com zoom) |
| Encaixar no grid / posição livre | Botão **Grid** (canto de baixo do mapa): livre = passos de 0,1 m para equipamentos e curvas |
| Remover um trecho do cabo | Clique direito no trecho (o resto fica com ponta solta) |
| Remover o cabo inteiro | Shift + clique direito no cabo |
| Escolher o tipo de cabo | Clicar em **Cabo Ethernet** ou **Fibra óptica** na Loja |
| Recomeçar a rede do zero | Botão **Limpar rede** (canto de baixo do mapa) |
| Cancelar seleção | `Esc` |

### Fases atuais

| Fase | Conceito | No mapa | À venda |
| --- | --- | --- | --- |
| 1 - Cabo Direto | O que é uma rede, pacotes, origem e destino | 2 computadores | só cabo |
| 2 - Rede LAN | Rede local (LAN), switch, mesma sub-rede | 3 computadores | switch de 4 e de 8 portas |
| 3 - Servidor | Servidor, modelo cliente-servidor | 3 computadores e 1 switch | servidor (1 obrigatório) |
| 4 - Matriz e Filial | Redes diferentes, roteador, gateway e Wi-Fi | 6 computadores e 2 switches em 2 redes, separados por uma parede | switch e roteador |
| 5 - Três Redes | Sub-redes separadas, portas limitadas, saltos extras | 7 computadores em 3 redes, separados por paredes | switch, roteador e servidor (1 obrigatório) |
| 6 - Topologia | Topologia em estrela e em árvore, switches ligados entre si | 11 computadores num corredor com 4 salas | switch de 4 e de 8 portas, servidor (1 obrigatório) |
| 7 - Redundância | Redundância, topologia em anel, perda de pacotes. Evento: **rompimento de cabo** | 7 computadores em 3 salas com redes diferentes, separadas por paredes | switch e roteador |
| 8 - Desafio do Campus | Tudo junto. Eventos: **interferência** no Wi-Fi e **ataque DDoS** | 9 computadores em 2 redes, dos dois lados de um prédio que bloqueia cabos | switch, roteador e servidor (2 obrigatórios) |
| 9 - AAGIS no Campus | Servidor central, fibra óptica em longas distâncias, rede de vários prédios | 9 computadores em prédios espalhados pelo morro e 2 servidores fixos, em escala de distâncias grandes | switch e fibra óptica |
| 10 - Obras em SJDR | Obras que rompem fibra, redundância com servidor espelho, fibra x Ethernet. Evento: **rompimento de cabo** (só fibra, repetido) | 6 casas pela cidade, um córrego no meio e o servidor da Ynos | switch, roteador, servidor e fibra óptica |

### Glossário

O **Glossário** pode ser aberto pelo botão na capa ou no topo de cada fase, e também
clicando em qualquer termo marcado com o livro 📖. Ele reúne 27 termos de redes,
organizados em categorias:

| Categoria | Termos |
| --- | --- |
| Fundamentos | Rede de computadores, pacote, origem e destino, cabo de rede, fibra óptica, porta de rede, rede local (LAN), Wi-Fi, modelo cliente-servidor, topologia de rede |
| Endereçamento | Endereço IP, sub-rede, máscara de sub-rede, gateway padrão, DHCP, endereço MAC |
| Dispositivos | Computador (host), servidor, switch, roteador |
| Desempenho | Latência, salto (hop), perda de pacotes |
| Falhas e segurança | Redundância, servidor espelho, interferência eletromagnética, ataque DDoS |

Os termos ficam em `jogo-packet-rush/levels/glossario.json` e podem ser editados sem
mexer no código.

Os preços ficam em `jogo-packet-rush/levels/catalogo.json` (valores iniciais da proposta
de jogabilidade, a balancear nos playtests).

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

### 5. Criar fases

O projeto tem um **editor de fases** separado do jogo. Nele se define o mapa, o
orçamento, os objetivos, os preços da fase e os efeitos especiais (ataque DDoS,
rompimento de cabo, interferência no Wi-Fi), com um botão para testar a fase no jogo.

Com o jogo rodando pelo Godot, use o botão **Editor de Fases** no menu principal (o
botão **Menu** do editor volta para a capa). Também dá para abrir o editor direto:

```bash
godot --path ./jogo-packet-rush res://tools/level_editor/level_editor.tscn
```

O botão não aparece no jogo exportado: lá a pasta das fases é somente leitura.

Detalhes em [ARQUITETURA.md](ARQUITETURA.md#editor-de-fases-toolslevel_editor).

## Estrutura do projeto

```
Packet-Rush/
├─ ARQUITETURA.md        Arquitetura, convenções e como adicionar fases
├─ docs/                 Documento de design, mockup, capturas de tela e a capa (capa.png)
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
