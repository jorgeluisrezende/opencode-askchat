#!/usr/bin/env bash
# opencodeaskchat installer — instala/reconfigura o plugin opencode-ask-chat.
#
# Uso:
#   ./install.sh [--model provedor/modelo[#variante]] [--mode clean|fork]
#                [--agent ID] [--lang TAG] [--no-bg] [--no-context]
#                [--dir CAMINHO] [--uninstall]
#
# Rodando via curl | bash, instala como pacote gerenciado pelo OpenCode
# (github:...#main), que se atualiza sozinho. Use --dir para modo dev.
set -euo pipefail

REPO_URL="${ASKCHAT_REPO_URL:-https://github.com/jorgeluisrezende/opencode-askchat.git}"
BRANCH="${ASKCHAT_BRANCH:-main}"
NAME="opencode-askchat"
REPO_SLUG="$(printf '%s' "$REPO_URL" | sed -E 's#^.*github\.com[:/]##; s#\.git$##')"
GIT_SPEC="github:$REPO_SLUG#$BRANCH"
RAW_BASE="https://raw.githubusercontent.com/$REPO_SLUG/$BRANCH"

MODEL=""
MODE="clean"
AGENT="ask"
LANG_TAG=""
WITH_BG=1
WITH_CONTEXT=1
UNINSTALL=0
DIR_OVERRIDE=""

usage() {
  cat <<'EOF'
opencodeaskchat installer

  --model provedor/modelo[#variante]  Modelo fixo do chat (ex.: opencode-go/hy4-flash)
  --mode clean|fork                   O que /ask faz (padrão: clean)
  --agent ID                          Agente do chat (padrão: ask)
  --lang TAG                          Idioma fixo das respostas do chat (ex.: pt-BR).
                                      Vira options.lang; o plugin injeta a diretiva
                                      na abertura do chat. Sem a flag, nada é injetado.
  --no-bg                             Não instalar o comando /ask-bg
  --no-context                        Não instalar o plugin de contexto (poda
                                      de tokens) no opencode.jsonc
  --dir CAMINHO                       Modo dev: registra um checkout local
                                      (sem atualização automática)
  --uninstall                         Remove a entrada do cli.json e o clone do plugin
  -h, --help                          Esta ajuda
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --model)      MODEL="${2:?falta o valor de --model}"; shift 2 ;;
    --model=*)    MODEL="${1#*=}"; shift ;;
    --mode)       MODE="${2:?falta o valor de --mode}"; shift 2 ;;
    --mode=*)     MODE="${1#*=}"; shift ;;
    --agent)      AGENT="${2:?falta o valor de --agent}"; shift 2 ;;
    --agent=*)    AGENT="${1#*=}"; shift ;;
    --lang)       LANG_TAG="${2:?falta o valor de --lang}"; shift 2 ;;
    --lang=*)     LANG_TAG="${1#*=}"; shift ;;
    --dir)        DIR_OVERRIDE="${2:?falta o valor de --dir}"; shift 2 ;;
    --dir=*)      DIR_OVERRIDE="${1#*=}"; shift ;;
    --no-bg)      WITH_BG=0; shift ;;
    --no-context) WITH_CONTEXT=0; shift ;;
    --uninstall)  UNINSTALL=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    *)            echo "Opção desconhecida: $1" >&2; usage >&2; exit 1 ;;
  esac
done

case "$MODE" in clean|fork) ;; *) echo "--mode deve ser 'clean' ou 'fork'" >&2; exit 1 ;; esac
if [ -n "$MODEL" ] && ! printf '%s' "$MODEL" | grep -q '/'; then
  echo "--model deve ser no formato provedor/modelo[#variante]" >&2
  exit 1
fi
LANG_TAG="$(printf '%s' "$LANG_TAG" | tr -d '[:space:]')"
if [ -n "$LANG_TAG" ] && ! printf '%s' "$LANG_TAG" | grep -qE '^[[:alnum:]]+(-[[:alnum:]]+)*$'; then
  echo "--lang deve ser uma tag de idioma (ex.: pt-BR, en)" >&2
  exit 1
fi

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
CLI_JSON="$CONFIG_DIR/cli.json"
OPENCODE_JSON="$CONFIG_DIR/opencode.jsonc"
if [ ! -f "$OPENCODE_JSON" ] && [ -f "$CONFIG_DIR/opencode.json" ]; then
  OPENCODE_JSON="$CONFIG_DIR/opencode.json"
fi
mkdir -p "$CONFIG_DIR"

if command -v opencode >/dev/null 2>&1; then
  echo "• OpenCode: $(opencode --version 2>/dev/null || echo 'versão desconhecida')"
else
  echo "! 'opencode' não está no PATH — instale o OpenCode V2 antes de usar o plugin." >&2
fi

merge_cli_json() {
  local action="$1"
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$CLI_JSON" "$TARGET" "$MODE" "$AGENT" "$MODEL" "$LANG_TAG" "$action" <<'PY'
import json, os, sys

path, pkg, mode, agent, model, lang, action = sys.argv[1:8]

data = {}
if os.path.exists(path):
    try:
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
    except Exception as exc:
        print("! cli.json inválido, não vou tocá-lo: %s" % exc, file=sys.stderr)
        sys.exit(2)

plugins = data.get("plugins")
if not isinstance(plugins, list):
    plugins = []

def target_of(item):
    if isinstance(item, dict):
        return item.get("package")
    return item

def normalize(value):
    return value.split("::path:")[0].split("#")[0].rstrip("/")

def is_ours(item):
    target = target_of(item)
    if not isinstance(target, str):
        return False
    core = normalize(target)
    if core == normalize(pkg):
        return True
    if os.path.abspath(os.path.expanduser(core)) == os.path.abspath(os.path.expanduser(normalize(pkg))):
        return True
    return any(
        part in ("opencode-askchat", "opencodeaskchat")
        for part in core.replace("\\", "/").split("/")
    )

kept = [item for item in plugins if not is_ours(item)]

if action == "install":
    options = {"mode": mode, "agent": agent}
    if model:
        options["model"] = model
    if lang:
        options["lang"] = lang
    kept.append({"package": pkg, "options": options})

data["plugins"] = kept
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    json.dump(data, fh, indent=2, ensure_ascii=False)
    fh.write("\n")
os.replace(tmp, path)
print("• cli.json %s: %s" % ("atualizado" if action == "install" else "limpo", path))
PY
  elif command -v node >/dev/null 2>&1; then
    node - "$CLI_JSON" "$TARGET" "$MODE" "$AGENT" "$MODEL" "$LANG_TAG" "$action" <<'JS'
const fs = require("fs"), path = require("path")
const [file, pkg, mode, agent, model, lang, action] = process.argv.slice(2)
let data = {}
if (fs.existsSync(file)) {
  try { data = JSON.parse(fs.readFileSync(file, "utf8")) } catch (e) { console.error("! cli.json inválido, não vou tocá-lo: " + e.message); process.exit(2) }
}
let plugins = Array.isArray(data.plugins) ? data.plugins : []
const targetOf = (item) => (item && typeof item === "object" ? item.package : item)
const normalize = (a) => String(a).split("::path:")[0].split("#")[0].replace(/\/+$/, "")
const ours = (target) => {
  const core = normalize(target)
  if (core === normalize(pkg)) return true
  if (path.resolve(core) === path.resolve(normalize(pkg))) return true
  return core.replace(/\\/g, "/").split("/").some((part) => part === "opencode-askchat" || part === "opencodeaskchat")
}
const kept = plugins.filter((item) => {
  const target = targetOf(item)
  return typeof target !== "string" || !ours(target)
})
if (action === "install") {
  const options = { mode, agent }
  if (model) options.model = model
  if (lang) options.lang = lang
  kept.push({ package: pkg, options })
}
data.plugins = kept
fs.writeFileSync(file, JSON.stringify(data, null, 2) + "\n")
console.log("• cli.json " + (action === "install" ? "atualizado" : "limpo") + ": " + file)
JS
  else
    echo "! preciso de python3 ou node para editar o cli.json." >&2
    echo "  Adicione manualmente em $CLI_JSON:" >&2
    echo '  "plugins": [{ "package": "'"$TARGET"'", "options": { "mode": "'"$MODE"'", "agent": "'"$AGENT"'" } }]' >&2
    [ -n "$LANG_TAG" ] && echo '  (adicione "lang": "'"$LANG_TAG"'" às options)' >&2
    exit 1
  fi
}

# O plugin de contexto é um plugin de SERVIDOR: entra no opencode.json(c), não no
# cli.json. O merge é idempotente e preserva o resto do arquivo; se o arquivo
# tiver comentários (JSONC), um backup .bak é gravado antes de reescrever.
merge_opencode_json() {
  local action="$1" pkg="$2"
  if ! command -v python3 >/dev/null 2>&1; then
    echo "! python3 não encontrado: adicione à mão em $OPENCODE_JSON:" >&2
    echo '  "plugins": [{ "package": "'"$pkg"'", "options": { "agent": "'"$AGENT"'" } }]' >&2
    return 0
  fi
  python3 - "$OPENCODE_JSON" "$pkg" "$AGENT" "$action" <<'PY'
import json, os, re, shutil, sys

path, pkg, agent, action = sys.argv[1:5]
text = ""
if os.path.exists(path):
    with open(path, encoding="utf-8") as fh:
        text = fh.read()

def strip_jsonc(src):
    out, i, n, in_str = [], 0, len(src), False
    while i < n:
        ch = src[i]
        if in_str:
            out.append(ch)
            if ch == "\\" and i + 1 < n:
                out.append(src[i + 1]); i += 2; continue
            if ch == '"':
                in_str = False
            i += 1; continue
        if ch == '"':
            in_str = True; out.append(ch); i += 1; continue
        if ch == "/" and i + 1 < n and src[i + 1] == "/":
            while i < n and src[i] != "\n": i += 1
            continue
        if ch == "/" and i + 1 < n and src[i + 1] == "*":
            i += 2
            while i + 1 < n and not (src[i] == "*" and src[i + 1] == "/"): i += 1
            i += 2; continue
        out.append(ch); i += 1
    return "".join(out)

no_comments = strip_jsonc(text)
cleaned = re.sub(r",(\s*[}\]])", r"\1", no_comments)

data = {}
if cleaned.strip():
    try:
        data = json.loads(cleaned)
    except Exception as exc:
        print("! %s inválido, não vou tocá-lo: %s" % (path, exc), file=sys.stderr)
        sys.exit(2)

plugins = data.get("plugins")
if not isinstance(plugins, list):
    plugins = []

def target_of(item):
    return item.get("package") if isinstance(item, dict) else item

def normalize(value):
    return value.split("::path:")[0].split("#")[0].rstrip("/")

def is_ours(item):
    target = target_of(item)
    if not isinstance(target, str):
        return False
    core = normalize(target)
    if core == normalize(pkg):
        return True
    if os.path.abspath(os.path.expanduser(core)) == os.path.abspath(os.path.expanduser(normalize(pkg))):
        return True
    return any(
        part in ("opencode-askchat", "opencodeaskchat")
        for part in core.replace("\\", "/").split("/")
    )

kept = [item for item in plugins if not is_ours(item)]
if action == "install":
    kept.append({"package": pkg, "options": {"agent": agent}})

if kept == plugins:
    print("• opencode.json sem mudanças: %s" % path)
    sys.exit(0)

data["plugins"] = kept
if text and no_comments != text:
    shutil.copy2(path, path + ".bak")
    print("• backup do original comentado: %s.bak" % path)
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    json.dump(data, fh, indent=2, ensure_ascii=False)
    fh.write("\n")
os.replace(tmp, path)
print("• opencode.json %s: %s" % ("atualizado" if action == "install" else "limpo", path))
PY
}

if [ "$UNINSTALL" = "1" ]; then
  PLUGIN_DIR="${DIR_OVERRIDE:-$CONFIG_DIR/plugins/$NAME}"
  if [ -n "$DIR_OVERRIDE" ]; then
    TARGET="$DIR_OVERRIDE"
    CONTEXT_TARGET="$DIR_OVERRIDE/context-plugin"
  else
    TARGET="$GIT_SPEC"
    CONTEXT_TARGET="$GIT_SPEC::path:context-plugin"
  fi
  merge_cli_json uninstall
  merge_opencode_json uninstall "$CONTEXT_TARGET"
  case "$PLUGIN_DIR" in
    "$CONFIG_DIR"/plugins/*) rm -rf "$PLUGIN_DIR"; echo "• removido $PLUGIN_DIR" ;;
    *) echo "• mantendo $PLUGIN_DIR (fora de $CONFIG_DIR/plugins)" ;;
  esac
  echo "• agente/commands não foram removidos (apague à mão se quiser)."
  exit 0
fi

SCRIPT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

EXAMPLES_DIR=""
if [ -n "$DIR_OVERRIDE" ]; then
  # Modo dev: checkout local registrado direto, sem auto-update.
  PLUGIN_DIR="$DIR_OVERRIDE"
  [ -f "$PLUGIN_DIR/src/tui.ts" ] || { echo "! plugin não encontrado em $PLUGIN_DIR" >&2; exit 1; }
  TARGET="$PLUGIN_DIR"
  CONTEXT_TARGET="$PLUGIN_DIR/context-plugin"
  [ -d "$PLUGIN_DIR/examples" ] && EXAMPLES_DIR="$PLUGIN_DIR/examples"
else
  # Modo package: o OpenCode instala e atualiza (startup + a cada 24h).
  TARGET="$GIT_SPEC"
  CONTEXT_TARGET="$GIT_SPEC::path:context-plugin"
  if [ -d "$CONFIG_DIR/plugins/$NAME" ]; then
    rm -rf "$CONFIG_DIR/plugins/$NAME"
    echo "• removido clone antigo: $CONFIG_DIR/plugins/$NAME (agora o OpenCode gerencia o pacote)"
  fi
  if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/examples" ]; then
    EXAMPLES_DIR="$SCRIPT_DIR/examples"
  fi
fi

install_example() {
  local rel="$1" dest="$2" label="$3"
  if [ -f "$dest" ]; then
    echo "• $label já existe — mantendo o seu"
    return 0
  fi
  if [ -n "$EXAMPLES_DIR" ] && [ -f "$EXAMPLES_DIR/$rel" ]; then
    cp "$EXAMPLES_DIR/$rel" "$dest"
  elif command -v curl >/dev/null 2>&1; then
    if ! curl -fsSL "$RAW_BASE/examples/$rel" -o "$dest"; then
      rm -f "$dest"
      echo "! falha ao baixar $rel de $RAW_BASE" >&2
      return 1
    fi
  else
    echo "! sem examples locais e sem curl: instale $rel à mão" >&2
    return 0
  fi
  echo "• $label instalado"
}

mkdir -p "$CONFIG_DIR/agents" "$CONFIG_DIR/commands"
install_example "agents/ask.md" "$CONFIG_DIR/agents/ask.md" "agente ask"
if [ "$WITH_BG" = "1" ]; then
  install_example "commands/ask-bg.md" "$CONFIG_DIR/commands/ask-bg.md" "comando /ask-bg"
fi

merge_cli_json install
if [ "$WITH_CONTEXT" = "1" ]; then
  merge_opencode_json install "$CONTEXT_TARGET"
fi

echo
echo "✔ Pronto. Reinicie o OpenCode (TUI) uma vez e teste:"
echo "   /ask            → chat limpo"
echo "   /ask-fork       → fork da sessão atual"
echo "   /ask-bg pergunta → pergunta relâmpago em background"
if [ -n "$MODEL" ]; then echo "   modelo fixo: $MODEL"; fi
if [ -n "$LANG_TAG" ]; then echo "   idioma fixo das respostas: $LANG_TAG"; fi
if [ "$WITH_CONTEXT" = "1" ]; then echo "   poda de tokens (contexto): ativa no opencode.json"; fi
if [ -z "$DIR_OVERRIDE" ]; then
  echo "   update: automático ao abrir (segue $BRANCH); force com: opencode plugin update"
fi
exit 0
