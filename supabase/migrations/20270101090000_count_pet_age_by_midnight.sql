create or replace function public.pet_age_months(p_adoption_age_months int, p_adopted_at timestamptz, p_at timestamptz default now())
returns int
language sql
stable
set search_path = ''
as $$
  select least(144, p_adoption_age_months + 3 * (greatest(0,
    (p_at at time zone 'Asia/Seoul')::date - (p_adopted_at at time zone 'Asia/Seoul')::date
  ) / 2))
$$;

comment on function public.pet_age_months(int, timestamptz, timestamptz) is '게임 나이. adopted_at의 시각과 상관없이 한국 시간 자정을 두 번 넘길 때마다 3개월씩 자라고 144개월(12년)에서 멈춤. 144개월이면 환생 대상';
