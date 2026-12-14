#!/usr/bin/env bash
# opencodeaskchat installer — instala/reconfigura o plugin opencode-ask-chat.
#
# Uso:
#   ./install.sh [--model provedor/modelo[#variante]] [--mode clean|fork]
#                [--agent ID] [--lang TAG] [--no-bg] [--no-context]
#                [--dir CAMINHO] [--uninstall]
#
# Rodando do repositório, usa o próprio checkout como plugin.
# Rodando via curl | bash, clona para ~/.config/opencode/plugins/opencode-askchat.
set -euo pipefail

REPO_URL="${ASKCHAT_REPO_URL:-https://github.com/jorgeluisrezende/opencode-askchat.git}"
NAME="opencode-askchat"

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
  --dir CAMINHO                       Diretório do plugin (padrão: o próprio repo ou
                                      ~/.config/opencode/plugins/opencode-askchat)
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
    python3 - "$CLI_JSON" "$PLUGIN_DIR" "$MODE" "$AGENT" "$MODEL" "$LANG_TAG" "$action" <<'PY'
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

def is_ours(item):
    target = target_of(item)
    if not isinstance(target, str):
        return False
    if os.path.abspath(os.path.expanduser(target.rstrip("/"))) == os.path.abspath(os.path.expanduser(pkg.rstrip("/"))):
        return True
    return os.path.basename(target.rstrip("/")) in ("opencode-askchat", "opencodeaskchat")

def is_our_clone(item):
    target = target_of(item)
    return isinstance(target, str) and os.path.basename(target.rstrip("/")) in ("opencode-askchat", "opencodeaskchat")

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
    node - "$CLI_JSON" "$PLUGIN_DIR" "$MODE" "$AGENT" "$MODEL" "$LANG_TAG" "$action" <<'JS'
const fs = require("fs"), path = require("path")
const [file, pkg, mode, agent, model, lang, action] = process.argv.slice(2)
let data = {}
if (fs.existsSync(file)) {
  try { data = JSON.parse(fs.readFileSync(file, "utf8")) } catch (e) { console.error("! cli.json inválido, não vou tocá-lo: " + e.message); process.exit(2) }
}
let plugins = Array.isArray(data.plugins) ? data.plugins : []
const targetOf = (item) => (item && typeof item === "object" ? item.package : item)
const same = (a, b) => path.resolve(String(a).replace(/\/+$/, "")) === path.resolve(String(b).replace(/\/+$/, ""))
const base = (a) => path.basename(String(a).replace(/\/+$/, ""))
const kept = plugins.filter((item) => {
  const target = targetOf(item)
  if (typeof target !== "string") return true
  if (same(target, pkg)) return false
  return base(target) !== "opencode-askchat" && base(target) !== "opencodeaskchat"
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
    echo '  "plugins": [{ "package": "'"$PLUGIN_DIR"'", "options": { "mode": "'"$MODE"'", "agent": "'"$AGENT"'" } }]' >&2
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

def is_ours(item):
    target = target_of(item)
    if not isinstance(target, str):
        return False
    if os.path.abspath(os.path.expanduser(target.rstrip("/"))) == os.path.abspath(os.path.expanduser(pkg.rstrip("/"))):
        return True
    return os.path.basename(target.rstrip("/")) in ("opencode-askchat", "opencodeaskchat")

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
  merge_cli_json uninstall
  merge_opencode_json uninstall "$PLUGIN_DIR/context-plugin"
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

if [ -n "$DIR_OVERRIDE" ]; then
  PLUGIN_DIR="$DIR_OVERRIDE"
elif [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/src/tui.ts" ]; then
  PLUGIN_DIR="$SCRIPT_DIR"
  echo "• usando o checkout local: $PLUGIN_DIR"
else
  PLUGIN_DIR="$CONFIG_DIR/plugins/$NAME"
  mkdir -p "$CONFIG_DIR/plugins"
  if [ -d "$PLUGIN_DIR/.git" ]; then
    git -C "$PLUGIN_DIR" pull --ff-only
  elif command -v git >/dev/null 2>&1; then
    git clone --depth 1 "$REPO_URL" "$PLUGIN_DIR"
  else
    SLUG="$(printf '%s' "$REPO_URL" | sed -E 's#^.*github\.com[:/]##; s#\.git$##')"
    mkdir -p "$PLUGIN_DIR"
    curl -fsSL "https://codeload.github.com/$SLUG/tar.gz/HEAD" | tar xz --strip-components=1 -C "$PLUGIN_DIR"
  fi
fi

[ -f "$PLUGIN_DIR/src/tui.ts" ] || { echo "! plugin não encontrado em $PLUGIN_DIR" >&2; exit 1; }

mkdir -p "$CONFIG_DIR/agents" "$CONFIG_DIR/commands"
if [ -f "$CONFIG_DIR/agents/ask.md" ]; then
  echo "• agente ask já existe — mantendo o seu"
else
  cp "$PLUGIN_DIR/examples/agents/ask.md" "$CONFIG_DIR/agents/ask.md"
  echo "• agente ask instalado"
fi

if [ "$WITH_BG" = "1" ]; then
  if [ -f "$CONFIG_DIR/commands/ask-bg.md" ]; then
    echo "• comando /ask-bg já existe — mantendo o seu"
  else
    cp "$PLUGIN_DIR/examples/commands/ask-bg.md" "$CONFIG_DIR/commands/ask-bg.md"
    echo "• comando /ask-bg instalado"
  fi
fi

merge_cli_json install
if [ "$WITH_CONTEXT" = "1" ]; then
  merge_opencode_json install "$PLUGIN_DIR/context-plugin"
fi

echo
echo "✔ Pronto. Reinicie o OpenCode (TUI) e teste:"
echo "   /ask            → chat limpo"
echo "   /ask-fork       → fork da sessão atual"
echo "   /ask-bg pergunta → pergunta relâmpago em background"
if [ -n "$MODEL" ]; then echo "   modelo fixo: $MODEL"; fi
if [ -n "$LANG_TAG" ]; then echo "   idioma fixo das respostas: $LANG_TAG"; fi
if [ "$WITH_CONTEXT" = "1" ]; then echo "   poda de tokens (contexto): ativa no opencode.json"; fi
exit 0
