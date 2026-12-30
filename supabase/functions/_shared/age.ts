// public.pet_age_months와 같은 규칙. 바꾸면 둘 다 바꿔야 함
export const MAX_AGE_MONTHS = 144
const STEP_MONTHS = 3
const STEP_DAYS = 2
const DAY_MS = 24 * 60 * 60 * 1000
const KST_OFFSET_MS = 9 * 60 * 60 * 1000

function koreanDay(date: Date): number {
  return Math.floor((date.getTime() + KST_OFFSET_MS) / DAY_MS)
}

export function petAge(adoptionAgeMonths: number, adoptedAt: Date, now = new Date()): {
  ageMonths: number
  nextGrowthAt: Date | null
} {
  const adoptedDay = koreanDay(adoptedAt)
  const steps = Math.floor(Math.max(0, koreanDay(now) - adoptedDay) / STEP_DAYS)
  const ageMonths = Math.min(MAX_AGE_MONTHS, adoptionAgeMonths + steps * STEP_MONTHS)
  if (ageMonths >= MAX_AGE_MONTHS) return { ageMonths, nextGrowthAt: null }
  return { ageMonths, nextGrowthAt: new Date((adoptedDay + (steps + 1) * STEP_DAYS) * DAY_MS - KST_OFFSET_MS) }
}
