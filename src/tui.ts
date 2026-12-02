// opencode-ask-chat — abre um chat "ask" numa sessão própria, com composer,
// sem poluir a sessão atual. Compatível com OpenCode V2 (TUI).
//
// Modos:
//   clean — sessão nova, histórico vazio, agente configurável (padrão: ask)
//   fork  — copia o histórico da sessão atual e troca o agente para ask
//
// Contexto de projeto: se o ai-memory estiver configurado, o briefing entra
// sozinho no SessionStart da sessão nova (ou o agente chama memory_briefing).
import { Plugin } from "@opencode/plugin/tui"

type AskMode = "clean" | "fork"

type AskOptions = {
  /** "clean" cria uma sessão vazia; "fork" copia o histórico da sessão atual. */
  mode?: AskMode
  /** ID do agente usado no chat. Padrão: "ask". */
  agent?: string
  /** Se true (padrão), o texto digitado após o comando é enviado como pergunta. */
  prompt?: boolean
  /** Modelo do chat: "provider/model" ou "provider/model#variant". */
  model?: string
  /** Se true, mostra um toast ao carregar (diagnóstico). */
  debug?: boolean
}

type ModelRef = { providerID: string; id: string; variant?: string }

function parseModel(value: unknown): ModelRef | undefined {
  if (typeof value !== "string") return undefined
  const raw = value.trim()
  if (!raw) return undefined
  const [ref, variant] = raw.split("#")
  const slash = ref.indexOf("/")
  if (slash <= 0 || slash === ref.length - 1) return undefined
  return { providerID: ref.slice(0, slash), id: ref.slice(slash + 1), ...(variant ? { variant } : {}) }
}

export default Plugin.define({
  id: "ask-chat",
  setup(context) {
    const options = (context.options ?? {}) as AskOptions
    const defaultMode: AskMode = options.mode === "fork" ? "fork" : "clean"
    const agent = typeof options.agent === "string" && options.agent.trim() ? options.agent.trim() : "ask"
    const autoPrompt = options.prompt !== false
    const toast = (message: string, variant: "success" | "warning" | "error" = "success") =>
      context.ui.toast.show({ title: "ask-chat", message, variant })

    const currentSessionID = (): string | undefined => {
      try {
        const route = context.ui.router.current() as { type?: string; sessionID?: string } | undefined
        if (route && route.type === "session" && typeof route.sessionID === "string") return route.sessionID
      } catch {}
      return undefined
    }

    // O client pode devolver o corpo direto ou embrulhado em { data }.
    const unwrap = (response: any): any =>
      response && typeof response === "object" && "data" in response ? response.data : response

    async function submit(sessionID: string, text: string) {
      // O primeiro prompt logo após criar a sessão pode se perder numa corrida
      // de entrega; uma segunda tentativa resolve.
      for (let attempt = 0; attempt < 2; attempt++) {
        try {
          await context.client.session.prompt({ sessionID, text })
          return true
        } catch (error) {
          if (attempt === 1) {
            toast(`Chat criado, mas o prompt falhou: ${String(error)}`, "warning")
            return false
          }
          await new Promise((resolve) => setTimeout(resolve, 400))
        }
      }
      return false
    }

    async function openChat(requested: AskMode, input?: string) {
      const location = context.location ?? context.data.location.default()
      const model = parseModel(options.model)
      let mode: AskMode = requested
      let sessionID: string | undefined

      try {
        if (mode === "fork") {
          const parentID = currentSessionID()
          if (!parentID) {
            toast("Nenhuma sessão atual para forkar; abrindo chat limpo.", "warning")
            mode = "clean"
          } else {
            const forked = unwrap(await context.client.session.fork({ sessionID: parentID }))
            sessionID = forked?.id
            if (sessionID) {
              await context.client.session.switchAgent({ sessionID, agent })
              if (model) await context.client.session.switchModel({ sessionID, model })
            }
          }
        }

        if (!sessionID) {
          const created = unwrap(
            await context.client.session.create({ title: "Chat ask", agent, location, ...(model ? { model } : {}) }),
          )
          sessionID = created?.id
        }
      } catch (error) {
        toast(`Não consegui criar o chat: ${String(error)}`, "error")
        return
      }

      if (!sessionID) {
        toast("O servidor não devolveu o id da sessão.", "error")
        return
      }

      try {
        if (context.ui.tabs.enabled()) context.ui.tabs.focus(sessionID)
        else context.ui.router.navigate({ type: "session", sessionID })
      } catch {
        context.ui.router.navigate({ type: "session", sessionID })
      }

      const question = (input ?? "").trim()
      if (autoPrompt && question) await submit(sessionID, question)
      toast(mode === "fork" ? "Chat ask (fork) aberto." : "Chat ask aberto.")
    }

    context.keymap.layer(() => ({
      mode: "global",
      commands: [
        {
          id: "askchat.ask",
          title: "Abrir chat ask",
          group: "Ask",
          bind: "ctrl+alt+a",
          palette: true,
          slash: { name: "ask", arguments: true },
          run: (input?: string) => openChat(defaultMode, input),
        },
        {
          id: "askchat.clean",
          title: "Abrir chat ask limpo",
          group: "Ask",
          palette: true,
          slash: { name: "ask-clean", arguments: true },
          run: (input?: string) => openChat("clean", input),
        },
        {
          id: "askchat.fork",
          title: "Abrir chat ask com fork",
          group: "Ask",
          bind: "ctrl+alt+shift+a",
          palette: true,
          slash: { name: "ask-fork", arguments: true },
          run: (input?: string) => openChat("fork", input),
        },
      ],
    }))

    if (options.debug === true) toast("Plugin carregado (debug).")
  },
})
