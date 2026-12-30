import { isDeveloper } from "./dev.ts"
import type { RoomScene } from "./prompts.ts"

// deno-lint-ignore no-explicit-any
type Db = any

const SLOTS = ["room", "large", "small", "rug", "toy"] as const
type Slot = typeof SLOTS[number]

/** 자리마다 설치한 아이템. null이면 비운 자리 */
export type Installed = Record<Slot, string | null>
/** 자리마다 아이템별 보유 여부 */
export type Owned = Record<Slot, Record<string, boolean>>

/** 모르는 아이템이거나 자리가 맞지 않음 */
export class UnknownItemError extends Error {}
/** 보유하지 않은 아이템 */
export class NotOwnedError extends Error {}

export function parseInstalled(raw: unknown, owned: Owned): Installed {
  const input = (raw ?? {}) as Record<string, unknown>
  const installed = {} as Installed
  for (const slot of SLOTS) {
    const item = input[slot] ?? null
    if (item !== null) {
      if (typeof item !== "string" || !Object.hasOwn(owned[slot], item)) throw new UnknownItemError(slot)
      if (!owned[slot][item]) throw new NotOwnedError(item)
    }
    installed[slot] = item
  }
  return installed
}

/** 개발자 계정은 모두 보유한 것으로 봄 */
export async function loadOwned(db: Db, userId: string): Promise<Owned> {
  const [items, acquired] = await Promise.all([
    db.from("decoration_items").select("code, slot, required_breed").order("sort_order"),
    db.from("owned_decorations").select("item").eq("user_id", userId),
  ])
  if (items.error) throw items.error
  if (acquired.error) throw acquired.error
  const all = isDeveloper(userId)
  const acquiredItems = new Set(acquired.data.map((row: { item: string }) => row.item))
  const owned: Owned = { room: {}, large: {}, small: {}, rug: {}, toy: {} }
  for (const { code, slot, required_breed } of items.data as { code: string; slot: Slot; required_breed: string | null }[]) {
    owned[slot][code] = all || required_breed === null || acquiredItems.has(code)
  }
  return owned
}

/** 한 번도 꾸미지 않았으면 null */
export async function loadInstalled(db: Db, userId: string): Promise<Installed | null> {
  const { data, error } = await db.from("room_decorations").select(SLOTS.join(", ")).eq("user_id", userId).maybeSingle()
  if (error) throw error
  return data
}

export async function saveInstalled(db: Db, userId: string, installed: Installed): Promise<void> {
  const { error } = await db.from("room_decorations")
    .upsert({ user_id: userId, ...installed, updated_at: new Date().toISOString() })
  if (error) throw error
}

// 앱의 RoomDecoration.initial과 같아야 함
const INITIAL: Installed = { room: "study", large: "desk", small: "plant", rug: null, toy: null }

/** 테피에게 알려 줄 지금 방의 모습 */
export async function loadScene(db: Db, userId: string): Promise<RoomScene> {
  const [items, saved] = await Promise.all([
    db.from("decoration_items").select("code, description"),
    loadInstalled(db, userId),
  ])
  if (items.error) throw items.error
  const descriptions = new Map((items.data as { code: string; description: string }[]).map((i) => [i.code, i.description]))
  const installed = saved ?? INITIAL
  const describe = (code: string | null) => code ? descriptions.get(code) ?? null : null
  return {
    background: describe(installed.room ?? INITIAL.room),
    furniture: [installed.large, installed.small, installed.rug].map(describe).filter((d) => d !== null),
    toy: describe(installed.toy),
  }
}
