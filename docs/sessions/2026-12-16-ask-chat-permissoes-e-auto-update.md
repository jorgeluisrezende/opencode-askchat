# Sessão 2026-12-16 — Ask Chat: permissões e auto-update

## O que foi feito

- **Agente ask** (`~/.config/opencode/agents/ask.md`):
  - shell com base `deny` (nunca pede aprovação), allowlist mínima de leitura
    (`ls`, `cat`, `grep`, `head`, `tail`, `jq`…), redirecionamento e process
    substitution negados;
  - MCP travado (`ask`) por padrão, **ai-memory liberada**, mutações negadas
    (ai-memory, karakeep, gmail + heurística de nomes para servidores grandes).
- **Teste de regressão** `dev/test_ask_permissions.py` (45 casos + invariantes).
- **CI** no GitHub Actions (`.github/workflows/tests.yml`) rodando a suíte do `dev/`.
- **install.sh**: instala como pacote gerenciado
  `github:jorgeluisrezende/opencode-askchat#main` (context-plugin via
  `::path:context-plugin`), sem clonar; migra clone antigo; `--dir` = modo dev;
  examples baixados do raw `main` quando faltam; agent/commands nunca sobrescritos.
- **Testes E2E** de instalação atualizados (specs git + migração).
- **Versão 0.3.0** (`package.json` e `context-plugin/package.json`).
- **Post no Kodayō**: https://app.kodayo.com/t/77 (Geral, tag `opencode`).

## Decisões

- Abordagem A: usar o plugin manager nativo do OpenCode, sem código de update
  dentro do plugin.
- Commits diretos na `main` (dono do repo pediu commit explicitamente).
- `ask.md` / `ask-bg.md` são cópias do usuário e nunca são sobrescritas
  automaticamente.
- `--uninstall` não limpa o cache de pacote do OpenCode (fica para
  `opencode plugin remove`).
- Para MCPs grandes (cloudflare etc.), a trava principal é o `ask` + heurística
  de nomes de mutação.

## Pendências

- **`git push` não foi feito**: o CI só roda no GitHub depois do push, e o
  auto-update só passa a servir a 0.3.0 depois do push.
- Na máquina local, o `cli.json` ainda aponta para o checkout de dev
  (`~/projects/opencode-askchat`); rodar `./install.sh` uma vez para migrar ao
  pacote com auto-update.
- Validar na prática o load do `::path:context-plugin` pelo OpenCode (a config
  foi gerada e testada, mas o carregamento real não foi exercitado).
- Opcional: publicar no npm para usar `nome@latest`.

## Próximos passos

- `git push` (e PR/merge se quiser revisão).
- Rodar `install.sh` na máquina local se quiser auto-update.
- Testar update real: novo commit na `main` → `opencode plugin check/update`.

Commits: `5661e09`, `faf797b`, `d14eb1d`, `795df47`.
