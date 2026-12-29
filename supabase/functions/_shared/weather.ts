export interface Area {
  latitude: number
  longitude: number
}

export const WEATHER_ANSWERS = ["none", "now_or_later", "past"] as const
export type WeatherQuestion = Exclude<typeof WEATHER_ANSWERS[number], "none">

const CACHE_MS = 30 * 60_000
const CACHE_LIMIT = 500
const TIMEOUT_MS = 2_000

const cache = new Map<string, { text: string; expiresAt: number }>()

function sky(code: number): string {
  if (code <= 1) return "맑음"
  if (code === 2) return "구름 조금"
  if (code === 3) return "흐림"
  if (code <= 48) return "안개"
  if (code >= 95) return "천둥번개"
  if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "눈"
  return "비"
}

function warmth(apparent: number): string {
  if (apparent < -5) return "몹시 추움"
  if (apparent < 5) return "추움"
  if (apparent < 12) return "쌀쌀함"
  if (apparent < 20) return "선선함"
  if (apparent < 26) return "따뜻함"
  if (apparent < 31) return "더움"
  return "몹시 더움"
}

/** 예: "맑음, 추움, 바람이 많이 붊". 수치는 프롬프트에 넣지 않으려고 등급으로만 돌려줌 */
export function describeWeather(current: Record<string, unknown>): string {
  const { apparent_temperature: apparent, relative_humidity_2m: humidity, weather_code: code, wind_speed_10m: wind } = current
  if (
    typeof apparent !== "number" || typeof humidity !== "number" || typeof code !== "number" || typeof wind !== "number"
  ) {
    throw new Error("unreadable_weather")
  }
  const parts = [sky(code), warmth(apparent)]
  if (wind >= 9) parts.push("바람이 많이 붊")
  else if (wind >= 5.5) parts.push("바람이 조금 붊")
  if (humidity >= 75 && apparent >= 20) parts.push("습함")
  else if (humidity <= 30) parts.push("건조함")
  return parts.join(", ")
}

function partOfDay(hour: number): string {
  return hour < 6 ? "새벽" : hour < 12 ? "오전" : hour < 18 ? "오후" : hour < 21 ? "저녁" : "밤"
}

interface Hour {
  time: string
  code: number
  chance: number
  apparent: number
}

function parseHours(hourly: Record<string, unknown>): Hour[] {
  const { time, weather_code: codes, precipitation_probability: chances, apparent_temperature: apparents } = hourly
  if (![time, codes, chances, apparents].every(Array.isArray)) return []
  return (time as unknown[])
    .map((t, i) => ({
      time: t,
      code: (codes as unknown[])[i],
      chance: (chances as unknown[])[i],
      apparent: (apparents as unknown[])[i],
    }))
    .filter((h): h is Hour =>
      typeof h.time === "string" && typeof h.code === "number" && typeof h.chance === "number" &&
      typeof h.apparent === "number"
    )
}

function precipitation(hours: Hour[]): string {
  const wet = hours.filter((h) => h.code >= 51 && h.chance >= 30)
  const first = wet.find((h) => h.chance >= 60) ?? wet[0]
  if (!first) return "비나 눈은 안 올 듯함"
  const kind = sky(first.code) === "눈" ? "눈이" : "비가"
  const when = partOfDay(Number(first.time.slice(11, 13)))
  return `${when}에 ${kind} ${first.chance >= 60 ? "올 듯함" : "올지도 모름"}`
}

/** now와 hourly.time은 같은 지역 시각("2026-12-28T16:30")이어야 함 */
export function describeForecast(now: string, hourly: Record<string, unknown>): string[] {
  const hours = parseHours(hourly)
  const today = hours.filter((h) => h.time.slice(0, 10) === now.slice(0, 10))
  const tomorrow = hours.filter((h) => h.time.slice(0, 10) > now.slice(0, 10))
  const rest = today.filter((h) => h.time > now)
  const lines: string[] = []
  if (rest.length) lines.push(`이따가(추측하듯): ${precipitation(rest)}`)
  if (today.length && tomorrow.length) {
    const high = (list: Hour[]) => Math.max(...list.map((h) => h.apparent))
    const change = high(tomorrow) - high(today)
    const compared = change >= 3 ? "오늘보다 따뜻함" : change <= -3 ? "오늘보다 추움" : "오늘과 비슷함"
    lines.push(`내일(추측하듯): 낮에 ${warmth(high(tomorrow))}, ${compared}, ${precipitation(tomorrow)}`)
  }
  return lines
}

/** 날씨를 알 수 없으면 null. 날씨 때문에 대화가 막히지 않게 오류를 던지지 않음 */
export async function currentWeather(area: Area | null): Promise<string | null> {
  if (!area) return null
  const key = `${area.latitude},${area.longitude}`
  const cached = cache.get(key)
  if (cached && cached.expiresAt > Date.now()) return cached.text
  try {
    const query = new URLSearchParams({
      latitude: String(area.latitude),
      longitude: String(area.longitude),
      current: "apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m",
      hourly: "apparent_temperature,weather_code,precipitation_probability",
      forecast_days: "2",
      timezone: "auto",
      wind_speed_unit: "ms",
    })
    const res = await fetch(`https://api.open-meteo.com/v1/forecast?${query}`, { signal: AbortSignal.timeout(TIMEOUT_MS) })
    if (!res.ok) throw new Error(`open_meteo:${res.status}`)
    const { current = {}, hourly = {} } = await res.json()
    const text = [`지금(몸으로 느끼는 대로 대강): ${describeWeather(current)}`, ...describeForecast(String(current.time ?? ""), hourly)].join("\n")
    if (cache.size >= CACHE_LIMIT) cache.clear()
    cache.set(key, { text, expiresAt: Date.now() + CACHE_MS })
    return text
  } catch (error) {
    console.error("current_weather", error)
    return null
  }
}

const IP_PATTERN = /^[0-9a-f.:]{3,45}$/i

/** 위치 권한 없이 접속 IP로 도시를 짐작함. 도시까지 알 수 없으면 엉뚱한 지역 날씨를 주지 않게 null */
export async function areaOf(req: Request): Promise<Area | null> {
  const ip = req.headers.get("x-forwarded-for")?.split(",")[0].trim() ?? ""
  if (!IP_PATTERN.test(ip)) return null
  try {
    const res = await fetch(`https://get.geojs.io/v1/ip/geo/${ip}.json`, { signal: AbortSignal.timeout(TIMEOUT_MS) })
    if (!res.ok) throw new Error(`geojs:${res.status}`)
    const place = await res.json()
    const latitude = Number.parseFloat(place.latitude)
    const longitude = Number.parseFloat(place.longitude)
    if (!place.city || !Number.isFinite(latitude) || !Number.isFinite(longitude)) return null
    return { latitude: Math.round(latitude * 10) / 10, longitude: Math.round(longitude * 10) / 10 }
  } catch (error) {
    console.error("area_of", error instanceof Error ? error.message : "unknown")
    return null
  }
}
