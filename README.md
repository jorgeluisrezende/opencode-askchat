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

It can optionally be grounded by [ai-memory](https://opencode.ai): new sessions
receive the project briefing automatically on SessionStart, and the `ask` agent
falls back to `memory_briefing` when needed.

## Requirements

- OpenCode **V2** (TUI)
- An agent to answer questions. This repo ships one:
  [`examples/agents/ask.md`](examples/agents/ask.md). Copy it to
  `~/.config/opencode/agents/ask.md` (or point `options.agent` at any agent you
  already have).

## Install

Add the plugin to your global `~/.config/opencode/cli.json` (CLI settings, not
`opencode.json`):

```jsonc
{
  "plugins": [
    {
      "package": "/absolute/path/to/opencode-ask-chat",
      "options": {
        "mode": "clean",
        "agent": "ask"
      }
    }
  ]
}
```

Point `package` at the **repository directory**, not at `src/tui.ts`. OpenCode
only exposes TUI features through a package's `exports` (`"./tui"`), and a bare
`.ts` file path is treated as a server-only plugin. A relative path to the
directory works too; installing the package and using its name works once
published.

**Restart the TUI** after adding or upgrading a TUI plugin.

### Options

| Option   | Default   | Description                                                        |
| -------- | --------- | ------------------------------------------------------------------ |
| `mode`   | `"clean"` | What `/ask` does: `"clean"` (empty session) or `"fork"` (copy the current session's history). |
| `agent`  | `"ask"`   | Agent ID used in the ask chat.                                      |
| `prompt` | `true`    | Send the text typed after the command as the first question.       |
| `debug`  | `false`   | Show a toast when the plugin loads (diagnostics).                   |

### Optional: quick one-off questions

[`examples/commands/ask-bg.md`](examples/commands/ask-bg.md) adds `/ask-bg`, a
fire-and-forget question in a background child session (report comes back to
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

- `clean`: `POST /api/session` with `{ agent }` → a new top-level session.
- `fork`: `POST /api/session/{current}/fork` (no `before` = full history) then
  `POST /api/session/{id}/agent` to switch it to the ask agent.
- Then the plugin focuses the new session tab (`context.ui.tabs.focus`), or
  navigates to it when tabs are disabled.
- With ai-memory installed, the SessionStart hook injects the project briefing.

Nothing is sent to a model to dispatch the command; the work is entirely
client-side plus plain session API calls.

## Notes and limitations

- TUI plugin APIs are the fastest-moving part of OpenCode. If an update breaks
  the plugin, check the console/log and open an issue.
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

Se o [ai-memory](https://opencode.ai) estiver configurado, o briefing do
projeto entra sozinho no SessionStart da sessão nova.

## Requisitos

- OpenCode **V2** (TUI)
- Um agente para responder. O repo inclui um:
  [`examples/agents/ask.md`](examples/agents/ask.md). Copie para
  `~/.config/opencode/agents/ask.md` (ou aponte `options.agent` para um agente
  que você já tenha).

## Instalação

No `~/.config/opencode/cli.json` (configuração do CLI, não do `opencode.json`):

```jsonc
{
  "plugins": [
    {
      "package": "/caminho/absoluto/para/opencode-ask-chat",
      "options": {
        "mode": "clean",
        "agent": "ask"
      }
    }
  ]
}
```

Aponte `package` para o **diretório do repositório**, não para `src/tui.ts`.
O OpenCode só expõe recursos de TUI pelos `exports` do pacote (`"./tui"`), e um
caminho de arquivo `.ts` cru é tratado como plugin só de servidor. Um caminho
relativo para o diretório também funciona; instalar o pacote e usar o nome
funciona quando publicado.

**Reinicie o TUI** depois de adicionar ou atualizar o plugin.

### Opções

| Opção    | Padrão    | Descrição                                                          |
| -------- | --------- | ------------------------------------------------------------------ |
| `mode`   | `"clean"` | O que o `/ask` faz: `"clean"` (sessão vazia) ou `"fork"` (copia o histórico da sessão atual). |
| `agent`  | `"ask"`   | ID do agente usado no chat.                                        |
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

- `clean`: `POST /api/session` com `{ agent }` → sessão nova de nível primário.
- `fork`: `POST /api/session/{atual}/fork` (sem `before` = histórico completo)
  e `POST /api/session/{id}/agent` para trocar para o agente ask.
- Depois o plugin foca a aba da sessão nova (`context.ui.tabs.focus`), ou
  navega até ela quando abas estão desabilitadas.
- Com o ai-memory instalado, o hook SessionStart injeta o briefing do projeto.

Nada é enviado a um modelo para despachar o comando; é tudo cliente + chamadas
de API de sessão.

## Limitações

- A API de plugins do TUI é a parte mais volátil do OpenCode. Se uma atualização
  quebrar, veja o log e abra uma issue.
- O agente `ask` dos exemplos é somente leitura (sem edição, sem shell) e pode
  usar a web. Ajuste as permissões ao seu gosto.
- Fork copia o transcript, então custa o mesmo contexto da sessão original.
  Prefira `clean` para perguntas gerais.

## Licença

MIT.
