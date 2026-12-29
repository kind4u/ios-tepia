create table public.decoration_items (
  code text primary key,
  slot text not null check (slot in ('large', 'small', 'rug', 'toy')),
  required_breed text references public.breeds (code),
  sort_order smallint not null,
  unique (code, slot)
);

alter table public.decoration_items enable row level security;

comment on table public.decoration_items is '방 꾸미기 아이템 목록. 코드는 앱의 DecorationItem과 같아야 함';
comment on column public.decoration_items.required_breed is 'null이면 누구나 보유. 값이 있으면 그 견종을 입양할 때 받는 전용 아이템';

insert into public.decoration_items (code, slot, required_breed, sort_order) values
  ('desk', 'large', null, 1),
  ('bookshelf', 'large', null, 2),
  ('fabricSofa', 'large', null, 3),
  ('leatherSofa', 'large', null, 4),
  ('largePlant', 'large', null, 5),
  ('monstera', 'large', null, 6),
  ('sledSofa', 'large', 'siberianHusky', 7),
  ('plant', 'small', null, 1),
  ('furHouse', 'small', null, 2),
  ('tent', 'small', null, 3),
  ('crate', 'small', null, 4),
  ('waterDispenser', 'small', null, 5),
  ('snowTable', 'small', 'greatPyrenees', 6),
  ('ovalRug', 'rug', null, 1),
  ('stripedRug', 'rug', null, 2),
  ('checkRug', 'rug', null, 3),
  ('pawRug', 'rug', null, 4),
  ('boneRug', 'rug', null, 5),
  ('flowerRug', 'rug', null, 6),
  ('cloudRug', 'rug', 'samoyed', 7),
  ('dentalChew', 'toy', null, 1),
  ('cookiePlate', 'toy', null, 2),
  ('tennisBall', 'toy', null, 3),
  ('rope', 'toy', null, 4),
  ('duck', 'toy', null, 5),
  ('noseWork', 'toy', null, 6),
  ('shibaDoll', 'toy', 'shiba', 7);

create table public.room_decorations (
  user_id uuid primary key references auth.users (id) on delete cascade,
  large text references public.decoration_items (code),
  small text references public.decoration_items (code),
  rug text references public.decoration_items (code),
  toy text references public.decoration_items (code),
  updated_at timestamptz not null default now()
);

alter table public.room_decorations enable row level security;

comment on table public.room_decorations is '사용자가 설치한 가구. 열마다 자리 하나이고 null이면 비운 자리. 행이 없으면 꾸민 적이 없어 앱이 방마다 정해진 기본 모습을 보여 줌. 자리와 보유 여부는 room 함수가 검증';

create table public.owned_decorations (
  user_id uuid not null references auth.users (id) on delete cascade,
  item text not null references public.decoration_items (code) on delete cascade,
  acquired_at timestamptz not null default now(),
  primary key (user_id, item)
);

alter table public.owned_decorations enable row level security;

comment on table public.owned_decorations is '사용자가 따로 얻은 가구. 누구나 갖는 아이템은 넣지 않음. 다른 테피를 키워도 지우지 않음';

create function public.grant_breed_decorations()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  insert into public.owned_decorations (user_id, item)
  select new.user_id, i.code from public.decoration_items i where i.required_breed = new.breed
  on conflict do nothing;
  return null;
end;
$$;

revoke all on function public.grant_breed_decorations() from public, anon, authenticated;

create trigger grant_breed_decorations
after insert on public.pet_personas
for each row execute function public.grant_breed_decorations();

insert into public.owned_decorations (user_id, item)
select p.user_id, i.code
from public.pet_personas p
join public.decoration_items i on i.required_breed = p.breed;
