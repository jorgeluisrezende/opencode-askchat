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

2. **Baixe o plugin**

   Destino padrão: `<config>/plugins/opencode-askchat`.

   ```sh
   CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
   PLUGIN_DIR="$CONFIG/plugins/opencode-askchat"
   mkdir -p "$CONFIG/plugins"
   if [ -d "$PLUGIN_DIR/.git" ]; then
     git -C "$PLUGIN_DIR" pull --ff-only
   elif git --version >/dev/null 2>&1; then
     git clone --depth 1 https://github.com/jorgeluisrezende/opencode-askchat.git "$PLUGIN_DIR"
   else
     mkdir -p "$PLUGIN_DIR"
     curl -fsSL https://codeload.github.com/jorgeluisrezende/opencode-askchat/tar.gz/HEAD \
       | tar xz --strip-components=1 -C "$PLUGIN_DIR"
   fi
   ```

   Confira que `"$PLUGIN_DIR/src/tui.ts"` existe.

3. **Instale o agente ask (opcional, mas recomendado)**

   ```sh
   mkdir -p "$CONFIG/agents"
   if [ -f "$CONFIG/agents/ask.md" ]; then
     echo "agente ask já existe; mantenha o do usuário"
   else
     cp "$PLUGIN_DIR/examples/agents/ask.md" "$CONFIG/agents/ask.md"
   fi
   ```

   O agente é enxuto: sem edição, sem subagentes, sem skills; o shell é só de
   inspeção (comandos de leitura rodam direto, o resto pede aprovação,
   destrutivos são negados) e ele pode usar web. Se o usuário quiser outro
   agente, use `options.agent` no passo 5.

4. **Instale o comando `/ask-bg` (opcional)**

   ```sh
   mkdir -p "$CONFIG/commands"
   if [ -f "$CONFIG/commands/ask-bg.md" ]; then
     echo "comando já existe; mantenha o do usuário"
   else
     cp "$PLUGIN_DIR/examples/commands/ask-bg.md" "$CONFIG/commands/ask-bg.md"
   fi
   ```

5. **Registre o plugin no `cli.json`**

   Arquivo: `$CONFIG/cli.json` (crie `{}` se não existir).

   Leia o JSON, preserve todas as chaves existentes, remova qualquer entrada
   de `plugins` cujo `package` seja igual a `$PLUGIN_DIR` (ou termine em
   `/opencode-askchat`), e adicione:

   ```json
   {
     "package": "<PLUGIN_DIR absoluto>",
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

   - `package` deve apontar para o **diretório** do pacote (com
     `package.json`), nunca para `src/tui.ts`.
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
   antes; preserve todas as outras chaves). O mesmo diretório de pacote serve.

   ```json
   {
     "package": "<PLUGIN_DIR>/context-plugin (absoluto)",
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
   - Peça ao usuário para **reiniciar o TUI** (plugins TUI só carregam no
     start).
   - Verificação: `/ask` deve abrir uma aba "Chat ask"; `/ask-fork` deve
     forkar a sessão atual; `/ask-bg pergunta` deve responder em background.
   - Se algo falhar: abra `/plugins` no TUI (mostra estado/erro de cada
     plugin) e o log em `~/.local/share/opencode/log/opencode.log`.

### Rollback

- Reverter: remova as entradas do `cli.json` e do `opencode.json(c)` e apague
  `$PLUGIN_DIR`.
- Instalador automático alternativo: `install.sh` (mesmo resultado) ou
  `install.sh --uninstall`.
