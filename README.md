# opencode-ask-chat

> A one-command **ask chat** for [OpenCode](https://opencode.ai) V2: a separate
> session with its own composer, so questions never pollute your plan/build
> conversation. Clean history or a full fork — your choice.

<!-- Uso em português logo abaixo. / Portuguese usage below. -->

## Why

OpenCode's built-in `/btw` answers a single side question in a dialog and
discards it. Subagent child sessions are **read-only** in the TUI (the composer
belongs to the parent), so you can't keep asking follow-ups there. `ask-chat`
solves that by creating a **real top-level session** you type into, and taking
you straight to it.

It can optionally be grounded by ai-memory: new sessions receive the project
briefing automatically on SessionStart, and the `ask` agent falls back to
`memory_briefing` when needed.

## Requirements

- OpenCode **V2** (TUI)
- An agent to answer questions. This repo ships one:
  [`examples/agents/ask.md`](examples/agents/ask.md). The installer copies it to
  `~/.config/opencode/agents/ask.md` (or point `options.agent` at any agent you
  already have).
- **Optional:** ai-memory installed and connected, so new ask sessions receive
  the project briefing automatically (the plugin does not depend on it).

## Install

Three ways, pick one.

### 1. Let your OpenCode agent install it (recommended)

Open OpenCode in any project, make sure you are in a write-capable agent
(Build), and paste:

```
Install the opencode-ask-chat plugin following this runbook:
https://raw.githubusercontent.com/jorgeluisrezende/opencode-askchat/main/docs/INSTALL-RUNBOOK.md
Use the model opencode-go/hy4-flash (change it if I ask for another one).
```

The agent downloads the repo, merges the plugin entry into your `cli.json`
without touching your other settings, installs the example agent, and tells you
what changed. The runbook it follows is
[`docs/INSTALL-RUNBOOK.md`](docs/INSTALL-RUNBOOK.md).

### 2. Shell installer

From a terminal (or inside the TUI's shell mode: type `!` then the command):

```sh
curl -fsSL https://raw.githubusercontent.com/jorgeluisrezende/opencode-askchat/main/install.sh \
  | bash -s -- --model opencode-go/hy4-flash
```

From a clone:

```sh
./install.sh --model opencode-go/hy4-flash --mode clean --lang pt-BR
```

Flags: `--model provider/model[#variant]`, `--mode clean|fork`, `--agent ID`,
`--lang TAG`, `--no-bg`, `--no-context`, `--dir PATH`, `--uninstall`. The
installer is idempotent: it replaces only its own entry in `cli.json` (and in
`opencode.json(c)` for the context plugin) and keeps existing files.

By default it registers the package as
`github:jorgeluisrezende/opencode-askchat#main`, so OpenCode updates it on
startup and every 24h without reinstalling (`opencode plugin check/update`
forces it). `--dir PATH` is dev mode: it registers a local checkout instead
and disables auto-update.

### 3. Manual

```jsonc
// ~/.config/opencode/cli.json (CLI settings, not opencode.json)
{
  "plugins": [
    {
      "package": "github:jorgeluisrezende/opencode-askchat#main",
      "options": {
        "mode": "clean",
        "agent": "ask",
        "model": "opencode-go/hy4-flash"
      }
    }
  ]
}
```

A package spec (npm name, `github:owner/repo#branch`, or an absolute directory)
goes in `package` - never `src/tui.ts`. OpenCode only exposes TUI features
through a package's `exports` (`"./tui"`), and a bare `.ts` file path is treated
as a server-only plugin. Following a branch (`#main`) makes OpenCode update the
package automatically; a local directory path pins it. Then copy
`examples/agents/ask.md` to `~/.config/opencode/agents/` (and optionally
`examples/commands/ask-bg.md` to `~/.config/opencode/commands/`).

The token-trimming context hook is a **server** plugin, shipped as a companion
package in `context-plugin/`. Server plugins go in the `plugins` array of
`opencode.json(c)` instead:

```jsonc
// ~/.config/opencode/opencode.jsonc
{
  "plugins": [{
    "package": "github:jorgeluisrezende/opencode-askchat#main::path:context-plugin",
    "options": { "agent": "ask" }
  }]
}
```

`install.sh` adds this entry automatically; `--no-context` skips it.

The context plugin takes its own options: `agent` (which agent it applies to,
default `"ask"`), `tools` (tool schemas dropped from the request), `prune`
(tool outputs pruned, default `["shell"]`) and `keepChars` (how much of the
current turn's output is kept, default `4000`).

**Restart the TUI** after adding or upgrading a TUI plugin.

### Options

| Option   | Default   | Description                                                        |
| -------- | --------- | ------------------------------------------------------------------ |
| `mode`   | `"clean"` | What `/ask` does: `"clean"` (empty session) or `"fork"` (copy the current session's history). |
| `agent`  | `"ask"`   | Agent ID used in the ask chat.                                      |
| `model`  | unset     | Fixed model: `provider/model` or `provider/model#variant`. Unset uses the session default. |
| `lang`   | unset     | Language tag (e.g. `"pt-BR"`). Injects a one-line synthetic directive on chat open fixing the reply language; unset follows the question's language. |
| `link`   | `true`    | Inject a short origin summary (parent session, project, recent topics) into the new chat as a synthetic message — the model reads it, no model turn is spent. |
| `prompt` | `true`    | Send the text typed after the command as the first question.       |
| `debug`  | `false`   | Show a toast when the plugin loads (diagnostics).                   |

### Optional: quick one-off questions

[`examples/commands/ask-bg.md`](examples/commands/ask-bg.md) adds `/ask-bg`, a
fire-and-forget question in a background child session (the report comes back to
your session). Copy it to `~/.config/opencode/commands/ask-bg.md`.

## Usage

| Command | What it does |
| ------- | ------------ |
| `/ask [question]` | Opens the ask chat. Follows `options.mode`. |
| `/ask-clean [question]` | Always opens a **clean** session (empty history). |
| `/ask-fork [question]` | Always opens a **fork** of the current session (full history), switched to the ask agent. |

Default keybinds: **Ctrl+Alt+A** opens `/ask`, **Ctrl+Alt+Shift+A** opens
`/ask-fork`. (If your terminal swallows those combos, the slash commands always
work.)

Inside the chat, just keep typing — it is an ordinary session, so follow-ups
are natural. Close the tab to leave; your plan/build session is untouched.

## How it works

- `clean`: `POST /api/session` with `{ agent, model? }` → a new top-level
  session.
- `fork`: `POST /api/session/{current}/fork` (no `before` = full history), then
  `POST /api/session/{id}/agent` and `POST /api/session/{id}/model` to switch it
  to the ask agent and the configured model.
- Then the plugin focuses the new session tab (`context.ui.tabs.focus`), or
  navigates to it when tabs are disabled.
- In `clean` mode with `link` on, a synthetic message (`POST .../synthetic`,
  `resume: false`) tells the new chat which session/project it came from and
  what the recent topics were — context without a model turn.
- When `options.lang` is set, the plugin also injects a one-line synthetic
  directive fixing the reply language — again without a model turn, and it
  works even if the user kept their own `ask` agent file.
- With ai-memory installed, the SessionStart hook injects the project briefing.
- With the server-side context plugin loaded (`opencode.jsonc`), ask requests
  are trimmed before dispatch: tool schemas the ask agent never uses are
  dropped, and old shell outputs are replaced by a one-line placeholder (the
  current turn's output is kept, clipped). Stored history is never modified.

Nothing is sent to a model to dispatch the command; the work is entirely
client-side plus plain session API calls.

## Notes and limitations

- TUI plugin APIs are the fastest-moving part of OpenCode. If an update breaks
  the plugin, run `/plugins` in the TUI (it shows each plugin's state/error) and
  check `~/.local/share/opencode/log/opencode.log`.
- Free models on OpenCode's default provider train on request data. For
  questions, prefer a cheap paid model on your provider (e.g.
  `opencode-go/hy4-flash`) and set it with `options.model`.
- The `ask` agent in the examples is lean: no edits, no subagents, no skill
  loading, and `steps: 8` so long tangents get cut short. Shell is
  inspection-only: a short allowlist of read-only commands runs directly and
  anything else is denied (it never asks for permission). MCP tools are locked
  behind approval by default, except ai-memory; MCP mutations are denied. It
  may use the web (search needs a provider; TinyFish works without a key), and
  routes through project memory tools (ai-memory or similar) only when they
  exist. Adjust its permissions to taste.
- Forking copies the transcript, so it costs the same context as the original
  session. Prefer `clean` for general questions.

## Dev tools (not part of the installed bundle)

The `dev/` directory ships measurement tooling for developing this plugin.
`install.sh` never **loads** it — the files ship in the clone, but nothing
references them.

- **Usage recorder** — `dev/usage-plugin/` is a server plugin that subscribes
  to `message.updated` and appends one JSON line per completed assistant
  message (`ts`, `messageID`, `sessionID`, `agent`, `model`,
  `tokens_in/out/reasoning`, `cache_read/write`, `cost`) to
  `${XDG_DATA_HOME:-~/.local/share}/opencode/usage/snapshots.jsonl`.
  Load it locally via the `plugins` array in `opencode.json(c)` (server
  plugins do not go in `cli.json`):

  ```jsonc
  { "plugins": [{ "package": "/absolute/path/to/opencode-askchat/dev/usage-plugin" }] }
  ```

- **Report** — `dev/usage_report.py` aggregates the snapshots by
  day/agent/model (sums tokens and cost, prints a table). Run it directly or
  via the `/usage` command (`dev/commands/usage.md`, copy it to
  `~/.config/opencode/commands/` and adjust the script path). This is how you
  validate "ask before vs after" or "ask vs plan" token usage.
- **Tests** — `python3 -m unittest discover -s dev -p "test_*.py"` covers the
  report script, the installer's `--lang` handling and its context-plugin merge
  into `opencode.json(c)` end-to-end (it runs `install.sh` against a temporary
  `XDG_CONFIG_HOME`).

## License

MIT.

---

# opencode-ask-chat (Português)

> Um **chat ask** com um comando só para o OpenCode V2: uma sessão separada,
> com composer próprio, para perguntas não poluírem sua conversa de
> plan/build. Histórico limpo ou fork completo — você escolhe.

## Por quê

O `/btw` nativo responde uma pergunta única num diálogo e descarta. Sessões
filhas de subagentes são **somente leitura** no TUI (o composer pertence ao
pai), então não dá para continuar perguntando nelas. O `ask-chat` cria uma
**sessão de nível primário** de verdade, onde você digita, e já te leva para
ela.

Se o ai-memory estiver configurado, o briefing do projeto entra sozinho no
SessionStart da sessão nova.

## Requisitos

- OpenCode **V2** (TUI)
- Um agente para responder. O repo inclui um:
  [`examples/agents/ask.md`](examples/agents/ask.md). O instalador copia para
  `~/.config/opencode/agents/ask.md` (ou aponte `options.agent` para um agente
  que você já tenha).
- **Opcional:** ai-memory instalado e conectado, para o briefing do projeto
  entrar sozinho nas sessões novas (o plugin não depende dele).

## Instalação

Três formas, escolha uma.

### 1. Deixe o agente do seu OpenCode instalar (recomendado)

Abra o OpenCode em qualquer projeto, confirme que está num agente com escrita
(Build) e cole:

```
Instale o plugin opencode-ask-chat seguindo este runbook:
https://raw.githubusercontent.com/jorgeluisrezende/opencode-askchat/main/docs/INSTALL-RUNBOOK.md
Use o modelo opencode-go/hy4-flash (troque se eu pedir outro).
```

O agente baixa o repo, mescla a entrada no seu `cli.json` sem tocar nas outras
configurações, instala o agente de exemplo e informa o que mudou. O runbook que
ele segue é [`docs/INSTALL-RUNBOOK.md`](docs/INSTALL-RUNBOOK.md).

### 2. Instalador shell

Num terminal (ou no modo shell do TUI: digite `!` e o comando):

```sh
curl -fsSL https://raw.githubusercontent.com/jorgeluisrezende/opencode-askchat/main/install.sh \
  | bash -s -- --model opencode-go/hy4-flash
```

De um clone:

```sh
./install.sh --model opencode-go/hy4-flash --mode clean --lang pt-BR
```

Flags: `--model provedor/modelo[#variante]`, `--mode clean|fork`, `--agent ID`,
`--lang TAG`, `--no-bg`, `--no-context`, `--dir CAMINHO`, `--uninstall`. O
instalador é idempotente: substitui só a própria entrada no `cli.json` (e no
`opencode.json(c)` para o plugin de contexto) e preserva arquivos existentes.

Por padrão registra o pacote como
`github:jorgeluisrezende/opencode-askchat#main`: o OpenCode atualiza no startup
e a cada 24h, sem reinstalar (`opencode plugin check/update` força). `--dir
CAMINHO` é modo dev: registra um checkout local e desliga o auto-update.

### 3. Manual

```jsonc
// ~/.config/opencode/cli.json (configuração do CLI, não do opencode.json)
{
  "plugins": [
    {
      "package": "github:jorgeluisrezende/opencode-askchat#main",
      "options": {
        "mode": "clean",
        "agent": "ask",
        "model": "opencode-go/hy4-flash"
      }
    }
  ]
}
```

Uma spec de pacote (nome npm, `github:dono/repo#branch` ou diretório absoluto)
vai em `package` - nunca `src/tui.ts`. O OpenCode só expõe recursos de TUI
pelos `exports` do pacote (`"./tui"`), e um caminho de arquivo `.ts` cru é
tratado como plugin só de servidor. Seguir uma branch (`#main`) faz o OpenCode
atualizar o pacote sozinho; caminho local fica fixo. Depois copie
`examples/agents/ask.md` para `~/.config/opencode/agents/` (e, se quiser,
`examples/commands/ask-bg.md` para `~/.config/opencode/commands/`).

O hook de contexto que poda tokens é um plugin de **servidor**, distribuído
como pacote companheiro em `context-plugin/`. Plugins de servidor entram no
array `plugins` do `opencode.json(c)`, não no `cli.json`:

```jsonc
// ~/.config/opencode/opencode.jsonc
{
  "plugins": [{
    "package": "github:jorgeluisrezende/opencode-askchat#main::path:context-plugin",
    "options": { "agent": "ask" }
  }]
}
```

O `install.sh` adiciona essa entrada sozinho; `--no-context` pula.

O plugin de contexto aceita opções próprias: `agent` (a qual agente se aplica,
padrão `"ask"`), `tools` (schemas de ferramentas removidos do request), `prune`
(saídas podadas, padrão `["shell"]`) e `keepChars` (quanto da saída do turno
atual é mantido, padrão `4000`).

**Reinicie o TUI** depois de adicionar ou atualizar o plugin.

### Opções

| Opção    | Padrão    | Descrição                                                          |
| -------- | --------- | ------------------------------------------------------------------ |
| `mode`   | `"clean"` | O que o `/ask` faz: `"clean"` (sessão vazia) ou `"fork"` (copia o histórico da sessão atual). |
| `agent`  | `"ask"`   | ID do agente usado no chat.                                        |
| `model`  | ausente   | Modelo fixo: `provedor/modelo` ou `provedor/modelo#variante`. Sem isso, usa o padrão da sessão. |
| `lang`   | ausente   | Tag de idioma (ex.: `"pt-BR"`). Injeta uma diretiva sintética de 1 linha na abertura do chat, fixando o idioma das respostas; sem isso, o modelo segue o idioma da pergunta. |
| `link`   | `true`    | Injeta no chat novo um resumo da origem (sessão pai, projeto, últimos assuntos) como mensagem sintética — o modelo lê, sem gastar turno. |
| `prompt` | `true`    | Envia o texto digitado após o comando como primeira pergunta.      |
| `debug`  | `false`   | Mostra um toast ao carregar o plugin (diagnóstico).                 |

### Opcional: perguntas relâmpago

[`examples/commands/ask-bg.md`](examples/commands/ask-bg.md) adiciona
`/ask-bg`, uma pergunta em sessão filha em background (o relatório volta para
sua sessão). Copie para `~/.config/opencode/commands/ask-bg.md`.

## Uso

| Comando | O que faz |
| ------- | --------- |
| `/ask [pergunta]` | Abre o chat ask, seguindo `options.mode`. |
| `/ask-clean [pergunta]` | Sempre abre uma sessão **limpa** (histórico vazio). |
| `/ask-fork [pergunta]` | Sempre abre um **fork** da sessão atual (histórico completo), trocado para o agente ask. |

Atalhos padrão: **Ctrl+Alt+A** abre `/ask`, **Ctrl+Alt+Shift+A** abre
`/ask-fork`. Se o terminal engolir essas combinações, os comandos de barra
sempre funcionam.

Dentro do chat, é só continuar digitando — é uma sessão comum, então perguntas
encadeadas são naturais. Feche a aba para sair; sua sessão de plan/build fica
intacta.

## Como funciona

- `clean`: `POST /api/session` com `{ agent, model? }` → sessão nova de nível
  primário.
- `fork`: `POST /api/session/{atual}/fork` (sem `before` = histórico completo),
  depois `POST /api/session/{id}/agent` e `POST /api/session/{id}/model` para
  trocar o agente e fixar o modelo.
- Depois o plugin foca a aba da sessão nova (`context.ui.tabs.focus`), ou
  navega até ela quando abas estão desabilitadas.
- No modo `clean` com `link` ligado, uma mensagem sintética
  (`POST .../synthetic`, `resume: false`) diz ao chat novo de qual
  sessão/projeto ele veio e quais foram os últimos assuntos — contexto sem
  gastar turno.
- Com `options.lang` definido, o plugin também injeta uma diretiva sintética
  de 1 linha fixando o idioma das respostas — igualmente sem gastar turno, e
  funciona mesmo se o usuário tiver um agente `ask` próprio.
- Com o ai-memory instalado, o hook SessionStart injeta o briefing do projeto.
- Com o plugin de contexto (servidor) carregado pelo `opencode.jsonc`, os
  requests do ask são podados antes do envio: schemas de ferramentas que o ask
  nunca usa são removidos, e saídas antigas de shell viram um placeholder de 1
  linha (a do turno atual fica, truncada). O histórico gravado não é alterado.

Nada é enviado a um modelo para despachar o comando; é tudo cliente + chamadas
de API de sessão.

## Limitações

- A API de plugins do TUI é a parte mais volátil do OpenCode. Se uma atualização
  quebrar, rode `/plugins` no TUI (mostra estado/erro de cada plugin) e veja
  `~/.local/share/opencode/log/opencode.log`.
- Modelos grátis do provider padrão do OpenCode treinam nos seus dados. Para
  perguntas, prefira um modelo pago barato do seu provider (ex.:
  `opencode-go/hy4-flash`) e configure via `options.model`.
- O agente `ask` dos exemplos é enxuto: sem edição, sem subagentes, sem
  carregar skills, e `steps: 8` para cortar tangentes longas. O shell é só de
  inspeção: uma allowlist curta de comandos de leitura roda direto e o resto é
  negado (nunca pede permissão). Ferramentas MCP ficam travadas atrás de
  aprovação por padrão, exceto ai-memory; mutações via MCP são negadas. Pode
  usar a web (busca precisa de um provider; TinyFish funciona sem chave) e só
  roteia por ferramentas de memória (ai-memory ou similar) quando elas existem.
  Ajuste as permissões ao seu gosto.
- Fork copia o transcript, então custa o mesmo contexto da sessão original.
  Prefira `clean` para perguntas gerais.

## Dev tools (fora do bundle instalado)

O diretório `dev/` traz ferramentas de medição para desenvolver o plugin. O
`install.sh` nunca **carrega** nada dele — os arquivos existem no clone, mas
nada os referencia.

- **Gravador de uso** — `dev/usage-plugin/` é um plugin server que escuta
  `message.updated` e grava uma linha JSON por mensagem de assistente
  completada (`ts`, `messageID`, `sessionID`, `agent`, `model`,
  `tokens_in/out/reasoning`, `cache_read/write`, `cost`) em
  `${XDG_DATA_HOME:-~/.local/share}/opencode/usage/snapshots.jsonl`.
  Carregue localmente pelo array `plugins` do `opencode.json(c)` (plugins
  server não vão no `cli.json`):

  ```jsonc
  { "plugins": [{ "package": "/caminho/absoluto/opencode-askchat/dev/usage-plugin" }] }
  ```

- **Relatório** — `dev/usage_report.py` agrega os snapshots por
  dia/agente/modelo (soma tokens e custo, imprime tabela). Rode direto ou
  pelo comando `/usage` (`dev/commands/usage.md`, copie para
  `~/.config/opencode/commands/` e ajuste o caminho do script). É assim que
  você valida "ask antes vs depois" ou "ask vs plan" em tokens.
- **Testes** — `python3 -m unittest discover -s dev -p "test_*.py"` cobre o
  script de relatório, o `--lang` do instalador e o merge do plugin de contexto
  no `opencode.json(c)` de ponta a ponta (roda o `install.sh` contra um
  `XDG_CONFIG_HOME` temporário).

## Licença

MIT.
