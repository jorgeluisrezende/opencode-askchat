// opencode-askchat dev tool — usage snapshot recorder.
//
// A SERVER plugin (load it via the `plugins` array in opencode.json(c), not
// cli.json). It subscribes to `message.updated` and appends one JSON line per
// completed assistant message to a JSONL file, so token usage can be validated
// later with dev/usage_report.py (/usage).
//
// This is a development/measurement tool: it is NOT installed by install.sh
// and is not part of the ask-chat bundle.
import { Plugin } from "@opencode/plugin"
import { appendFile, mkdir } from "node:fs/promises"
import { dirname, resolve } from "node:path"

type UsageOptions = {
  /** Snapshot JSONL path. Default: $XDG_DATA_HOME/opencode/usage/snapshots.jsonl */
  file?: string
}

const DEFAULT_DIR = () => {
  const xdg = process.env.XDG_DATA_HOME ?? `${process.env.HOME}/.local/share`
  return resolve(xdg, "opencode/usage/snapshots.jsonl")
}

export default Plugin.define({
  id: "askchat.usage",
  setup(ctx) {
    const options = (ctx.options ?? {}) as UsageOptions
    const file = options.file ? resolve(options.file) : DEFAULT_DIR()

    // `message.updated` fires many times while a message streams; record each
    // assistant message once, when it is completed.
    const seen = new Set<string>()

    const line = (info: any): string | undefined => {
      if (info?.role !== "assistant") return undefined
      if (typeof info.id !== "string" || seen.has(info.id)) return undefined
      if (typeof info.time?.completed !== "number") return undefined
      seen.add(info.id)
      const model = [
        typeof info.providerID === "string" ? info.providerID : "?",
        typeof info.modelID === "string" ? info.modelID : "?",
        typeof info.variant === "string" ? `#${info.variant}` : "",
      ].join("/").replace(/\/$/, "")
      const ts = new Date(info.time.completed).toISOString()
      const tokens = info.tokens ?? {}
      const cache = tokens.cache ?? {}
      return JSON.stringify({
        ts,
        messageID: info.id,
        sessionID: typeof info.sessionID === "string" ? info.sessionID : "",
        agent: typeof info.agent === "string" ? info.agent : "?",
        model,
        tokens_in: Number(tokens.input ?? 0),
        tokens_out: Number(tokens.output ?? 0),
        reasoning: Number(tokens.reasoning ?? 0),
        cache_read: Number(cache.read ?? 0),
        cache_write: Number(cache.write ?? 0),
        cost: Number(info.cost ?? 0),
      })
    }

    const controller = new AbortController()

    void (async () => {
      for await (const event of ctx.event.subscribe({
        types: ["message.updated"],
        signal: controller.signal,
      })) {
        const text = line((event as any).properties?.info)
        if (!text) continue
        try {
          await mkdir(dirname(file), { recursive: true })
          await appendFile(file, text + "\n", "utf8")
        } catch (error) {
          console.error(`askchat.usage: failed to write ${file}: ${String(error)}`)
        }
      }
    })()

    return () => controller.abort()
  },
})
