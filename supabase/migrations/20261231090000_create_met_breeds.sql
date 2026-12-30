create table public.met_breeds (
  user_id uuid not null references auth.users (id) on delete cascade,
  breed text not null references public.breeds (code) on delete cascade,
  first_met_at timestamptz not null default now(),
  primary key (user_id, breed)
);

alter table public.met_breeds enable row level security;

comment on table public.met_breeds is '테피 도감. 사용자가 입양한 적 있는 견종과 처음 만난 시각. 다른 테피를 키워도 지우지 않음';

create function public.record_met_breed()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  insert into public.met_breeds (user_id, breed, first_met_at)
  select new.user_id, new.breed, new.met_at where new.breed is not null
  on conflict do nothing;
  return null;
end;
$$;

revoke all on function public.record_met_breed() from public, anon, authenticated;

create trigger record_met_breed
after insert on public.pet_personas
for each row execute function public.record_met_breed();

insert into public.met_breeds (user_id, breed, first_met_at)
select user_id, breed, met_at from public.pet_personas where breed is not null;

-- 희귀 견종 전용 아이템은 그 견종을 입양해야만 받으므로, 지금은 없는 테피도 이 기록으로 되살림
insert into public.met_breeds (user_id, breed, first_met_at)
select o.user_id, i.required_breed, min(o.acquired_at)
from public.owned_decorations o
join public.decoration_items i on i.code = o.item
where i.required_breed is not null
group by o.user_id, i.required_breed
on conflict do nothing;
