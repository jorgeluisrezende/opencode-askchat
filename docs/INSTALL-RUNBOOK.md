# Install runbook — opencode-ask-chat

> Este arquivo é escrito **para um agente de código** (o seu OpenCode).
> Se você é humano: abra o OpenCode, cole o prompt da seção "Prompt para
> colar" e deixe o agente executar. Ou use `install.sh` no terminal.

## Prompt para colar

```
Instale o plugin opencode-ask-chat no meu OpenCode seguindo este runbook:
https://raw.githubusercontent.com/jorgeluisrezende/opencode-askchat/main/docs/INSTALL-RUNBOOK.md
Use o modelo opencode-go/hy4-flash (troque se eu pedir outro).
```

## Para o agente

Objetivo: instalar o plugin TUI `opencode-ask-chat` no OpenCode V2 do usuário,
sem quebrar configurações existentes.

Regras:

- Você precisa de permissão de escrita/edição. Se estiver em um agente somente
  leitura (Plan), peça ao usuário para trocar para o agente de build.
- Não sobrescreva arquivos existentes sem avisar o usuário.
- Pare no primeiro erro e mostre a mensagem completa.
- Ao final, mostre um resumo exato do que mudou.

### Passos

1. **Detecte o OpenCode e o diretório de configuração**

   ```sh
   opencode --version        # precisa ser V2 (2.x)
   echo "${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
   ```

   Se `opencode` não existir ou não for V2, pare e avise o usuário.

2. **Defina a origem do plugin**

   Nada é clonado: o OpenCode instala e atualiza o pacote sozinho (no startup e
   a cada 24h) quando a entrada segue a branch `main`.

   ```sh
   CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
   PLUGIN_SPEC="github:jorgeluisrezende/opencode-askchat#main"
   CONTEXT_SPEC="$PLUGIN_SPEC::path:context-plugin"
   RAW_BASE="https://raw.githubusercontent.com/jorgeluisrezende/opencode-askchat/main"
   ```

   Se existir um clone antigo em `$CONFIG/plugins/opencode-askchat`, remova-o
   (`rm -rf`) depois de trocar as entradas de config: ele seria
   auto-descoberto e carregaria o plugin em dobro.

3. **Instale o agente ask (opcional, mas recomendado)**

   ```sh
   mkdir -p "$CONFIG/agents"
   if [ -f "$CONFIG/agents/ask.md" ]; then
     echo "agente ask já existe; mantenha o do usuário"
   else
     curl -fsSL "$RAW_BASE/examples/agents/ask.md" -o "$CONFIG/agents/ask.md"
   fi
   ```

   O agente é enxuto: sem edição, sem subagentes, sem skills; o shell é só de
   inspeção (uma allowlist curta de leitura roda direto e o resto é negado -
   nunca pede aprovação), o MCP fica travado atrás de aprovação exceto
   ai-memory, e ele pode usar web. Se o usuário quiser outro agente, use
   `options.agent` no passo 5.

4. **Instale o comando `/ask-bg` (opcional)**

   ```sh
   mkdir -p "$CONFIG/commands"
   if [ -f "$CONFIG/commands/ask-bg.md" ]; then
     echo "comando já existe; mantenha o do usuário"
   else
     curl -fsSL "$RAW_BASE/examples/commands/ask-bg.md" -o "$CONFIG/commands/ask-bg.md"
   fi
   ```

5. **Registre o plugin no `cli.json`**

   Arquivo: `$CONFIG/cli.json` (crie `{}` se não existir).

   Leia o JSON, preserve todas as chaves existentes, remova qualquer entrada
   de `plugins` que pertença a este projeto (package contendo
   `opencode-askchat`, com ou sem `#branch`/`::path:`), e adicione:

   ```json
   {
     "package": "github:jorgeluisrezende/opencode-askchat#main",
     "options": {
       "mode": "clean",
       "agent": "ask",
       "model": "opencode-go/hy4-flash",
       "lang": "pt-BR",
       "link": true
     }
   }
   ```

   Observações:

   - `package` é a spec do pacote (npm, `github:dono/repo#branch` ou diretório
     absoluto para modo dev), nunca `src/tui.ts`.
   - `model` é opcional; formato `provedor/modelo` ou
     `provedor/modelo#variante`. Sem `model`, a sessão usa o modelo padrão.
   - `lang` é opcional (tag de idioma, ex.: `"pt-BR"`): injeta uma diretiva
     sintética de 1 linha na abertura do chat, fixando o idioma das respostas.
     Sem `lang`, o modelo segue o idioma da pergunta.
   - `mode`: `"clean"` cria sessão vazia; `"fork"` copia o histórico.
   - `link` (padrão `true`): injeta no chat limpo um resumo da sessão de
     origem (título, projeto, últimos assuntos) via mensagem sintética, sem
     disparar turno do modelo.

   Valide que o JSON continua parseável (ex.: `python3 -m json.tool`).

   5b. **Registre o plugin de contexto no `opencode.json(c)`**

   O hook que poda tokens é um plugin de **servidor**: vai no array `plugins`
   do `opencode.json(c)` (se o arquivo tiver comentários JSONC, faça backup
   antes; preserve todas as outras chaves).

   ```json
   {
     "package": "github:jorgeluisrezende/opencode-askchat#main::path:context-plugin",
     "options": { "agent": "ask" }
   }
   ```

   Opções do plugin de contexto (todas opcionais): `agent` (agente alvo, padrão
   `"ask"`), `tools` (schemas removidos do request), `prune` (saídas podadas,
   padrão `["shell"]`) e `keepChars` (tamanho mantido da saída do turno atual,
   padrão `4000`).

   Opcional: para a busca web funcionar sem perguntar provider, fixe um:

   ```json
   { "websearch": { "provider": "tinyfish" } }
   ```

   TinyFish não exige chave; Exa/Tavily/Firecrawl/Parallel funcionam se o
   usuário conectar uma chave via `/connect`. Pule este passo com
   `--no-context` no instalador shell.

6. **Finalize**

   - Mostre o diff/resumo do `cli.json` (e do `opencode.json(c)`, se alterado).
   - Peça ao usuário para **reiniciar o TUI** uma vez (plugins TUI só carregam
     no start).
   - Daqui pra frente as atualizações são automáticas (segue `main`); para
     forçar: `opencode plugin check` / `opencode plugin update`.
   - Verificação: `/ask` deve abrir uma aba "Chat ask"; `/ask-fork` deve
     forkar a sessão atual; `/ask-bg pergunta` deve responder em background.
   - Se algo falhar: abra `/plugins` no TUI (mostra estado/erro de cada
     plugin) e o log em `~/.local/share/opencode/log/opencode.log`.

### Rollback

- Reverter: remova as entradas do `cli.json` e do `opencode.json(c)` e rode
  `opencode plugin remove github:jorgeluisrezende/opencode-askchat#main`.
- Instalador automático alternativo: `install.sh` (mesmo resultado) ou
  `install.sh --uninstall`.
