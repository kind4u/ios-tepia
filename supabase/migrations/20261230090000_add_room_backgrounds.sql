alter table public.decoration_items drop constraint decoration_items_slot_check;
alter table public.decoration_items add constraint decoration_items_slot_check
  check (slot in ('room', 'large', 'small', 'rug', 'toy'));

insert into public.decoration_items (code, slot, required_breed, sort_order) values
  ('study', 'room', null, 1),
  ('cozy', 'room', null, 2),
  ('garden', 'room', null, 3);

alter table public.room_decorations add column room text references public.decoration_items (code);

comment on column public.room_decorations.room is '적용한 방 배경. null이면 앱이 기본 방을 보여 줌';

alter table public.decoration_items add column description text;

update public.decoration_items i set description = d.description
from (values
  ('study', '크림색 벽지에 작은 창문이 있는 방'),
  ('cozy', '크림색 벽지에 발코니로 나가는 큰 유리문이 있는 방'),
  ('garden', '연두색 벽지에 나무가 보이는 큰 유리문이 있는 방'),
  ('desk', '꽃병과 책이 놓인 나무 책상'),
  ('bookshelf', '책이 가득 꽂힌 키 큰 나무 책장'),
  ('fabricSofa', '노란 쿠션이 있는 크림색 천 소파'),
  ('leatherSofa', '쿠션이 있는 갈색 가죽 소파'),
  ('largePlant', '잎이 무성한 큰 화분'),
  ('monstera', '하얀 화분에 심은 큰 몬스테라'),
  ('sledSofa', '눈썰매 모양 파란 소파와 검정·하양 담요'),
  ('plant', '작은 화분'),
  ('furHouse', '곰 귀가 달린 북슬북슬한 털 개집'),
  ('tent', '깃발 장식이 달린 천 텐트집'),
  ('crate', '방석이 깔린 철창집'),
  ('waterDispenser', '물이 나오는 급수기'),
  ('snowTable', '설산 액자와 랜턴이 놓이고 양 모양 방울이 달린 검은 협탁'),
  ('ovalRug', '타원형 러그'),
  ('stripedRug', '줄무늬 러그'),
  ('checkRug', '초록과 하양 체크무늬 러그'),
  ('pawRug', '발바닥 모양 러그'),
  ('boneRug', '뼈다귀 모양 러그'),
  ('flowerRug', '꽃 모양 러그'),
  ('cloudRug', '폭신한 뭉게구름 모양 러그'),
  ('dentalChew', '씹는 개껌'),
  ('cookiePlate', '강아지 쿠키가 담긴 파란 접시'),
  ('tennisBall', '테니스공'),
  ('rope', '물고 당기는 밧줄 장난감'),
  ('duck', '노란 오리 인형'),
  ('noseWork', '코로 간식을 찾는 둥근 노즈워크 매트'),
  ('shibaDoll', '반창고를 붙인 작은 시바이누 인형')
) as d (code, description)
where i.code = d.code;

alter table public.decoration_items alter column description set not null;

comment on column public.decoration_items.description is '대화할 때 테피에게 알려 주는 모습. 그림과 맞게 적음';
