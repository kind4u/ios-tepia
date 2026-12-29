alter table public.pet_personas add column met_at timestamptz;
update public.pet_personas set met_at = adopted_at;
alter table public.pet_personas
  alter column met_at set not null,
  alter column met_at set default now();

comment on column public.pet_personas.met_at is '사용자와 처음 만난 시각. adopted_at과 달리 0개월부터 다시 키워도 바꾸지 않음';

create table public.backstory_cards (
  code text primary key,
  kind text not null check (kind in ('common', 'source', 'friend', 'meeting')),
  adoption_source text references public.adoption_sources (code),
  same_breed boolean,
  min_age_months smallint not null default 0 check (min_age_months >= 0),
  content text not null check (char_length(content) between 1 and 200),
  check ((kind = 'source') = (adoption_source is not null)),
  check ((kind = 'friend') = (same_breed is not null)),
  check ((kind = 'friend') = (position('{견종}' in content) > 0))
);

alter table public.backstory_cards enable row level security;

comment on table public.backstory_cards is '사용자를 만나기 전의 일과 만난 날의 느낌을 적은 과거 카드. 모든 테피가 함께 쓰는 묶음이고, 테피마다 일부를 뽑아 pet_backstories에 저장';
comment on column public.backstory_cards.same_breed is '친구 카드에서 {견종}을 자기 견종으로 채울지, 다른 견종으로 채울지';
comment on column public.backstory_cards.min_age_months is '입양할 때 나이가 이보다 어리면 뽑지 않음';

insert into public.backstory_cards (code, kind, adoption_source, same_breed, min_age_months, content) values
  ('mirror', 'common', null, null, 0, '거울 속 자기를 다른 강아지인 줄 알고 한참 인사했다'),
  ('tail', 'common', null, null, 0, '자기 꼬리를 잡으려고 빙빙 돌다가 어지러워 넘어졌다'),
  ('shadow', 'common', null, null, 0, '자기 그림자가 자꾸 따라와서, 따돌리려고 온 힘을 다해 뛰었다'),
  ('firstBark', 'common', null, null, 0, '처음 짖은 날, 자기 목소리에 자기가 더 놀랐다'),
  ('windowBird', 'common', null, null, 0, '창가로 매일 같은 새가 찾아와서 혼자 친구라고 생각했다'),
  ('foodBowl', 'common', null, null, 0, '밥그릇에 얼굴을 박은 채 잠든 적이 있다'),
  ('sock', 'common', null, null, 0, '양말 한 짝을 몰래 숨겨 뒀는데, 어디 뒀는지 잊어버렸다'),
  ('hiccups', 'common', null, null, 0, '딸꾹질이 안 멈춰서 하루 종일 심각했다'),
  ('sunbeam', 'common', null, null, 0, '바닥에 비친 햇빛을 잡으려고 온종일 쫓아다녔다'),
  ('box', 'common', null, null, 0, '상자에 들어갔다가 못 나와서 낑낑거렸다'),
  ('moon', 'common', null, null, 0, '밤에 달을 보고 누가 불을 안 끈 줄 알았다'),
  ('firstSnow', 'common', null, null, 12, '첫눈을 먹어 보고 아무 맛이 없어서 실망했다'),

  ('homeWarmSpot', 'source', 'home', null, 0, '엄마 옆 제일 따뜻한 자리를 두고 형제들과 매일 다퉜다'),
  ('homeLateEyes', 'source', 'home', null, 0, '형제 중에 제일 늦게 눈을 떠서 다들 기다려 줬다'),
  ('homeNickname', 'source', 'home', null, 0, '그 집 할머니가 ''꼬물이''라고 불렀다'),
  ('homeStew', 'source', 'home', null, 0, '저녁마다 나던 된장찌개 냄새를 아직도 기억한다'),
  ('shelterDoor', 'source', 'shelter', null, 0, '문 열리는 소리가 날 때마다 제일 먼저 고개를 들었다'),
  ('shelterBlanket', 'source', 'shelter', null, 0, '낡은 담요 한 장을 제일 아껴서 어디든 끌고 다녔다'),
  ('shelterSong', 'source', 'shelter', null, 0, '돌봐 주던 사람이 밤마다 흥얼거리던 노래가 가끔 생각난다'),
  ('shelterEmptySpot', 'source', 'shelter', null, 0, '옆자리 친구가 가족을 만나 떠난 날, 잘됐다 싶으면서도 빈자리를 오래 쳐다봤다'),
  ('shopNosePrints', 'source', 'petShop', null, 0, '유리창에 코 자국을 제일 많이 남겼다'),
  ('shopStaring', 'source', 'petShop', null, 0, '유리 너머 꼬마와 눈싸움을 해서 이겼다'),
  ('shopKnock', 'source', 'petShop', null, 0, '불이 꺼지면 옆 칸 친구와 벽을 톡톡 두드리며 신호를 주고받았다'),
  ('shopSneeze', 'source', 'petShop', null, 0, '귀여운 표정을 열심히 연습했는데, 막상 사람이 오면 재채기가 나왔다'),
  ('kennelWrongWay', 'source', 'kennel', null, 0, '다 같이 줄 맞춰 걷는 연습에서 혼자 반대로 돌았다'),
  ('kennelWait', 'source', 'kennel', null, 0, '''기다려''를 제일 오래 버텨서 칭찬받았는데, 사실 졸고 있었다'),
  ('kennelSenior', 'source', 'kennel', null, 0, '의젓한 선배의 걸음걸이를 몰래 따라 하다가 발이 꼬였다'),
  ('kennelRollCall', 'source', 'kennel', null, 0, '아침마다 이름을 부르는데 늘 마지막이라 목을 빼고 기다렸다'),

  ('friendSnackBag', 'friend', null, false, 0, '{견종} 친구와 힘을 합쳐 간식 봉지를 여는 데 성공했는데, 둘 다 정신없이 먹다가 들켰다'),
  ('friendFeet', 'friend', null, false, 0, '{견종} 친구와 나란히 엎드려 지나가는 발들을 구경하면서, 다음엔 누가 올지 맞히는 놀이를 했다'),
  ('friendYawn', 'friend', null, false, 0, '{견종} 친구가 하품하면 나도 하품하고, 그걸 본 친구가 또 하품해서 둘이 끝없이 주고받았다'),
  ('friendWarmSide', 'friend', null, false, 0, '추운 날이면 {견종} 친구와 등을 꼭 붙이고, 서로 따뜻한 쪽을 양보했다'),
  ('twinMixUp', 'friend', null, true, 0, '똑같이 생긴 {견종} 친구가 있어서 사람들이 둘을 자꾸 헷갈렸다'),
  ('twinBlame', 'friend', null, true, 0, '똑같이 생긴 {견종} 친구가 친 사고로 대신 혼난 적이 있다'),

  ('meetingFootsteps', 'meeting', null, null, 0, '발소리만 듣고도 왠지 나를 보러 온 것 같았다'),
  ('meetingTail', 'meeting', null, null, 0, '안 떨리는 척했는데 꼬리가 멋대로 흔들렸다'),
  ('meetingFace', 'meeting', null, null, 0, '눈이 마주친 순간, 준비해 둔 멋진 표정을 다 까먹었다'),
  ('meetingScent', 'meeting', null, null, 0, '냄새를 맡자마자 이 사람은 기억해 둬야겠다고 생각했다'),
  ('meetingSlip', 'meeting', null, null, 0, '멋있게 앉아 있으려 했는데 발이 미끄러졌다'),
  ('meetingWayHome', 'meeting', null, null, 0, '집에 가는 길 내내 꿈일까 봐 눈을 못 감았다');

create table public.pet_backstories (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.pet_personas (user_id) on delete cascade,
  card text not null references public.backstory_cards (code),
  kind text not null,
  content text not null,
  told_at timestamptz,
  unique (user_id, card)
);

alter table public.pet_backstories enable row level security;

comment on table public.pet_backstories is '테피가 뽑은 과거 카드. 견종까지 채운 문장을 저장해서 카드를 나중에 고쳐도 이미 뽑은 과거는 바뀌지 않음. 다시 키울 때는 유지하고, 새로 입양하면 pet_personas와 함께 지워짐';
comment on column public.pet_backstories.told_at is '대화에서 처음 들려준 시각. 만난 날 카드는 늘 기억하므로 쓰지 않음';

create function public.ensure_pet_backstories(p_user_id uuid)
returns setof public.pet_backstories
language plpgsql
set search_path = ''
as $$
declare
  v_persona public.pet_personas;
begin
  if not exists (select 1 from public.pet_backstories b where b.user_id = p_user_id) then
    perform pg_advisory_xact_lock(hashtext('pet_backstories:' || p_user_id::text));

    select * into v_persona from public.pet_personas p where p.user_id = p_user_id;
    if found and not exists (select 1 from public.pet_backstories b where b.user_id = p_user_id) then
      insert into public.pet_backstories (user_id, card, kind, content)
      select
        p_user_id, picked.code, picked.kind,
        case when picked.kind = 'friend' then
          replace(picked.content, '{견종}', (
            select b.label from public.breeds b
            where (b.code = v_persona.breed) is not distinct from picked.same_breed
              or (v_persona.breed is null and not picked.same_breed)
            order by random()
            limit 1
          ))
        else picked.content end
      from (
        select c.*, row_number() over (partition by c.kind order by random()) as position
        from public.backstory_cards c
        where c.min_age_months <= v_persona.adoption_age_months
          and (c.adoption_source is null or c.adoption_source = v_persona.adoption_source)
          and (c.same_breed is not true or v_persona.breed is not null)
      ) picked
      where picked.position <= case picked.kind when 'common' then 3 when 'source' then 2 else 1 end
      order by random();
    end if;
  end if;

  return query
  select * from public.pet_backstories b where b.user_id = p_user_id order by b.id;
end;
$$;

revoke all on function public.ensure_pet_backstories(uuid) from public, anon, authenticated;
grant execute on function public.ensure_pet_backstories(uuid) to service_role;

comment on function public.ensure_pet_backstories(uuid) is '과거 카드를 돌려줌. 아직 없으면 공통 3장, 입양 장소 2장, 친구 1장, 만난 날 1장을 뽑아 저장';
