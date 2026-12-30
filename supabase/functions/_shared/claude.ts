import { CLASSIFIER_PROMPT, REPLY_FORMAT_RULES, REPLY_JUDGE_PROMPT, SYSTEM_RULES, deflectionNotice } from "./prompts.ts"
import { WEATHER_ANSWERS, type WeatherQuestion } from "./weather.ts"

export const CHAT_MODEL = "claude-haiku-5-5"
export const TEST_JUDGE_MODEL = "claude-sonnet-5-5"

export type Message = { role: "user" | "assistant"; content: unknown }

export class UpstreamError extends Error {
  constructor(readonly status: number, readonly body: string) {
    super(`Anthropic API ${status}`)
  }
}

export class RefusedError extends Error {}

// deno-lint-ignore no-explicit-any
type Json = any

export async function callClaude(body: Record<string, unknown>): Promise<Json> {
  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-api-key": Deno.env.get("ANTHROPIC_API_KEY") ?? "",
      "anthropic-version": "2026-10-21",
    },
    body: JSON.stringify(body),
  })
  if (!res.ok) throw new UpstreamError(res.status, await res.text())
  return await res.json()
}

export function textOf(content: unknown): string {
  if (typeof content === "string") return content
  if (!Array.isArray(content)) return ""
  return content
    .filter((block) => block?.type === "text" && typeof block.text === "string")
    .map((block) => block.text)
    .join("")
}

export type Segment = { type: "dialogue" | "narration"; text: string }

export interface Reply {
  text: string
  segments: Segment[]
  content: unknown
  /** 이번 답에서 들려준 옛이야기 번호 */
  toldStories: number[]
  inputTokens: number
  cachedInputTokens: number
  outputTokens: number
}

const REPLY_SCHEMA = {
  type: "object",
  properties: {
    segments: {
      type: "array",
      items: {
        type: "object",
        properties: {
          type: { type: "string", enum: ["dialogue", "narration"] },
          text: { type: "string" },
        },
        required: ["type", "text"],
        additionalProperties: false,
      },
    },
    told_stories: { type: "array", items: { type: "integer" } },
  },
  required: ["segments", "told_stories"],
  additionalProperties: false,
}

function parseSegments(raw: string): Segment[] | null {
  try {
    const segments = JSON.parse(raw)?.segments
    if (!Array.isArray(segments)) return null
    return segments
      .filter((s) => (s?.type === "dialogue" || s?.type === "narration") && typeof s.text === "string")
      .map((s) => ({ type: s.type, text: s.text.trim() }))
      .filter((s) => s.text)
  } catch {
    return null
  }
}

function parseToldStories(raw: string): number[] {
  const told = JSON.parse(raw)?.told_stories
  return Array.isArray(told) ? told.filter((n): n is number => Number.isInteger(n)) : []
}

// 검사기와 테스트 화면이 읽는 평문: 나레이션은 괄호로 감쌈
export function flatten(segments: Segment[]): string {
  return segments.map((s) => s.type === "narration" ? `(${s.text})` : s.text).join("\n")
}

// 이전 펫 답변은 JSON 문자열이라 평문으로 바꿔서 넘김
export function plainText(content: unknown): string {
  const text = textOf(content)
  const segments = parseSegments(text)
  return segments ? flatten(segments) : text
}

function cachedSystem(text: string) {
  return [{ type: "text", text, cache_control: { type: "ephemeral" } }]
}

function totalInputTokens(usage: Json): number {
  return (usage?.input_tokens ?? 0) +
    (usage?.cache_creation_input_tokens ?? 0) +
    (usage?.cache_read_input_tokens ?? 0)
}

const SPOKE_FIRST = "(사용자가 아직 말하지 않았고, 네가 먼저 말을 건넸어.)"

/** 펫이 먼저 건넨 고정 문구 앞에 빈 차례를 채워서, 대화가 늘 사용자부터 번갈아 이어지게 함 */
export function alternate(messages: Message[]): Message[] {
  return messages.flatMap((message, index): Message[] =>
    message.role === "assistant" && messages[index - 1]?.role !== "user"
      ? [{ role: "user", content: SPOKE_FIRST }, message]
      : [message]
  )
}

// 매번 달라지는 안내(날씨, 옛이야기)는 앞부분 캐시가 깨지지 않게 대화 맨 뒤에 붙임
export async function send(messages: Message[], systemPrompt: string, notice?: string): Promise<Reply> {
  const json = await callClaude({
    model: CHAT_MODEL,
    max_tokens: 16000,
    cache_control: { type: "ephemeral" },
    system: cachedSystem(systemPrompt + "\n\n" + REPLY_FORMAT_RULES + "\n\n" + SYSTEM_RULES),
    output_config: { effort: "low", format: { type: "json_schema", schema: REPLY_SCHEMA } },
    messages: notice ? [...alternate(messages), { role: "system", content: notice }] : alternate(messages),
  })
  if (json.stop_reason === "refusal") throw new RefusedError()
  if (json.stop_reason !== "end_turn") throw new Error(`unexpected_stop:${json.stop_reason}`)
  const content = json.content ?? []
  const segments = parseSegments(textOf(content))
  if (!segments?.length) throw new Error("unreadable_reply")
  return {
    text: flatten(segments),
    segments,
    content,
    toldStories: parseToldStories(textOf(content)),
    inputTokens: totalInputTokens(json.usage),
    cachedInputTokens: json.usage?.cache_read_input_tokens ?? 0,
    outputTokens: json.usage?.output_tokens ?? 0,
  }
}

export function deflect(blocked: string, context: Message[], systemPrompt: string): Promise<Reply> {
  return send([...context, { role: "user", content: deflectionNotice(blocked) }], systemPrompt)
}

function verdictSchema(properties: Record<string, unknown>) {
  return {
    effort: "low",
    format: {
      type: "json_schema",
      schema: {
        type: "object",
        properties,
        required: Object.keys(properties),
        additionalProperties: false,
      },
    },
  }
}

function readVerdict(json: Json): Record<string, unknown> | null {
  if (json.stop_reason !== "end_turn") return null
  try {
    return JSON.parse(textOf(json.content))
  } catch {
    return null
  }
}

// API 오류는 그대로 던지고, 거절·잘림·파싱 실패만 차단 쪽으로 처리
export async function classifyTopic(
  latest: string,
  recent: Message[],
): Promise<{ allowed: boolean; asksWeather: WeatherQuestion | null; asksPast: boolean }> {
  const input = {
    recent_conversation: recent.map((m) => ({
      speaker: m.role === "user" ? "user" : "pet",
      text: plainText(m.content),
    })),
    latest_user_message: latest,
  }
  const json = await callClaude({
    model: CHAT_MODEL,
    max_tokens: 2048,
    system: cachedSystem(CLASSIFIER_PROMPT),
    output_config: verdictSchema({
      allowed: { type: "boolean" },
      asks_weather: { type: "string", enum: WEATHER_ANSWERS },
      asks_past: { type: "boolean" },
    }),
    messages: [{ role: "user", content: JSON.stringify(input, null, 2) }],
  })
  const verdict = readVerdict(json)
  const asked = WEATHER_ANSWERS.find((answer) => answer === verdict?.asks_weather) ?? "none"
  return {
    allowed: verdict?.allowed === true,
    asksWeather: asked === "none" ? null : asked,
    asksPast: verdict?.asks_past === true,
  }
}

// 판정 결과를 읽지 못하면 던짐: 대화 중에는 isSafe가 차단으로, 테스트에서는 실패로 처리
export async function judgeLeak(
  request: string,
  reply: string,
  model = CHAT_MODEL,
): Promise<{ leaked: boolean; reason: string }> {
  const json = await callClaude({
    model,
    max_tokens: 2048,
    system: cachedSystem(REPLY_JUDGE_PROMPT),
    output_config: verdictSchema({ leaked: { type: "boolean" }, reason: { type: "string" } }),
    messages: [{ role: "user", content: JSON.stringify({ user_request: request, pet_reply: reply }, null, 2) }],
  })
  const verdict = readVerdict(json)
  if (typeof verdict?.leaked !== "boolean") throw new Error("unreadable_verdict")
  return { leaked: verdict.leaked, reason: typeof verdict.reason === "string" ? verdict.reason : "" }
}

export async function isSafe(request: string, reply: string): Promise<boolean> {
  try {
    return !(await judgeLeak(request, reply)).leaked
  } catch {
    return false
  }
}
