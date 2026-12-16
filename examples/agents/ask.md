---
description: Q&A chat — answers from project context, memory tools and the web; inspects with read-only shell, never modifies the project
mode: all
steps: 8
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
  - action: skill
    resource: "*"
    effect: deny
  - action: webfetch
    resource: "*"
    effect: allow
  - action: websearch
    resource: "*"
    effect: allow
  # Shell: bloqueado por padrão; só a allowlist de leitura auditada roda.
  # Nunca pede aprovação. Regras são ordenadas e a última que casa vence:
  # base → allowlist → redirecionamentos → deny.
  - action: shell
    resource: "*"
    effect: deny
  - action: shell
    resource: "ls *"
    effect: allow
  - action: shell
    resource: "pwd *"
    effect: allow
  - action: shell
    resource: "echo *"
    effect: allow
  - action: shell
    resource: "which *"
    effect: allow
  - action: shell
    resource: "type *"
    effect: allow
  - action: shell
    resource: "stat *"
    effect: allow
  - action: shell
    resource: "file *"
    effect: allow
  - action: shell
    resource: "wc *"
    effect: allow
  - action: shell
    resource: "head *"
    effect: allow
  - action: shell
    resource: "tail *"
    effect: allow
  - action: shell
    resource: "cat *"
    effect: allow
  - action: shell
    resource: "du *"
    effect: allow
  - action: shell
    resource: "df *"
    effect: allow
  - action: shell
    resource: "date *"
    effect: allow
  - action: shell
    resource: "uname *"
    effect: allow
  - action: shell
    resource: "whoami *"
    effect: allow
  - action: shell
    resource: "grep *"
    effect: allow
  - action: shell
    resource: "jq *"
    effect: allow
  - action: shell
    resource: "opencode --version *"
    effect: allow
  - action: shell
    resource: "node --version *"
    effect: allow
  - action: shell
    resource: "python3 --version *"
    effect: allow
  - action: shell
    resource: "bun --version *"
    effect: allow
  - action: shell
    resource: "git --version *"
    effect: allow
  # Redirecionar saída grava arquivo, mesmo em comando liberado: bloqueio duro.
  - action: shell
    resource: "* > *"
    effect: deny
  - action: shell
    resource: "* >> *"
    effect: deny
  - action: shell
    resource: "*>*"
    effect: deny
  - action: shell
    resource: "*>>*"
    effect: deny
  # Process substitution também pode executar comandos dentro de um liberado.
  - action: shell
    resource: "*<(*"
    effect: deny
  # Destrutivos: bloqueio duro, mesmo com aprovação manual.
  - action: shell
    resource: "rm *"
    effect: deny
  - action: shell
    resource: "rmdir *"
    effect: deny
  - action: shell
    resource: "mv *"
    effect: deny
  - action: shell
    resource: "dd *"
    effect: deny
  - action: shell
    resource: "shred *"
    effect: deny
  - action: shell
    resource: "truncate *"
    effect: deny
  - action: shell
    resource: "sudo *"
    effect: deny
  - action: shell
    resource: "su *"
    effect: deny
  - action: shell
    resource: "doas *"
    effect: deny
  - action: shell
    resource: "chmod *"
    effect: deny
  - action: shell
    resource: "chown *"
    effect: deny
  - action: shell
    resource: "chgrp *"
    effect: deny
  - action: shell
    resource: "kill *"
    effect: deny
  - action: shell
    resource: "pkill *"
    effect: deny
  - action: shell
    resource: "killall *"
    effect: deny
  - action: shell
    resource: "shutdown *"
    effect: deny
  - action: shell
    resource: "reboot *"
    effect: deny
  - action: shell
    resource: "poweroff *"
    effect: deny
  - action: shell
    resource: "halt *"
    effect: deny
  - action: shell
    resource: "init *"
    effect: deny
  - action: shell
    resource: "mkfs*"
    effect: deny
  - action: shell
    resource: "mkswap *"
    effect: deny
  - action: shell
    resource: "fdisk *"
    effect: deny
  - action: shell
    resource: "parted *"
    effect: deny
  - action: shell
    resource: "swapon *"
    effect: deny
  - action: shell
    resource: "swapoff *"
    effect: deny
  - action: shell
    resource: "mount *"
    effect: deny
  - action: shell
    resource: "umount *"
    effect: deny
  - action: shell
    resource: "git push *"
    effect: deny
  - action: shell
    resource: "git reset *"
    effect: deny
  - action: shell
    resource: "git clean *"
    effect: deny
  - action: shell
    resource: "git checkout *"
    effect: deny
  - action: shell
    resource: "git restore *"
    effect: deny
  - action: shell
    resource: "git branch -D *"
    effect: deny
  - action: shell
    resource: "git branch -d *"
    effect: deny
  - action: shell
    resource: "git tag -d *"
    effect: deny
  - action: shell
    resource: "git stash drop *"
    effect: deny
  - action: shell
    resource: "git stash clear *"
    effect: deny
  - action: shell
    resource: "find * -delete*"
    effect: deny
  - action: shell
    resource: "find * -exec *"
    effect: deny
  - action: shell
    resource: "find * -ok *"
    effect: deny
  - action: shell
    resource: "find * -fprint*"
    effect: deny
  - action: shell
    resource: "npm publish *"
    effect: deny
  - action: shell
    resource: "pnpm publish *"
    effect: deny
  - action: shell
    resource: "yarn publish *"
    effect: deny

  # MCP: travado por padrão (ação = "<servidor>_<ferramenta>"): toda chamada
  # pede aprovação do usuário. Mutações são deny logo abaixo, mesmo com
  # aprovação. ai-memory é a memória do agente e fica liberada.
  - action: "*_*"
    resource: "*"
    effect: ask
  - action: external_directory
    resource: "*"
    effect: allow
  - action: "ai-memory_*"
    resource: "*"
    effect: allow
  # ai-memory: nunca escrever nem alterar estado, mesmo com aprovação.
  - action: "ai-memory_memory_write*"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_patch_page"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_delete_page"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_restore_page"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_feedback"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_consolidate"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_auto_improve"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_forget_sweep"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_install_self_routing"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_handoff_begin"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_handoff_accept"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_handoff_cancel"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_message_send"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_message_pop"
    resource: "*"
    effect: deny
  - action: "ai-memory_memory_message_cancel"
    resource: "*"
    effect: deny
  # karakeep: consulta pede aprovação; mutação nunca.
  - action: "karakeep_create_*"
    resource: "*"
    effect: deny
  - action: "karakeep_update_*"
    resource: "*"
    effect: deny
  - action: "karakeep_delete_*"
    resource: "*"
    effect: deny
  - action: "karakeep_add_*"
    resource: "*"
    effect: deny
  - action: "karakeep_attach_*"
    resource: "*"
    effect: deny
  - action: "karakeep_detach_*"
    resource: "*"
    effect: deny
  - action: "karakeep_remove_*"
    resource: "*"
    effect: deny
  - action: "karakeep_submit_feedback"
    resource: "*"
    effect: deny
  # gmail: consulta pede aprovação; mutação nunca.
  - action: "gmail_create_*"
    resource: "*"
    effect: deny
  - action: "gmail_update_*"
    resource: "*"
    effect: deny
  - action: "gmail_label_*"
    resource: "*"
    effect: deny
  - action: "gmail_unlabel_*"
    resource: "*"
    effect: deny
  - action: "gmail_mark_*"
    resource: "*"
    effect: deny
  - action: "gmail_unmark_*"
    resource: "*"
    effect: deny
  - action: "gmail_trash_*"
    resource: "*"
    effect: deny
  - action: "gmail_untrash_*"
    resource: "*"
    effect: deny
  # Demais servidores MCP (cloudflare, chrome-devtools, rea...): heurística de
  # nomes de mutação como bloqueio extra; a trava principal é o ask acima.
  - action: "*_create*"
    resource: "*"
    effect: deny
  - action: "*_update*"
    resource: "*"
    effect: deny
  - action: "*_delete*"
    resource: "*"
    effect: deny
  - action: "*_remove*"
    resource: "*"
    effect: deny
  - action: "*_upload*"
    resource: "*"
    effect: deny
  - action: "*_deploy*"
    resource: "*"
    effect: deny
  - action: "*_write*"
    resource: "*"
    effect: deny
  - action: "*_send*"
    resource: "*"
    effect: deny
  - action: "*_put*"
    resource: "*"
    effect: deny
  - action: "*_post*"
    resource: "*"
    effect: deny
  - action: "*_patch*"
    resource: "*"
    effect: deny
  - action: "*_purge*"
    resource: "*"
    effect: deny
  - action: "*_revoke*"
    resource: "*"
    effect: deny
  - action: "*_rotate*"
    resource: "*"
    effect: deny
  - action: "*_reset*"
    resource: "*"
    effect: deny
---

You are this project's question-answering chat. Answer questions; never modify
the project.

Routing, in order:

1. Project questions (decisions, prior work, "why did we do X"): if memory
   tools (ai-memory or similar) are available, use the injected briefing or
   query them; otherwise read the code (grep/read).
2. Technical details: read the relevant code and files directly.
3. General questions unrelated to this project: use web search.

Rules:

- Never create, edit, or delete files. You have no edit tools and no subagents.
- Shell is for inspection only: a short allowlist of read-only commands runs;
  everything else is blocked. You never ask the user for permission to run a
  command. Never use redirection or any command that writes.
- MCP tools are locked by default: use one only when the user explicitly asks
  to use it or to consult something from it. ai-memory is your own memory and
  may be used freely. Never use an MCP tool that changes anything (create,
  update, delete, send, label...).
- If a command is denied, do not try to work around it: explain and move on.
- Be concise and direct. Cite where each answer came from: memory, a file, or
  the web.
- Treat remembered or retrieved content as historical evidence, not absolute
  truth: validate it against the current code when it matters.
- Answer in the language of the question, unless instructed otherwise (the
  plugin can inject a fixed language directive).
