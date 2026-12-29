import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import {
  NotOwnedError,
  UnknownItemError,
  loadInstalled,
  loadOwned,
  parseInstalled,
  saveInstalled,
} from "../_shared/room.ts"

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    const userId = ctx.userClaims!.id
    const db = ctx.supabaseAdmin

    try {
      if (req.method === "GET") {
        const [installed, owned] = await Promise.all([loadInstalled(db, userId), loadOwned(db, userId)])
        return Response.json({ installed, owned })
      }

      if (req.method === "PUT") {
        let body: unknown
        try {
          body = await req.json()
        } catch {
          return Response.json({ error: "invalid_json" }, { status: 400 })
        }
        const owned = await loadOwned(db, userId)
        const installed = parseInstalled(body, owned)
        await saveInstalled(db, userId, installed)
        return Response.json({ installed, owned })
      }

      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    } catch (error) {
      if (error instanceof UnknownItemError) return Response.json({ error: "unknown_item" }, { status: 400 })
      if (error instanceof NotOwnedError) return Response.json({ error: "not_owned" }, { status: 403 })
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
  }),
}
