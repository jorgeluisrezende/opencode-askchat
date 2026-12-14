// opencode-ask-chat — plugin de SERVIDOR para economizar tokens no chat ask.
//
// Carregado pelo array `plugins` do opencode.json(c) (plugins de servidor não
// vão no cli.json). Registra um único hook `context` e só age nas sessões cujo
// agente é o agente ask configurado (padrão: "ask"):
//
//   a) remove do request os schemas de ferramentas que o ask nunca usa
//      (edit/write/patch/subagent/skill/...), encurtando a parte fixa de toda
//      chamada ao modelo;
//   b) poda saídas antigas de ferramentas de shell: o que veio antes da última
//      mensagem do usuário vira um placeholder de 1 linha, e a saída do turno
//      atual é cortada em `keepChars`.
//
// As mudanças valem só para a chamada ao modelo; o histórico gravado não é
// alterado (o hook recebe uma cópia montada do request).
import { Plugin } from "@opencode/plugin"

type TrimOptions = {
  /** ID do agente ao qual o plugin se aplica. Padrão: "ask". */
  agent?: string
  /** Ferramentas removidas do request do ask. Padrão: as que um chat de Q&A nunca usa. */
  tools?: string[]
  /** Ferramentas cuja saída é podada. Padrão: ["shell"]. */
  prune?: string[]
  /** Caracteres mantidos da saída do turno atual. Padrão: 4000. */
  keepChars?: number
}

const DEFAULT_TOOLS = ["edit", "write", "patch", "subagent", "skill", "generate_image", "todowrite"]
const PLACEHOLDER = "[output omitted to save tokens]"

function messageRole(message: any): string | undefined {
  return message?.type ?? message?.info?.type ?? message?.role
}

function messageParts(message: any): any[] {
  if (Array.isArray(message?.content)) return message.content
  if (Array.isArray(message?.parts)) return message.parts
  return []
}

export default Plugin.define({
  id: "askchat.trim",
  setup(ctx) {
    const options = (ctx.options ?? {}) as TrimOptions
    const agent = typeof options.agent === "string" && options.agent.trim() ? options.agent.trim() : "ask"
    const tools = Array.isArray(options.tools) ? options.tools : DEFAULT_TOOLS
    const prune = Array.isArray(options.prune) ? options.prune : ["shell"]
    const keepChars =
      typeof options.keepChars === "number" && Number.isFinite(options.keepChars) && options.keepChars >= 0
        ? Math.floor(options.keepChars)
        : 4000

    ctx.session.hook("context", (event) => {
      if (event.agent !== agent) return

      // (a) Esconde schemas de ferramentas que o agente não pode usar de todo
      // jeito (as permissões negam, mas o schema ainda era enviado).
      for (const name of tools) delete event.tools[name]

      // (b) Poda saídas de shell antigas, mantendo as do turno atual.
      let lastUser = -1
      event.messages.forEach((message, index) => {
        if (messageRole(message) === "user") lastUser = index
      })

      event.messages.forEach((message, index) => {
        for (const part of messageParts(message)) {
          // No wire, o resultado é uma part `tool-result` ({ id, name, result }).
          if (part?.type !== "tool-result" || !prune.includes(part.name)) continue
          const result = part.result
          if (result?.type !== "text" || typeof result.value !== "string" || !result.value) continue

          if (index < lastUser) {
            // Turno antigo: o modelo não precisa mais da saída, só do fato de
            // que o comando rodou.
            part.result = { type: "text", value: PLACEHOLDER }
            continue
          }

          // Turno atual: corta saídas gigantes para não estourar o contexto.
          if (result.value.length > keepChars) {
            part.result = {
              type: "text",
              value: `${result.value.slice(0, keepChars)}\n…[${result.value.length - keepChars} chars clipped]`,
            }
          }
        }
      })
    })
  },
})
