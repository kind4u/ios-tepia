# Tepia (테피아)

AI 채팅, 걸음 수(운동), 블루투스 만남으로 교감을 쌓는 AI 반려동물 iOS 앱. 지금은 개만 있고, 고양이·햄스터 등은 나중에 추가할 수 있음.

## 명칭 규칙

| 대상 | 이름 | 쓰는 곳 |
|---|---|---|
| 앱 / 세계 | 테피아 (Tepia, AIPET을 거꾸로) | 앱 이름, 스토어, 세계관 |
| 생명체 범주 | 테피 (Tepi) | 처음 소개는 "AI 반려동물 테피", 이름 짓기 전 호칭 |
| 개체 | 사용자가 지은 이름 | 입양 후 앱 안의 대부분의 문구 |
| 종 | 강아지 등 | 성장 단계(아기/청년/어른 강아지), 나이 설명처럼 종이 중요한 곳만 |

- 화면 문구에 "아이", "펫"을 쓰지 않음. 입양 장소 이름은 가정집 · 테피 보호센터 · 테피샵 · 전문 켄넬.
- **페르소나(persona)는 내부 용어**. 펫의 성격·말투 설정을 뜻하며 사용자에게 절대 보이면 안 됨. 코드의 `PetPersona`, `persona` 함수 등은 그대로 둠.
- 잘 안 나오는 견종은 **희귀**(코드 `rare`, `isRare`, `rareChance`). 등장 확률만 다르고 키울 때 능력 차이는 없음(전용 방 아이템 같은 꾸미기만 다름). "특별"이라고 부르지 않음.

## 환경 설정

```bash
mise install      # Tuist 4.220.0 (더 낮은 버전은 supabase-swift 의존성에서 순환 의존성 오류)
tuist install
tuist generate    # *.xcodeproj, *.xcworkspace는 git에 없음
```

- iPhone 전용, iOS 27.2 이상. 서명 팀 `227P6C5P6V`, 자동 서명.
- Supabase 프로젝트 `vsxrqjbbbbbxqicatmmj`(운영). 서버 작업 전 `supabase login`, `supabase link --project-ref vsxrqjbbbbbxqicatmmj`.

## 아키텍처

회사 프로젝트 `careerbud-ios`와 같은 Clean Architecture + TCA 구조. 구조가 애매하면 그쪽을 먼저 참고.

- 모듈: `Tepia/Modules/{Core,Domain,Data,DesignSystem,Presentation,App}`, 각각 `Project.swift`의 static framework. 패키지는 Tuist externals(`Tuist/Package.swift`).
- Domain: 엔티티, repository 프로토콜, InMemory/Unimplemented 대역.
- Data: `Remote*Repository`와 DTO. 응답 파싱은 `Data/Sources/DTOs/<도메인>/`에서 `JSONValue`를 static `toDomain`으로 매핑(Decodable 구조체 아님).
- Presentation: `@Reducer` feature와 `DependencyKey`(`liveValue`는 `fatalError`). Presentation은 Data에 의존하지 않고, 뷰에서 네트워크를 부르지 않음.
- App: `prepareDependencies`에서 `AppDependencies`로 연결. 디버그 전용 동작은 `#if DEBUG`로 App 레이어 데코레이터를 끼우고, reducer 안에 `#if DEBUG`를 넣지 않음.

## 서버 (Supabase)

- 마이그레이션은 이미 적용된 파일을 고치지 않고 새 파일을 추가. `supabase db push --linked`.
- `supabase/functions/_shared/`를 바꾸면 그 파일을 import하는 함수를 모두 다시 배포. 예: `catalog.ts`는 `prompts.ts`를 거쳐 `persona`, `chat`, `adoption`, `summarize`, `guard-test`가 씀.
- API 키 이름을 바꾸면 앱 빌드와 함께 반영해야 함.

## 설계 결정

- **기분(mood)**: 서버가 원본, 앱은 낙관적 사본. 대화할 때마다 서버가 랜덤으로 올림. 상한은 아직 정하지 않음(만들지 말고 자리만 남김).
- **걸음 수**: HealthKit이 아닌 CoreMotion(`CMPedometer`). 원본 값은 기기에만 두고, 서버나 Claude에는 단순화한 등급만 보냄. 기기에서는 최근 7일만 읽히므로 오래된 날은 로컬 캐시에서 보여 줌.
- **날씨**: 위치 권한을 묻지 않음. 사용자가 날씨를 물을 때만(날씨를 말해 주기만 할 때는 제외) 서버가 접속 IP로 도시를 짐작해(GeoJS) 날씨를 조회(Open-Meteo)하고, Claude에는 "맑음, 추움" 같은 등급과 내일까지의 대략적인 예보만 숫자 없이 넘김. 말투는 서버가 시점별로 붙임(현재는 느끼는 대로, 미래는 추측하듯, 과거는 조회 없이 기억을 떠올리듯). 도시를 모르면 지어내지 않고 되물음.
- **대화 기억**: 서버에서 지난 대화를 요약해 프롬프트에 넣음. 요약에 성공하면 원본 대화는 지움. 성격·이름을 바꿔도 기억은 유지.
- **만난 날·과거 카드**: 만난 날은 날짜·장소·느낌을 늘 또렷하게 기억함. 만나기 전의 일은 미리 써 둔 카드 묶음(`backstory_cards`)에서 테피마다 7장(공통 3, 장소 2, 친구 1, 만난 날 1)을 뽑아 `pet_backstories`에 견종까지 채운 문장으로 저장. 대화마다 안 들려준 이야기 하나만 넘기고, 옛일을 물으면 전부 넘김. 카드 문구는 사용자가 고르는 좋아하는 것·무서워하는 것과 부딪치지 않게 쓰고, 보호센터는 그리움까지만(학대·죽음 없음).
- **입양**: 장소 선택 → 서버가 뽑은 후보(견종·성격·나이 고정, 다시 뽑기 없음) 중 선택 → 이름 등. 후보 수 테피샵 7 / 보호센터 5 / 가정집 3 / 켄넬 2. 보호센터만 파양 불가.
- **하단 탭**: `MainFeature`가 대화·산책·꾸미기·테피·계정 탭과 앱이 켜지고 꺼지는 것을 맡음. 탭을 바꿔도 각 탭의 상태는 유지. 개발 도구는 계정 탭 아래에 `#if DEBUG`로 둠.
- **방 꾸미기**: 자리는 5개(방, 큰 가구, 소품, 러그, 장난감)이고 자리마다 아이템을 하나씩 적용. 방 배경(벽·바닥·창문)도 다른 아이템과 똑같이 다루되 비울 수 없음. 꾸미기 탭에서 고른 모습은 미리보기에만 보이고, "적용"해야 저장되어 대화 화면이 바뀜. 꾸민 적이 없으면 `RoomDecoration.initial`. 사용자마다 적용한 아이템(`room_decorations`)과 보유 여부를 서버가 갖고, `room` 함수가 아이템별 true/false로 내려 줌. 희귀 견종마다 전용 아이템이 하나씩 있고, 그 견종을 입양할 때 `owned_decorations`에 넣어 계속 보유. 개발자 계정은 모두 보유. 아이템 목록은 앱 `DecorationItem`과 서버 `decoration_items`를 함께 바꿔야 함. 대화할 때는 지금 방의 모습(`decoration_items.description`)을 프롬프트에 넣어, 방에 있는 물건으로만 놀거나 쉰 이야기를 하게 함. `RoomDecoration.initial`과 서버 `room.ts`의 `INITIAL`은 같아야 함.
- **테피 탭**: 위의 큰 카드를 누르면 정보 수정, 맨 아래 카드를 누르면 테피 도감으로 들어감. 정보를 저장하면 `MainFeature`를 거쳐 대화 화면에 알리고 대화를 처음부터 시작함. 도감은 입양한 적 있는 견종(`met_breeds`, 입양할 때 트리거로 기록하고 지우지 않음)만 그림·이름·처음 만난 날을 보여 주고, 못 만난 견종은 실루엣과 "???"로 보여 줌. 희귀 견종 카드는 만나기 전에도 진주색으로 빛남.
- **먼저 말 걸기**: 앱에 들어오면 테피가 먼저 반기고(대화가 이어지던 중이면 3시간 넘게 비웠을 때만), 새로 놓은 아이템에는 대화 탭으로 돌아왔을 때 한 번 소감을 말함. 둘 다 Claude를 부르지 않는 고정 문구(`fixed_lines`, 성격마다 45개와 입양 장소별 첫인사 4개)이고, 답변 형식 규칙(`REPLY_FORMAT_RULES`)에 맞춰 씀. 아이템을 추가하면 성격마다 문구도 추가. 마지막 방문 시각과 소감을 말한 아이템은 기기에만 두고, 새로 입양하면 지움.
- **답변 조각**: 대사와 동작은 보통 3개 안팎이고 개수 제한은 없음. 앱은 메시지를 보내고 0.8초 뒤에 말하는 중 표시를 띄우고, 앞 조각을 읽을 만큼 기다렸다가 하나씩 보여 줌.
- **나이**: 입양 시점부터 48시간마다 3개월씩 자람(게임 시간). 12년(144개월)에 환생 대상. 같은 테피로 0개월부터 다시 키우면 기억·만난 날·과거 카드 유지, 새로 입양하면 모두 삭제. 죽음은 없음.

## 작업 규칙

- 커밋 메시지는 한국어 한 줄 요약. Co-Authored-By 등 Claude 표시를 넣지 않음(PR 본문도 마찬가지).
- 코드에 설명용 주석을 달지 않음. 코드로 드러나지 않는 이유만 남기고, 설명은 대화로.
- 사용자는 실제 iPhone으로 테스트함. 실행·디버깅 안내는 기기 기준으로.
- Xcode가 열려 있을 때 명령줄 빌드는 `-derivedDataPath`로 별도 폴더를 써서 Xcode 빌드와 충돌하지 않게 함.
