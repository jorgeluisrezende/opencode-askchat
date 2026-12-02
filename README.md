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
./install.sh --model opencode-go/hy4-flash --mode clean
```

Flags: `--model provider/model[#variant]`, `--mode clean|fork`, `--agent ID`,
`--no-bg`, `--dir PATH`, `--uninstall`. The installer is idempotent: it
replaces only its own entry in `cli.json`, keeps existing files, and uses the
checkout itself when run from a clone.

### 3. Manual

```jsonc
// ~/.config/opencode/cli.json (CLI settings, not opencode.json)
{
  "plugins": [
    {
      "package": "/absolute/path/to/opencode-askchat",
      "options": {
        "mode": "clean",
        "agent": "ask",
        "model": "opencode-go/hy4-flash"
      }
    }
  ]
}
```

Point `package` at the **package directory**, not at `src/tui.ts`. OpenCode only
exposes TUI features through a package's `exports` (`"./tui"`), and a bare `.ts`
file path is treated as a server-only plugin. Then copy
`examples/agents/ask.md` to `~/.config/opencode/agents/` (and optionally
`examples/commands/ask-bg.md` to `~/.config/opencode/commands/`).

**Restart the TUI** after adding or upgrading a TUI plugin.

### Options

| Option   | Default   | Description                                                        |
| -------- | --------- | ------------------------------------------------------------------ |
| `mode`   | `"clean"` | What `/ask` does: `"clean"` (empty session) or `"fork"` (copy the current session's history). |
| `agent`  | `"ask"`   | Agent ID used in the ask chat.                                      |
| `model`  | unset     | Fixed model: `provider/model` or `provider/model#variant`. Unset uses the session default. |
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
- With ai-memory installed, the SessionStart hook injects the project briefing.

Nothing is sent to a model to dispatch the command; the work is entirely
client-side plus plain session API calls.

## Notes and limitations

- TUI plugin APIs are the fastest-moving part of OpenCode. If an update breaks
  the plugin, run `/plugins` in the TUI (it shows each plugin's state/error) and
  check `~/.local/share/opencode/log/opencode.log`.
- Free models on OpenCode's default provider train on request data. For
  questions, prefer a cheap paid model on your provider (e.g.
  `opencode-go/hy4-flash`) and set it with `options.model`.
- The `ask` agent in the examples is read-only (no edits, no shell) and may use
  the web. Adjust its permissions to taste.
- Forking copies the transcript, so it costs the same context as the original
  session. Prefer `clean` for general questions.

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
./install.sh --model opencode-go/hy4-flash --mode clean
```

Flags: `--model provedor/modelo[#variante]`, `--mode clean|fork`, `--agent ID`,
`--no-bg`, `--dir CAMINHO`, `--uninstall`. O instalador é idempotente: substitui
só a própria entrada no `cli.json`, preserva arquivos existentes e usa o próprio
checkout quando rodado de um clone.

### 3. Manual

```jsonc
// ~/.config/opencode/cli.json (configuração do CLI, não do opencode.json)
{
  "plugins": [
    {
      "package": "/caminho/absoluto/para/opencode-askchat",
      "options": {
        "mode": "clean",
        "agent": "ask",
        "model": "opencode-go/hy4-flash"
      }
    }
  ]
}
```

Aponte `package` para o **diretório do pacote**, não para `src/tui.ts`. O
OpenCode só expõe recursos de TUI pelos `exports` do pacote (`"./tui"`), e um
caminho de arquivo `.ts` cru é tratado como plugin só de servidor. Depois copie
`examples/agents/ask.md` para `~/.config/opencode/agents/` (e, se quiser,
`examples/commands/ask-bg.md` para `~/.config/opencode/commands/`).

**Reinicie o TUI** depois de adicionar ou atualizar o plugin.

### Opções

| Opção    | Padrão    | Descrição                                                          |
| -------- | --------- | ------------------------------------------------------------------ |
| `mode`   | `"clean"` | O que o `/ask` faz: `"clean"` (sessão vazia) ou `"fork"` (copia o histórico da sessão atual). |
| `agent`  | `"ask"`   | ID do agente usado no chat.                                        |
| `model`  | ausente   | Modelo fixo: `provedor/modelo` ou `provedor/modelo#variante`. Sem isso, usa o padrão da sessão. |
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
- Com o ai-memory instalado, o hook SessionStart injeta o briefing do projeto.

Nada é enviado a um modelo para despachar o comando; é tudo cliente + chamadas
de API de sessão.

## Limitações

- A API de plugins do TUI é a parte mais volátil do OpenCode. Se uma atualização
  quebrar, rode `/plugins` no TUI (mostra estado/erro de cada plugin) e veja
  `~/.local/share/opencode/log/opencode.log`.
- Modelos grátis do provider padrão do OpenCode treinam nos seus dados. Para
  perguntas, prefira um modelo pago barato do seu provider (ex.:
  `opencode-go/hy4-flash`) e configure via `options.model`.
- O agente `ask` dos exemplos é somente leitura (sem edição, sem shell) e pode
  usar a web. Ajuste as permissões ao seu gosto.
- Fork copia o transcript, então custa o mesmo contexto da sessão original.
  Prefira `clean` para perguntas gerais.

## Licença

MIT.
