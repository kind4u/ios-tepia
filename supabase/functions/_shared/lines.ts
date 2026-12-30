import type { Segment } from "./claude.ts"

// deno-lint-ignore no-explicit-any
type Db = any

export interface FixedLine {
  topic: string
  segments: Segment[]
}

export function parseScript(script: string): Segment[] {
  return script.split("|").map((part): Segment => {
    const narration = part.match(/^\*(.+)\*$/)
    return narration ? { type: "narration", text: narration[1] } : { type: "dialogue", text: part }
  })
}

/** 성격 코드마다 테피가 먼저 건네는 문구 */
export async function loadLines(db: Db): Promise<Record<string, FixedLine[]>> {
  const { data, error } = await db.from("fixed_lines").select("temperament, topic, script").order("id")
  if (error) throw error
  const lines: Record<string, FixedLine[]> = {}
  for (const { temperament, topic, script } of data as { temperament: string; topic: string; script: string }[]) {
    (lines[temperament] ??= []).push({ topic, segments: parseScript(script) })
  }
  return lines
}
