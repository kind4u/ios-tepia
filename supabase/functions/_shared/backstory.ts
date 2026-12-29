import type { Backstory } from "./prompts.ts"

// deno-lint-ignore no-explicit-any
type Db = any

interface Row {
  id: number
  kind: string
  content: string
  told_at: string | null
}

/** startedAt 뒤에 들려준 이야기는 아직 안 들려준 것으로 봄: 대화 도중에 시스템 프롬프트가 바뀌면 캐시가 깨짐 */
export async function loadBackstory(db: Db, userId: string, startedAt: Date): Promise<Backstory> {
  const { data, error } = await db.rpc("ensure_pet_backstories", { p_user_id: userId })
  if (error) throw error
  const rows = data as Row[]
  return {
    meeting: rows.find((row) => row.kind === "meeting")?.content ?? null,
    stories: rows
      .filter((row) => row.kind !== "meeting")
      .map((row, index) => ({
        id: row.id,
        number: index + 1,
        text: row.content,
        told: row.told_at !== null && new Date(row.told_at) < startedAt,
      })),
  }
}

export async function markTold(db: Db, userId: string, backstory: Backstory, numbers: number[]): Promise<void> {
  const ids = backstory.stories.filter((story) => numbers.includes(story.number)).map((story) => story.id)
  if (!ids.length) return
  const { error } = await db.from("pet_backstories")
    .update({ told_at: new Date().toISOString() })
    .eq("user_id", userId)
    .in("id", ids)
    .is("told_at", null)
  if (error) throw error
}
