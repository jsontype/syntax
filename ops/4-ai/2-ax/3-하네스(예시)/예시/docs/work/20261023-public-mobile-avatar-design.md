# public 씬의 스마트폰 면접에서 아바타를 표시하는 설계

작성일: 2026-10-23
최종 갱신: 2026-10-23
상태: 구현 완료

## 개요

스마트폰·태블릿의 면접 화면은 면접관 ID가 '6'이면 음성 전용 모드가 되어 면접관을 표시하지 않는다. '6'은 public 씬의 면접관(스즈키 하나)이고, 면접관 선택 화면이 없는 동선에서는 public 씬의 기본값이기도 하다. 그래서 public 씬에서 스마트폰 대응을 ON한 모집은 스마트폰·태블릿 응시자 전원에게 아바타가 나오지 않는다. 이 판정을 없애고 면접관 ID와 관계없이 아바타를 표시한다.

- 계기: company22 크루 「정사원 등용 전형」의 스마트폰 응시에서 아바타가 나오지 않음(Slack C0000000001 p0000000000000000)
- 릴리스: `release/20261027`
- 브랜치: `fix/public-mobile-avatar`(`release/20261027`에서 생성)

## 용어

- 음성 전용 모드: VRM을 렌더링하지 않고 음성만으로 면접을 진행하는 표시. v1은 `ViewType='sound-only'`로 `SoundOnlyViewer`(아무것도 렌더링하지 않음)를 사용하고, v2는 `viewType='sound-only'`를 `VhRenderingWrapper`에 전달한다
- public 씬: 면접 씬 `public`. 선택할 수 있는 면접관은 '6'(스즈키 하나)과 '7'(다카하시 켄)이며, 면접관 선택 화면이 없는 동선의 기본값은 '6'(`DEFAULT_INTERVIEWER_ID_BY_SCENE`)
- 스마트폰 화면: `src/middleware/mobile-interview-redirect.ts`가 스마트폰·태블릿의 접속을 분배하는 면접 화면(`/interview/mobile/*`, `/v2/interview/mobile/custom/*` 등)

## 현황

`isSoundOnlyInterviewer`(`src/libs/interview-sound-only.ts:21`)는 면접관 ID가 `SOUND_ONLY_INTERVIEWER_ID`(`src/types/interviewers.ts:323`, 값은 '6')이면 true를 반환한다. 호출하는 곳은 다음 3개 화면이다.

| 화면 | 위치 | 사용되는 URL |
| --- | --- | --- |
| 스마트폰 v1 | `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:266` | `/interview/mobile/*`(company22 크루는 여기) |
| v2 mobile | `src/components/contents/interview-screen/v2/mobile/interview-screen-mobile.tsx:45` | `/v2/interview/mobile/custom/*` |
| presentation | `src/components/contents/presentation-screen/presentation-screen.tsx:219` | PC의 프레젠테이션 면접. presentation 씬의 면접관은 '1'/'2'이므로 '6'이 되지 않는다 |

판정은 렌더링 분기에만 영향을 주며, 음성 재생 내용·타이머·상태 전이와는 관계가 없다. 스마트폰 v1과 v2 mobile의 음성 전용 모드는 정지 이미지도 내보내지 않으므로 화면에는 배경 이미지와 음성만 남는다.

## 변경 후 사양

- 스마트폰 v1·v2 mobile·presentation의 3개 화면은 면접관 ID와 관계없이 VRM 아바타를 표시한다
- 다음은 바꾸지 않는다
  - AP 화면(`v2/ap`·`v2/mobile-ap`)의 상시 음성 전용(`AP_IS_SOUND_ONLY`)
  - PC v1·v2 stt/vad·튜토리얼의 음성 전용 판정(면접관 선택 화면이 Redis에 쓰는 `isSoundOnly` 플래그)
  - 면접관의 음성(인사·응답)
  - 스마트폰 화면에 전사를 표시하지 않는 것

## 변경 내용

| 파일 | 변경 |
| --- | --- |
| `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx` | `ViewType`을 정하는 effect에서 '6' 분기를 제거하고 항상 `'animation'`으로 한다. 면접관이 '0'일 때 아무것도 하지 않는 early return은 남긴다. `isSoundOnlyInterviewer`의 import를 삭제한다 |
| `src/components/contents/interview-screen/v2/mobile/interview-screen-mobile.tsx` | `viewType`을 `'animation'`으로 고정하고, `vhRenderingConfig.isSoundOnly`에는 `false`를 전달한다. `VhRenderingConfig.isSoundOnly`는 AP 화면도 사용하므로 타입은 바꾸지 않는다 |
| `src/components/contents/presentation-screen/presentation-screen.tsx` | 스마트폰 v1과 같은 변경. 이 화면에서는 '6'이 되지 않아 동작은 달라지지 않지만, `isSoundOnlyInterviewer`를 삭제하므로 손을 댄다 |
| `src/libs/interview-sound-only.ts` | `isSoundOnlyInterviewer`를 삭제한다. 첫머리 주석의 「3개 규칙」을 2개(Redis 플래그·AP 상수)로 고친다 |
| `src/types/interviewers.ts` | `SOUND_ONLY_INTERVIEWER_ID`와 그 JSDoc을 삭제한다 |
| `src/libs/interview-sound-only.test.ts` | `isSoundOnlyInterviewer`의 describe를 삭제한다 |

## 방식 선정

'6'을 음성 전용으로 만드는 판정은 사용하지 않는 ID를 자리표시로 쓴 것이었는데, '6'이 public 씬의 면접관에 할당되면서 의도치 않게 작동하게 되었다. 지켜야 할 사양이 아니므로 판정 자체를 삭제한다.

| 안 | 채택 여부 | 이유 |
| --- | --- | --- |
| '6' 판정을 삭제 | 채택 | 달라지는 것은 면접관이 '6'일 때의 표시뿐이며, 다른 면접관은 지금과 같다 |
| Redis의 `isSoundOnly` 플래그에 맞춤 | 미채택 | 면접관 선택 화면을 거친 태블릿이 모든 씬의 스마트폰 화면에서 음성 전용이 된다. 스마트폰 화면에 정지 이미지를 내보내는 대응도 추가로 필요하다 |
| 기업·모집 설정으로 함 | 미채택 | 음성 전용으로 하려는 기업이 없다 |

## 영향 범위

- entry 운영 환경에서 public 씬이면서 스마트폰 대응이 ON인 유효한 모집은 company22 크루 「정사원 등용 전형」 1건(2026-10-21 시점)
- service1은 면접 씬을 `'student'`로 고정하고 있어 public이 되지 않는다. service2에도 public으로 들어가는 동선은 없다
- 면접관 선택 화면이 있는 동선에서 public 씬의 스즈키 하나를 선택해 스마트폰으로 응시한 사람에게도 아바타가 나오게 된다
- AP의 스마트폰 화면(`/v2/interview/mobile/ap/*`·`/interview/mobile/trial-part-time`)은 `MobileApInterviewScreenV2`(`v2/mobile-ap`)이며, 이번에 바꾸는 `v2/mobile`과는 다른 컴포넌트다. `v2/mobile-ap`와 `v2/ap`는 `v2/mobile`을 import하지 않는다
- company2-ap의 유효한 모집은 운영 환경에서 모두 `/v2/interview/ap/custom/company2-ap_v2`(AP 화면)로 들어간다. 면접관도 '4'/'5'(career)이므로 AP 이외의 화면에 들어가도 '6'이 되지 않는다

## 테스트·확인

### 자동 테스트

- `src/libs/interview-sound-only.test.ts`의 나머지 테스트가 통과한다
- 화면(View)의 렌더 테스트는 만들지 않는다(`.claude/skills/frontend/testing.md`의 방침)
- `pnpm format` / `pnpm type-check` / `pnpm lint` / `pnpm test`가 통과한다

### dev에서의 확인(10/26)

사전 준비로 dev의 company22 크루 「정사원 등용 전형」(`company22-crew-f2f768d6-c4a0-417f-a82b-a513fcf7f70b`)의 스마트폰 대응을 관리 화면에서 ON한다. 이 모집은 운영 환경과 같은 채용 플로우(면접관 선택 화면 없음)이므로 면접관은 '6'이 된다.

| 확인 내용 | 단말 | 모집(dev의 모집 코드) | 기대 결과 |
| --- | --- | --- | --- |
| public·채용 플로우 | iPhone·Android·iPad | company22 크루 「정사원 등용 전형」(`company22-crew-f2f768d6-c4a0-417f-a82b-a513fcf7f70b`) | 아바타(스즈키 하나)가 표시되고 인사부터 종료까지 진행된다 |
| public·면접관 선택 있음 | iPhone | company29 「채용 시험 일반사무 A·C Ⅰ기」(`company29`). 튜토리얼 후의 면접관 선택에서 스즈키 하나를 고른다 | 본 면접에서 아바타가 표시된다 |
| student는 달라지지 않음 | iPhone | 「[CS용] 스마트폰 응시를 활성화한다」 확인용 모집(`company1-62562a6e-a466-4f2a-a541-cf60092090fa`) | 지금까지대로 아바타가 표시된다 |
| PC는 달라지지 않음 | PC | company22 크루 「정사원 등용 전형」 | 지금까지대로 아바타가 표시된다 |
| AP는 달라지지 않음 | iPhone | company2-ap 「AI 면접 테스트(AI 면접 E2E 검증용)」(`company2-ap-0bfdc0d3-2f22-44e8-ad8a-ce6855517c23`) | 지금까지대로 정지 이미지와 전사가 표시된다 |

v2 mobile 화면은 운영 환경에서 2026-10에 이용이 없으므로 dev 확인에서 제외하고 타입 체크로 확인한다.
